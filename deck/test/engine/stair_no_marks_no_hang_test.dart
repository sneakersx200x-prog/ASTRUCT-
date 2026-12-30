// A stair with no bar marks draws, and it does not hang doing it.
//
// The section walks its bar circles at the bar spacing, and a stair whose
// grades were never entered has no marks - so the spacing it walks at was 0.
// `x += 0` does not end: the drawing never returns, the isolate dies on the
// way to the page, and the screen says "computing" for ever.
//
// This test does not measure how long it takes. It calls the drawing and fails
// if the call does not come back at all, which is the defect.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';

Project _project() => Project(
  name: 'sample',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{'storeyHeightM': 3.0},
  },
);

void main() {
  test('a stair with no bar marks draws its views instead of looping', () {
    const StairSpaceInput space = StairSpaceInput();
    final StairDetail detail = StairDetailer.detail(
      spaceInput: space,
      // The grades are not entered, so the detail has no marks - and the
      // spacing it draws its bar circles at used to be zero.
      base: const StairInput(landingSupport: LandingSupport.beam, coverMm: 20),
      space: StairSpaceSolver.solve(space, project: _project()),
    );

    // The case the hang came from: no marks at all.
    expect(
      detail.marks,
      isEmpty,
      reason: 'this fixture is the stair whose grades were never entered',
    );

    final StairSheets sheets = StairDrawing.sheets(detail);
    expect(sheets.all, isNotEmpty);
    for (final StairView v in sheets.all) {
      expect(v.segs, isNotEmpty, reason: v.title);
    }
  }, timeout: const Timeout(Duration(seconds: 20)));
}
