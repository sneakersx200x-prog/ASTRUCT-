// The four end cases are the page's four, and the footing is its own question.
//
// Item ب of p.6-45 gives alpha = 10 at a column end connected to a base not
// designed for moment, whatever case that end carries. It is not a case: a case
// says what the members at the end are. Mixing the two put the worst reading on
// the chip that gave the best number, and a column designed on alpha = 1 by an
// engineer who thought he had picked the worst end.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

ColumnsConfig _config({required ColumnEndCase bottom, bool? baseMomentDesigned}) =>
    ColumnsConfig(
      fcu: 30,
      fy: 420,
      hGroundM: 6.0,
      hTypicalM: 6.0,
      beamMaxDepthMm: 300,
      braceX: BraceState.unbraced,
      braceY: BraceState.unbraced,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: bottom,
      baseMomentDesigned: baseMomentDesigned,
    );

ColumnsDesign _design(ColumnsConfig c) => ColumnsDesign(c, <ColumnLocation>[
      ColumnLocation(
        id: 1,
        type: ColumnType.interior,
        reactionKN: 900,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 300,
        myKNm: 150,
      ),
    ]);

void main() {
  test('a base not designed for moment gives alpha 10 at that end, over the '
      'case', () {
    // Case 1 at the bottom would be alpha 1 - the most restrained end.
    final ColumnsConfig asCase = _config(bottom: ColumnEndCase.one);
    expect(asCase.alphaAtBottomEnd, 1);
    final ColumnsConfig notMoment = _config(
      bottom: ColumnEndCase.one,
      baseMomentDesigned: false,
    );
    expect(notMoment.alphaAtBottomEnd, 10);
    // And it reaches the design: the table's case-1 cell is 1.20, and the
    // general route with alpha 1 at the top and 10 at the base is 2.30 - the
    // smaller of 1 + 0.15(11) = 2.65 and 2 + 0.3(1) = 2.30.
    expect(asCase.effectiveLength.ratio, 1.20);
    expect(notMoment.effectiveLength.ratio, closeTo(2.30, 1e-9));
    final ColumnGroupResult withBase = _design(asCase).groups.last;
    final ColumnGroupResult withoutBase = _design(notMoment).groups.last;
    expect(withoutBase.bMm, greaterThan(withBase.bMm),
        reason: 'a base not designed for moment must not come out lighter');
  });

  test('a base stated as designed for moments leaves the case to speak', () {
    final ColumnsConfig c = _config(
      bottom: ColumnEndCase.one,
      baseMomentDesigned: true,
    );
    expect(c.alphaAtBottomEnd, 1);
  });

  test('nobody having answered the footing question does not invent an answer',
      () {
    final ColumnsConfig c = _config(bottom: ColumnEndCase.one);
    expect(c.baseMomentDesigned, isNull);
    expect(c.alphaAtBottomEnd, 1, reason: 'the case still speaks when the base '
        'is unstated; the page has no default for a footing');
  });

  test('the four chips carry the four cases of p.6-45, in their own words', () {
    expect(ColumnEndCase.one.label, contains('at least the column side deep'));
    expect(ColumnEndCase.two.label, contains('shallower than the column'));
    expect(ColumnEndCase.three.label, contains('not designed to prevent rotation'));
    expect(ColumnEndCase.four.label, contains('cantilever'));
    for (final ColumnEndCase c in ColumnEndCase.values) {
      expect(c.label.toLowerCase(), isNot(contains('base not designed')),
          reason: 'the footing is item ب, not one of the four cases');
      expect(c.label.toLowerCase(), isNot(contains('footing')),
          reason: 'a footing clause inside a case is the confusion this guards');
    }
  });
}
