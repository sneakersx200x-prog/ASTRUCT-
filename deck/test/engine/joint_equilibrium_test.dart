// Is every joint of the frame in vertical balance?
//
// At an interior joint the vertical forces are the column below's end axial, the
// column above's end axial, and the shears of the beams that meet there. Statics
// says they cancel. This file measures it at every joint of the gravity case and
// prints the count and the worst gap, before anything is fixed: a joint or two
// is a bug, every joint is a missing term in the equation, and the two have
// different repairs.
//
// It also prints the two candidate readings side by side, because the gap the
// question started from - C3 with P = 326.4 kN against Q = 168.3 kN - is close
// to half, which is the shape of a quantity counted once on one side and twice
// on the other, or of two different quantities compared as one.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model() {
  final Project p = Project(name: 'joint balance');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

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
  /// across beams of different orientation cancels numbers that do not cancel
  /// in the building.
  double beamAbs = 0;
  final List<String> parts = <String>[];
}

void main() {
  test('every joint of the gravity frame, vertical balance', () {
    final BuildingModel model = _model();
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
          if (probe.nodeOf[l][k] == node) {
            return '${model.columns[k].id}@$l';
          }
        }
      }
      return 'node$node';
    }

    for (var mi = 0; mi < probe.frame.members.length; mi++) {
      final Frame3Member m = probe.frame.members[mi];
      final Frame3MemberForces f = r.memberForces[mi];
      final String? label = m.label;
      if (label == null) continue;
      if (label.startsWith('C:')) {
        // The member's J end is the joint above it, its I end the joint below.
        (joints[m.j] ??= _Joint(labelOf(m.j)))
          ..axialBelow += f.axialJ
          ..parts.add('${labelOf(m.j)} col-below axialJ '
              '${f.axialJ.toStringAsFixed(1)}');
        (joints[m.i] ??= _Joint(labelOf(m.i)))
          ..axialAbove += f.axialI
          ..parts.add('${labelOf(m.i)} col-above axialI '
              '${f.axialI.toStringAsFixed(1)}');
        continue;
      }
      if (!label.startsWith('B:')) continue;
      final _Joint a = (joints[m.i] ??= _Joint(labelOf(m.i)));
      a.beamY += f.shearYI;
      a.beamZ += f.shearZI;
      a.beamAbs += f.shearYI.abs();
      a.parts.add('$label B at I shearY ${f.shearYI.toStringAsFixed(1)} '
          'shearZ ${f.shearZI.toStringAsFixed(1)}');
      final _Joint b = (joints[m.j] ??= _Joint(labelOf(m.j)));
      b.beamY += f.shearYJ;
      b.beamZ += f.shearZJ;
      b.beamAbs += f.shearYJ.abs();
      b.parts.add('$label B at J shearY ${f.shearYJ.toStringAsFixed(1)} '
          'shearZ ${f.shearZJ.toStringAsFixed(1)}');
    }

    // The statement that is transform-free: the column's axial grows from one
    // joint to the next by exactly the shear the beams deliver there.
    //   dP = |axial at the joint from below| - |axial it carries above|
    //   Q  = the sum of the beam shear magnitudes meeting the joint
    final List<(String, double, double, double)> rows =
        <(String, double, double, double)>[];
    for (final MapEntry<int, _Joint> e in joints.entries) {
      final _Joint j = e.value;
      final double dP = j.axialBelow.abs() - j.axialAbove.abs();
      // A base joint has no beams and no column above: its vertical force is
      // the footing's reaction, and that is a different statement.
      if (j.label.endsWith('@0')) continue;
      rows.add((j.label, dP, j.beamAbs, dP - j.beamAbs));
    }

    rows.sort((a, b) => b.$4.abs().compareTo(a.$4.abs()));
    var over1 = 0;
    var worst = 0.0;
    for (final row in rows) {
      if (row.$4.abs() > 1.0) over1++;
      if (row.$4.abs() > worst) worst = row.$4.abs();
    }
    // ignore: avoid_print
    print('joints: ${rows.length}; dP against beam shears, over 1 kN: $over1; '
        'worst ${worst.toStringAsFixed(1)} kN');
    for (final row in rows.take(5)) {
      // ignore: avoid_print
      print('${row.$1}: dP ${row.$2.toStringAsFixed(1)}  beams '
          '${row.$3.toStringAsFixed(1)}  gap ${row.$4.toStringAsFixed(1)}');
    }
    // The comparison the question started from: a column's total axial against
    // the beam shears at one joint of it.
    for (final MapEntry<int, _Joint> e in joints.entries) {
      final _Joint j = e.value;
      if (j.axialBelow.abs() > 200 && j.beamAbs > 0) {
        // ignore: avoid_print
        print('total against one joint: ${j.label} P '
            '${j.axialBelow.abs().toStringAsFixed(1)} Q '
            '${j.beamAbs.toStringAsFixed(1)} gap '
            '${(j.axialBelow.abs() - j.beamAbs).toStringAsFixed(1)}');
        break;
      }
    }

    // The guard. Every interior joint's column axial grows by exactly the beam
    // shear that arrives there; a joint that does not is a statics violation,
    // and a building where none of them do has a term missing from the equation.
    expect(rows, isNotEmpty);
    expect(over1, 0,
        reason: 'joints whose axial increment and beam shears disagree by more '
            'than 1 kN: $over1 of ${rows.length}, worst '
            '${worst.toStringAsFixed(1)} kN');
    expect(worst, lessThan(1.0));
  });
}
