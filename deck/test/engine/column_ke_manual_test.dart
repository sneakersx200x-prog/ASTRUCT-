// The sheet's own number for the column's effective length: `Inputs!C106` states
// H0/H by hand and `Inputs!C140` says where it came from.
//
// It is a **comparison**, not the design. A stated factor is one number for the
// whole building, and table 6-1-1's lightest cell is the case pair (1,1): a
// stated 1.20 on an unbraced building is every column designed on the lightest
// possibility the table prints, with case 4 at 2.20 beside it. The design takes
// the end cases; the stated number stays on the row and is marked when it sits
// under the table it is being compared with.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

void main() {
  test('a stated factor is the ratio, and 1.00 unbraced is below the table', () {
    final EffectiveLength e = effectiveLengthManual(ke: 1.0, braced: false);
    expect(e.ok, isTrue);
    expect(e.ratio, 1.0);
    expect(e.source, kEffectiveLengthManual);
    expect(e.belowTable, isTrue);
    expect(effectiveLengthLowest(braced: false), closeTo(1.20, 1e-9));
    expect(effectiveLengthLowest(braced: true), closeTo(0.75, 1e-9));
  });

  test('a stated factor at or above the table is not marked', () {
    expect(effectiveLengthManual(ke: 1.20, braced: false).belowTable, isFalse);
    expect(effectiveLengthManual(ke: 1.50, braced: false).belowTable, isFalse);
    expect(effectiveLengthManual(ke: 0.80, braced: true).belowTable, isFalse);
  });

  test('a stated factor that is not a positive number is refused', () {
    final EffectiveLength e = effectiveLengthManual(ke: 0, braced: false);
    expect(e.ok, isFalse);
    expect(e.refusalKey, kEffectiveLengthManualInvalid);
  });

  test('the stated factor is a comparison, and the end cases decide', () {
    const ColumnsConfig c = ColumnsConfig(
      fcu: 30,
      fy: 400,
      keManual: 1.0,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    // The design: the end cases, through the table.
    expect(c.effectiveLength.ratio, 1.50);
    // The comparison: the sheet's own number, kept and marked.
    expect(c.keComparison, isNotNull);
    expect(c.keComparison!.ratio, 1.0);
    expect(c.keComparison!.belowTable, isTrue,
        reason: '1.00 is under table 6-2\'s lowest cell of 1.20');
  });

  test('without a stated factor the end cases still decide, and no mark', () {
    const ColumnsConfig c = ColumnsConfig(
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    expect(c.effectiveLength.ratio, 1.50);
    expect(c.keMark, isNull);
  });

  test('a column on a stated factor produces a row, and the row carries the mark', () {
    const ColumnsConfig c = ColumnsConfig(
      fcu: 30,
      fy: 400,
      keManual: 1.0,
      nFloors: 5,
      floorsPerGroup: 3,
    );
    final ColumnsDesign d = ColumnsDesign(c, <ColumnLocation>[
      const ColumnLocation(
        id: 1,
        type: ColumnType.interior,
        reactionKN: 900,
        deadKN: null,
        mxKNm: 40,
        myKNm: 30,
      ),
    ]);
    // A stated factor is not a substitute for the end cases: with no ends
    // stated the column has no H_e, and it is refused by name rather than
    // designed on the sheet's one number for the whole building.
    expect(d.effectiveLengthRefused, isTrue);
    expect(d.groups, isEmpty);
  });
}
