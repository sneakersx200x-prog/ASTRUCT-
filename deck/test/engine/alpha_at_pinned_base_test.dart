// The base end's alpha is 10 unless the foundation resists moment.
//
// p.6-45, ب: a column end connected to a base not designed for moment takes the
// stiffness 10. That number is the safe direction - it gives the longer H_o -
// and it is what every column in the building gets while the footings screen's
// switch is off. A constant that moves is a column designed on a different
// joint than the report says, so the 10 here is written out, not read from the
// code it is guarding.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/joint_stiffness.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model({required bool momentResisting}) {
  final Project project = Project(name: 'pinned base');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    foundationsDesignedForMoment: momentResisting,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('every base end is 10 when the foundations are not designed for moment',
      () {
    final BuildingModel m = _model(momentResisting: false);
    expect(m.foundationsDesignedForMoment, isFalse);
    for (final ColumnNode c in m.columns) {
      final JointAlpha a = alphaAtEnds(m, c);
      expect(a.bottom, 10,
          reason: '${c.id}: p.6-45, ب gives a base not designed for moment 10');
      expect(a.bottom, isNotNull);
    }
  });

  test('the switch is read: a moment-resisting base drops below 10', () {
    final BuildingModel pinned = _model(momentResisting: false);
    final BuildingModel fixed = _model(momentResisting: true);
    var dropped = 0;
    for (final ColumnNode c in pinned.columns) {
      final JointAlpha p = alphaAtEnds(pinned, c);
      final JointAlpha f = alphaAtEnds(fixed, c);
      expect(p.bottom, 10);
      expect(f.bottom, isNotNull);
      expect(f.bottom!, lessThan(10),
          reason: '${c.id}: a base designed for moment takes the joint\'s own '
              'stiffness, and a joint of these members is under 10');
      if ((f.bottom! - p.bottom!).abs() > 1e-9) dropped++;
    }
    expect(dropped, pinned.columns.length,
        reason: 'the flag reached every column, not some of them');
  });

  test('the top end is not the base end', () {
    // The defect this guards: one alpha pair for the whole column, the base
    // wearing the top's number.
    final BuildingModel m = _model(momentResisting: false);
    for (final ColumnNode c in m.columns) {
      final JointAlpha a = alphaAtEnds(m, c);
      expect(a.top, isNotNull);
      expect(a.top, isNot(10),
          reason: '${c.id}: the top joint has beams, so it has its own alpha');
    }
  });
}
