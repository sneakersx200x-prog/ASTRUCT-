// The building's own grid, in the counts a lateral check needs.
//
// `framesNotResisting` is `gridFrames - framesInDirection`, and neither side is
// a number the app may guess: the grid is the model's lines, and the engineer's
// count is the project's. This test pins the four counts on the reference
// building, whose lines are X1 X2 X3 and Y1 Y2 Y3 Y4 - so a frame running in X
// stands on one of the four Y lines, and a frame in Y on one of the three X
// lines. If these come out the other way round, every "N frames are not
// resisting" the app prints is counted along the wrong axis.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  test('the reference building counts, per direction', () {
    final AppState app = AppState(webFonts: false)..openProject(referenceProject());
    addTearDown(app.dispose);
    final BuildingModel model = app.model!;

    final LateralGrid grid = lateralGridOf(model);
    // Measured, not assumed: the reference building draws three beams in X
    // (X1 X2 X3) and four in Y (Y1 Y2 Y3 Y4), on xSpans [5,5,5] and ySpans
    // [6,6]. So an X frame sits on one of the three Y lines, and carries a
    // column on each of the four X lines - the two counts swap, which is the
    // whole reason one number cannot stand for both directions.
    expect(grid.framesAlongX, 3,
        reason: 'X1 X2 X3 are the frames running in X: ${grid.framesAlongX}');
    expect(grid.framesAlongY, 4,
        reason: 'Y1 Y2 Y3 Y4 are the frames running in Y: ${grid.framesAlongY}');
    expect(grid.columnsPerFrameAlongX, 4,
        reason: 'an X frame carries one column per X line: '
            '${grid.columnsPerFrameAlongX}');
    expect(grid.columnsPerFrameAlongY, 3,
        reason: 'a Y frame carries one column per Y line: '
            '${grid.columnsPerFrameAlongY}');
  });
}
