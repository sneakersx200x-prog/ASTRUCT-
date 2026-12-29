// The sheet's own route for the column's effective length: `Inputs!C106` states
// H0/H by hand and `Inputs!C140` says where it came from.
//
// The engine used to read the ratio from table 6-1 or 6-2 only, and a project
// that stated no end cases got no column at all. The sheet does state one - ke =
// 1.00 on an unbraced building - and table 6-2's lowest cell is 1.20, so the
// stated factor is below the table. The design runs on it and the row carries
// the mark; it is not refused, and it is not silently accepted.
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

  test('the config takes the stated factor over the end-case pair', () {
    const ColumnsConfig c = ColumnsConfig(fcu: 30, fy: 400, keManual: 1.0,
      // The building is stated: an unstated bracing state is a refusal now.
      brace: BraceState.unbraced,
    );
    expect(c.effectiveLength.ok, isTrue);
    expect(c.effectiveLength.ratio, 1.0);
    // No end cases stated at all: the stated factor is what makes it design.
    expect(c.topEndCase, isNull);
    expect(c.keMark, isNotNull);
    expect(c.keMark, contains('1.00'));
    expect(c.keMark, contains('1.20'));
  });

  test('without a stated factor the end cases still decide, and no mark', () {
    const ColumnsConfig c = ColumnsConfig(
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
      // The building is stated: an unstated bracing state is a refusal now.
      brace: BraceState.unbraced,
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
      // The building is stated: an unstated bracing state is a refusal now.
      brace: BraceState.unbraced,
    );
    final ColumnsDesign d = ColumnsDesign(c, <ColumnLocation>[
      const ColumnLocation(
        id: 1,
        type: ColumnType.interior,
        reactionKN: 900,
        baseDeadKN: null,
        mxKNm: 40,
        myKNm: 30,
      ),
    ]);
    expect(d.effectiveLengthRefused, isFalse);
    expect(d.groups, isNotEmpty);
    expect(d.groups.first.keMark, isNotNull);
  });
}
