// The torsion force pair adds up to zero on the elements that carry it.
//
// The centre of rigidity includes the walls, and a wall is not a member of the
// frame: the columns' arms about that centre do not add to zero. The pair then
// left a net horizontal force on the floor that nobody applied - 215 kN on a
// frame pushed by 500 - and the frame solved out of balance. Removing the wall
// made it balance again, which is how the fault was found.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

BuildingModel _model({required bool wall}) {
  final Project p = Project(name: 'pair');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.2,
    storeyHeights: const <double>[3.2, 3.2, 3.2, 3.2, 3.2],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
    walls: wall
        ? const <WallNode>[
            WallNode(
              id: 'W1',
              x0: 0,
              y0: 0,
              x1: 6,
              y1: 0,
              thicknessM: 0.25,
              heightM: 3.2,
            ),
          ]
        : null,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

const LateralCase _case = LateralCase(
  name: 'push',
  axis: 'x',
  storeyForcesKN: <double>[100, 100, 100, 100, 100],
  storeyTorsionKNm: <double>[500, 500, 500, 500, 500],
);

void main() {
  test('the push itself adds up to the storey forces', () {
    for (final bool wall in <bool>[false, true]) {
      final BuildingModel m = _model(wall: wall);
      final List<Frame3Load> loads =
          lateralLoads(m, frame3ForModel(m, fcuMpa: 30), _case, 1.0);
      final double sumX =
          loads.fold<double>(0, (double a, Frame3Load l) => a + l.fx);
      expect(sumX, closeTo(500, 1e-9),
          reason: 'wall=$wall: five storeys of 100 kN');
    }
  });

  test('the torsion pair nets to zero with a wall in the plan', () {
    for (final bool wall in <bool>[false, true]) {
      final BuildingModel m = _model(wall: wall);
      final List<Frame3Load> loads =
          lateralLoads(m, frame3ForModel(m, fcuMpa: 30), _case, 1.0);
      final double sumZ =
          loads.fold<double>(0, (double a, Frame3Load l) => a + l.fz);
      expect(sumZ, closeTo(0, 1e-9),
          reason: 'wall=$wall: a force pair that does not add to zero is a '
              'horizontal force the building never received');
    }
  });
}
