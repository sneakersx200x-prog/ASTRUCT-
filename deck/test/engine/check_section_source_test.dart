// The section mode is checked against the project's design, and this is what
// keeps it that way.
//
// It used to check a section the engineer typed against the workbook's frozen
// cells - `Calc!B51+Calc!B401`, another building's reactions - on every build,
// in a mode anybody can press. The engine now takes the design from the caller,
// and the screen hands it the project's. Two things have to stay true: no
// caller gets a silent workbook fallback, and no design is built without one.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import '../fixtures/cover_fixture.dart';

void main() {
  test('no design to check against is a refusal that names itself', () {
    final SectionCheck s = checkSection(
      config: const ColumnsConfig(
    brace: BraceState.unbraced,fcu: 30, fy: 420, coverMm: testCoverMm),
      bMm: 450,
      hMm: 450,
    );
    expect(s.buildable, isFalse);
    expect(s.refusal, kSectionNoProject);
    expect(s.groups, isEmpty, reason: 'no rows without a design');
  });

  test('the design comes from the caller, not from the workbook', () {
    var asked = 0;
    final SectionCheck s = checkSection(
      config: const ColumnsConfig(
    brace: BraceState.unbraced,fcu: 30, fy: 420, coverMm: testCoverMm),
      bMm: 450,
      hMm: 450,
      designWith: (Map<String, double> ov) {
        asked++;
        return ColumnsDesign(
          const ColumnsConfig(
    brace: BraceState.unbraced,fcu: 30, fy: 420, coverMm: testCoverMm),
          const <ColumnLocation>[],
        );
      },
    );
    expect(asked, greaterThan(0), reason: 'the caller builds the design');
    expect(s.refusal, isNot(kSectionNoProject));
  });

  test('the screen never reaches the workbook reference', () {
    final src = File('lib/screens/column/columns_screen.dart').readAsStringSync();
    expect(src.contains('workbookReferenceDesign'), isFalse,
        reason: 'the live path is the project\'s analysis; the workbook '
            'reference is for comparison and tests only');
    expect(src.contains('designWith:'), isTrue,
        reason: 'the section mode hands checkSection the project\'s design');
  });
}
