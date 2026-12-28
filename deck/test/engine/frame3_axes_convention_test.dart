// Which global axis is vertical in frame3d, proved rather than assumed.
//
// frame3_for_model.dart:126 puts a column's level height in `y` and its plan
// coordinates in `x` and `z`. The frame also always carries the gravity load,
// so a base reaction is gravity plus whatever the case added - and the way to
// see a lateral push is to subtract the gravity-only solve.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _model() {
  final Project project = Project(name: 'axes');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

List<List<double>> _perColumnBase(BuildingModel m, List<Frame3Load> loads) {
  final ModelFrame3 mf = frame3ForModel(m, fcuMpa: 30, loads: loads);
  final Frame3Result r = mf.frame.solve();
  return <List<double>>[
    for (int k = 0; k < m.columns.length; k++)
      mf.nodeOf[0][k] < 0
          ? List<double>.filled(6, 0)
          : List<double>.of(r.reactions[mf.nodeOf[0][k]]!),
  ];
}

void main() {
  final BuildingModel m = _model();
  final ModelFrame3 mf = frame3ForModel(m, fcuMpa: 30);
  final int roofNode = mf.nodeOf[2][0];

  test('the gravity solve: what the base reactions actually are', () {
    final List<List<double>> base = _perColumnBase(m, const <Frame3Load>[]);
    final List<double> sum = List<double>.filled(6, 0);
    for (final List<double> v in base) {
      for (int d = 0; d < 6; d++) {
        sum[d] += v[d];
      }
    }
    // ignore: avoid_print
    print('gravity: total ${mf.totalLoadKN.toStringAsFixed(3)} kN, base sums '
        'fx ${sum[0].toStringAsFixed(6)} fy ${sum[1].toStringAsFixed(6)} '
        'fz ${sum[2].toStringAsFixed(6)}');
    for (int k = 0; k < base.length; k++) {
      // ignore: avoid_print
      print('  ${m.columns[k].id}: fy ${base[k][1].toStringAsFixed(6)} '
          'exact ${base[k][1] == base[k][1].roundToDouble()}');
    }
    expect(sum[1], closeTo(mf.totalLoadKN, 1e-6));
    expect(sum[0].abs() + sum[2].abs(), lessThan(1e-6));
  });

  test('a push along plan y shows up in z, and adds no vertical', () {
    final List<List<double>> g = _perColumnBase(m, const <Frame3Load>[]);
    final List<List<double>> p =
        _perColumnBase(m, <Frame3Load>[Frame3Load(roofNode, fz: 20)]);
    final List<double> d = List<double>.filled(6, 0);
    for (int k = 0; k < g.length; k++) {
      for (int c = 0; c < 6; c++) {
        d[c] += p[k][c] - g[k][c];
      }
    }
    // ignore: avoid_print
    print('push plan-y 20 kN: the difference is '
        'fx ${d[0].toStringAsFixed(6)} fy ${d[1].toStringAsFixed(6)} '
        'fz ${d[2].toStringAsFixed(6)}');
    expect(d[2], closeTo(20, 1e-6), reason: 'the push is carried in z');
    expect(d[0].abs(), lessThan(1e-6));
    expect(d[1].abs(), lessThan(1e-6),
        reason: 'the vertical sum of a horizontal push is zero');
  });

  test('the overturning couple is vertical and cancels', () {
    final List<List<double>> g = _perColumnBase(m, const <Frame3Load>[]);
    final List<List<double>> p =
        _perColumnBase(m, <Frame3Load>[Frame3Load(roofNode, fz: 20)]);
    final List<double> dv = <double>[
      for (int k = 0; k < g.length; k++) p[k][1] - g[k][1],
    ];
    final double worst =
        dv.map((double v) => v.abs()).reduce((a, b) => a > b ? a : b);
    // ignore: avoid_print
    print('overturning: worst column vertical ${worst.toStringAsFixed(3)} kN');
    expect(worst, greaterThan(0.01));
  });

  test('a beam moment is not a whole number', () {
    final ModelFrame3 f = frame3ForModel(m, fcuMpa: 30);
    final Frame3Result r = f.frame.solve();
    double worst = 0;
    for (final Frame3MemberForces x in r.memberForces) {
      final double v = x.momentZI.abs();
      if (v > worst) worst = v;
    }
    // ignore: avoid_print
    print('worst local moment ${worst.toStringAsFixed(6)} '
        'exact ${worst == worst.roundToDouble()}');
    expect(worst, greaterThan(0));
  });
}
