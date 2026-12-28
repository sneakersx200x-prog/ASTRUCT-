// Is every joint of the frame in vertical balance, and does the base carry the
// whole weight?
//
// At an interior joint the vertical forces are the column below's end axial, the
// column above's end axial, and the shears of the beams that meet there. Statics
// says the column's axial grows from one joint to the next by exactly the shear
// the beams deliver there. This file measures that at every joint of the gravity
// case on three buildings - three storeys, five storeys, and one with a bay
// opened through the floors above the first - and prints the count and the worst
// gap before anything is fixed: a joint or two is a bug, every joint is a term
// missing from the equation, and the two have different repairs.
//
// The base joints are excluded from that statement and covered by a second one:
// their vertical force is the footing's reaction, so the reactions must add up
// to the load the frame was given. A reaction that is wrong is invisible to a
// joint check that treats it as the joint's own.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _model({
  int floors = 3,
  List<BuildingOpening> openings = const <BuildingOpening>[],
}) =>
    BuildingModel(
      loads: LoadModel.reference(),
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: floors,
      openings: openings,
      inputs: ProjectInputs(
        project: Project(name: 'joint balance'),
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );

/// One joint's vertical numbers, in the frame's own forces.
class _Joint {
  _Joint(this.label);
  final String label;
  double axialBelow = 0;
  double axialAbove = 0;
  double beamY = 0;
  double beamZ = 0;

  /// The same shears with their magnitudes: each beam delivers its own shear to
  /// the joint whatever direction its local axes point in, and a signed sum
  /// across beams of different orientation cancels numbers that do not cancel in
  /// the building.
  double beamAbs = 0;
}

/// The measurement: every joint's balance, and the base's total reaction against
/// the load the frame was given.
({int joints, int unbalanced, double worst, double reactionSum, double total}) _measure(
  BuildingModel model,
  String label,
) {
  final ModelFrame3 probe = frame3ForModel(
    model,
    fcuMpa: 30,
    floorsPerGroup: 2,
    fcuForBeams: 30,
    fyForBeams: 400,
  );
  final Frame3Result r = probe.frame.solve();

  final Map<int, _Joint> joints = <int, _Joint>{};
  String labelOf(int node) {
    for (var l = 0; l < probe.nodeOf.length; l++) {
      for (var k = 0; k < probe.nodeOf[l].length; k++) {
        if (probe.nodeOf[l][k] == node) return '${model.columns[k].id}@$l';
      }
    }
    return 'node$node';
  }

  for (var mi = 0; mi < probe.frame.members.length; mi++) {
    final Frame3Member m = probe.frame.members[mi];
    final Frame3MemberForces f = r.memberForces[mi];
    final String? member = m.label;
    if (member == null) continue;
    if (member.startsWith('C:')) {
      (joints[m.j] ??= _Joint(labelOf(m.j))).axialBelow += f.axialJ;
      (joints[m.i] ??= _Joint(labelOf(m.i))).axialAbove += f.axialI;
      continue;
    }
    if (!member.startsWith('B:')) continue;
    (joints[m.i] ??= _Joint(labelOf(m.i)))
      ..beamY += f.shearYI
      ..beamZ += f.shearZI
      ..beamAbs += f.shearYI.abs();
    (joints[m.j] ??= _Joint(labelOf(m.j)))
      ..beamY += f.shearYJ
      ..beamZ += f.shearZJ
      ..beamAbs += f.shearYJ.abs();
  }

  final List<(String, double, double, double)> rows =
      <(String, double, double, double)>[];
  var reactionSum = 0.0;
  for (final MapEntry<int, _Joint> e in joints.entries) {
    final _Joint j = e.value;
    final List<double>? react = r.reactions[e.key];
    if (react != null) reactionSum += react[1];
    // A base joint has no beams and no column above: its vertical force is the
    // footing's reaction, and that is the second statement, not this one.
    if (j.label.endsWith('@0')) continue;
    final double dP = j.axialBelow.abs() - j.axialAbove.abs();
    rows.add((j.label, dP, j.beamAbs, dP - j.beamAbs));
  }
  rows.sort((a, b) => b.$4.abs().compareTo(a.$4.abs()));
  var unbalanced = 0;
  var worst = 0.0;
  for (final row in rows) {
    if (row.$4.abs() > 1.0) unbalanced++;
    if (row.$4.abs() > worst) worst = row.$4.abs();
  }
  // ignore: avoid_print
  print('$label: ${rows.length} interior joints, $unbalanced over 1 kN, worst '
      '${worst.toStringAsFixed(1)} kN; reactions '
      '${reactionSum.toStringAsFixed(1)} against the load '
      '${probe.totalLoadKN.toStringAsFixed(1)} kN');
  for (final row in rows.take(3)) {
    // ignore: avoid_print
    print('  ${row.$1}: dP ${row.$2.toStringAsFixed(1)} beams '
        '${row.$3.toStringAsFixed(1)} gap ${row.$4.toStringAsFixed(1)}');
  }
  return (
    joints: rows.length,
    unbalanced: unbalanced,
    worst: worst,
    reactionSum: reactionSum,
    total: probe.totalLoadKN,
  );
}

void main() {
  test('three storeys: every interior joint balances', () {
    final m = _measure(_model(), '3 storeys');
    expect(m.joints, greaterThan(0));
    expect(m.unbalanced, 0, reason: 'worst ${m.worst} kN');
    expect(m.worst, lessThan(1.0));
  });

  test('five storeys: every interior joint balances', () {
    final m = _measure(_model(floors: 5), '5 storeys');
    expect(m.joints, greaterThan(0));
    expect(m.unbalanced, 0, reason: 'worst ${m.worst} kN');
    expect(m.worst, lessThan(1.0));
  });

  test('a bay opened above the first floor: every interior joint balances', () {
    // The middle bay's slab is gone from the second floor up, so the beams over
    // it carry less and the columns beside it change what they pass down. A
    // regular frame is the easy case; a joint that is not in line with the one
    // below it is where an unbalanced joint would show.
    final m = _measure(
      _model(
        openings: const <BuildingOpening>[
          BuildingOpening(
            id: 'O1',
            points: <(double, double)>[(5, 0), (10, 0), (10, 6), (5, 6)],
            fromFloor: 2,
          ),
        ],
      ),
      'bay opened from floor 2',
    );
    expect(m.joints, greaterThan(0));
    expect(m.unbalanced, 0, reason: 'worst ${m.worst} kN');
    expect(m.worst, lessThan(1.0));
  });

  test('the base reactions add up to the load the frame was given', () {
    // The base joints are excluded from the joint statement because their
    // vertical force is the footing's reaction. A reaction that is wrong would
    // pass that check untouched, so it gets its own: what the base holds is
    // what the building weighs.
    for (final BuildingModel model in <BuildingModel>[
      _model(),
      _model(floors: 5),
    ]) {
      final m = _measure(model, 'reactions, ${model.floors} storeys');
      expect(m.reactionSum.abs(), closeTo(m.total, 0.5),
          reason: 'the base holds ${m.reactionSum.abs()} kN and the frame was '
              'given ${m.total} kN');
    }
  });
}
