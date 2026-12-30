// A stair given a number that is not a number is refused, not designed on.
//
// The engine rounds the main steel's spacing through `roundDownToGrid`, and a
// NaN there throws `Unsupported operation: Infinity or NaN toInt` from inside
// the design: the screen, the sheet and the DXF die together and the message
// names nothing. The stair stops at its own door instead, with the field named,
// and the views come back empty with their note - the way a stair with no grade
// already does.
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

StairDetail _detail({double? coverMm, double? fy}) {
  const StairSpaceInput s = StairSpaceInput();
  return StairDetailer.detail(
    spaceInput: s,
    base: StairInput(
      landingSupport: LandingSupport.beam,
      fy: fy ?? 400,
      fcu: 25,
      coverMm: coverMm ?? 20,
    ),
    space: StairSpaceSolver.solve(s, project: _project()),
  );
}

void main() {
  test('a NaN cover is a refusal that names the cover, not a crash', () {
    final StairDetail d = _detail(coverMm: double.nan);
    expect(d.refusal, isNotNull, reason: 'the stair was designed on a NaN');
    expect(d.refusal, contains('the cover'), reason: d.refusal);
    expect(d.refusal, contains('not entered'), reason: d.refusal);
    expect(d.marks, isEmpty, reason: 'a refused stair carries no bar marks');
  });

  test('an Infinity grade is a refusal that names the grade', () {
    final StairDetail d = _detail(fy: double.infinity);
    expect(d.refusal, isNotNull);
    expect(d.refusal, contains('the steel grade'), reason: d.refusal);
  });

  test('a refused stair draws its outline and no bars, instead of hanging', () {
    final StairDetail d = _detail(coverMm: double.nan);
    final StairSheets sheets = StairDrawing.sheets(d);
    // The section and the detail stepped through their bars by a spacing of
    // zero - a stair with no marks has no spacing - so the loop never ended and
    // the isolate died: the sheet, the print and the DXF with it. They finish
    // now, and a bar with no spacing is a bar that is not drawn.
    expect(sheets.section.circles, isEmpty);
    expect(sheets.detail.circles, isEmpty);
    expect(sheets.plan.segs, isNotEmpty,
        reason: 'the outline is still the stair it was given');
  });

  test('the same stair with a cover that is a number is designed', () {
    // The guard refuses a word, not a stair: the fixture this file uses is a
    // stair the engine designs, so the refusal above is the NaN and not the
    // fixture.
    final StairDetail d = _detail();
    expect(d.refusal, isNull, reason: d.refusal);
    expect(d.marks, isNotEmpty);
  });
}
