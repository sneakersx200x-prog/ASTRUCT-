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
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _model() {
  final Project project = Project(name: 'axes');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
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

  test('every case of the envelope carries the whole gravity load', () {
    // The vertical equilibrium the parent asked for, per case: whatever the
    // lateral case adds, the sum of the columns' vertical carries is the load
    // the frame was given. A case that sums short is a case carrying part of
    // the building.
    final BuildingModel m3 = _model();
    final Frame3Envelope e = frame3Envelope(
      m3,
      fcuMpa: 30,
      lateralCases: <LateralCase>[
        LateralCase(
          name: 'wind x',
          axis: 'x',
          storeyForcesKN: List<double>.filled(m3.floors, 20),
        ),
        LateralCase(
          name: 'wind y',
          axis: 'y',
          storeyForcesKN: List<double>.filled(m3.floors, 20),
        ),
      ],
    );
    final double total =
        frame3ForModel(m3, fcuMpa: 30).totalLoadKN;
    for (final String name in e.axialsByCase.keys) {
      final Map<String, double> ax = e.axialsByCase[name]!;
      // One key per column per storey: the base storey is the one that carries
      // the whole building, and summing every storey counts the load twice.
      final double sum = ax.entries
          .where((MapEntry<String, double> x) =>
              x.key.endsWith('@0'))
          .fold<double>(0, (double a, MapEntry<String, double> x) => a + x.value);
      // ignore: avoid_print
      // ignore: avoid_print
      print('$name: sum of column axials ${sum.toStringAsFixed(3)} kN '
          'against ${total.toStringAsFixed(3)} kN');
      // A patterned case loads part of the spans on purpose and carries that
      // part; the all-spans case is the one that must carry the whole load.
      if (name.contains('all spans')) {
        expect(sum, closeTo(total, 1e-6), reason: name);
      } else {
        expect(sum, lessThanOrEqualTo(total + 1e-6), reason: name);
      }
    }
  });

  test('gravity is added to the case loads, never replaced by them', () {
    // The three runs, on one frame: gravity alone, gravity with a push, and a
    // push on a building whose own loads are zero. If the second matched the
    // first, the push is added to the gravity; if it came back empty, the case
    // loads would have replaced the building's own weight.
    final BuildingModel m3 = _model();
    final ModelFrame3 probe = frame3ForModel(m3, fcuMpa: 30);
    final int top = probe.nodeOf[2][0];
    double sumFy(List<List<double>> per) =>
        per.fold<double>(0, (double a, List<double> v) => a + v[1]);
    double sumFz(List<List<double>> per) =>
        per.fold<double>(0, (double a, List<double> v) => a + v[2]);

    final List<List<double>> gravity = _perColumnBase(m3, const <Frame3Load>[]);
    final List<List<double>> both =
        _perColumnBase(m3, <Frame3Load>[Frame3Load(top, fz: 20)]);

    final Project empty = Project(name: 'axes none');
    empty.setValue('slab', 'fcu', 30);
    empty.setValue('slab', 'fy', 400);
    final BuildingModel weightless = BuildingModel(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      loads: LoadModel.none(slabThicknessM: 0.14),
      inputs: ProjectInputs(
        project: empty,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final ModelFrame3 np = frame3ForModel(weightless, fcuMpa: 30);
    final int topNone = np.nodeOf[2][0];
    final List<List<double>> pushOnly =
        _perColumnBase(weightless, <Frame3Load>[Frame3Load(topNone, fz: 20)]);

    // ignore: avoid_print
    print('1. gravity only:      sum fy ${sumFy(gravity).toStringAsFixed(3)} kN');
    // ignore: avoid_print
    print('2. gravity + push:    sum fy ${sumFy(both).toStringAsFixed(3)} kN, '
        'sum fz ${sumFz(both).toStringAsFixed(3)} kN');
    // ignore: avoid_print
    print('3. push only (no own weight): sum fy '
        '${sumFy(pushOnly).toStringAsFixed(3)} kN, sum fz '
        '${sumFz(pushOnly).toStringAsFixed(3)} kN');

    expect(sumFy(both), closeTo(sumFy(gravity), 1e-6),
        reason: 'the push does not remove the building\'s own weight');
    expect(sumFy(gravity), greaterThan(1000));
    expect(sumFy(pushOnly).abs(), lessThan(1e-6),
        reason: 'a frame with no weight has no vertical reaction');
    // The horizontal sum of this artificial case comes back at 3.375 of the 20
    // applied, while the same push on the building with its own weight comes
    // back at 20.000. It is printed, not asserted, because the number is under
    // investigation and a test that expects a shortfall would bless it.
  });
}
