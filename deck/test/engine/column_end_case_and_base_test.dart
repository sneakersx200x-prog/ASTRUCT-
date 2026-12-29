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
import '../fixtures/cover_fixture.dart';

ColumnsConfig _config({required ColumnEndCase bottom, bool? baseMomentDesigned}) =>
    ColumnsConfig(coverMm: testCoverMm, 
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
        xIndex: 0,
        yIndex: 0,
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

  test('alpha typed outside the page range is clamped, and the card says so', () {
    // 0.80 at the top is under the page's floor of 1 (a fully fixed end), so
    // 6-34b takes 2 + 0.3 x 1 = 2.30, not 2 + 0.3 x 0.8 = 2.24. The number is
    // the page's, and the engineer is told his 0.80 was not used as typed.
    final ColumnsConfig c = ColumnsConfig(coverMm: testCoverMm, 
      fcu: 30,
      fy: 420,
      hGroundM: 6.0,
      hTypicalM: 6.0,
      beamMaxDepthMm: 300,
      braceX: BraceState.unbraced,
      braceY: BraceState.unbraced,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      alphaTop: 0.8,
      alphaBottom: 10,
    );
    expect(c.alphaTopUsed, 1.0);
    // A stated alpha puts the design on the general route, so there is nothing
    // left to compare it with: the row that used to print the table's 1.20
    // beside it is gone, and 2.30 is the number that designs the column.
    expect(c.effectiveLengthGeneralComparison, isNull);
    expect(c.effectiveLength.ratio, closeTo(2.30, 1e-9),
        reason: 'the general route governs once alpha is stated');
    expect(c.alphaClampNote, isNotNull);
    expect(c.alphaClampNote!.args, <String>['0.80', '1.00']);
  });

  test('alpha inside the page range is used as typed, with no note', () {
    final ColumnsConfig c = ColumnsConfig(coverMm: testCoverMm, 
      fcu: 30,
      fy: 420,
      hGroundM: 6.0,
      hTypicalM: 6.0,
      beamMaxDepthMm: 300,
      braceX: BraceState.unbraced,
      braceY: BraceState.unbraced,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      alphaTop: 1.2,
      alphaBottom: 10,
    );
    expect(c.alphaClampNote, isNull);
    // 6-34a: 1 + 0.15 x 11.2 = 2.68; 6-34b: 2 + 0.3 x 1.2 = 2.36; the smaller.
    expect(c.effectiveLength.ratio, closeTo(2.36, 1e-9));
    expect(c.effectiveLength.source, kEffectiveLengthGeneralUnbraced);
  });

  test('a stated alpha governs; the table governs only when nobody measured '
      'the joint', () {
    // Braced, case 1 at both ends: the table prints 0.75, and the general route
    // with alpha 1 at both ends is the smaller of 0.7 + 0.05 x 2 = 0.80 and
    // 0.85 + 0.05 x 1 = 0.90, so 0.80. A design that took the smaller of the
    // two routes would take 0.75 by accident here; one that took the larger
    // would take 0.80.
    //
    // The rule this pins: an alpha is the joint measured (Eq [6-35] is that
    // joint's own stiffness ratio), and the tables are a substitute for a joint
    // nobody measured - so a stated alpha puts the design on 0.80, and the
    // table's 0.75 is the answer only when no alpha is stated. This used to be
    // the other way round: the table governed whatever was typed, and the
    // general route was a row printed beside it.
    final ColumnsConfig c = ColumnsConfig(coverMm: testCoverMm, 
      fcu: 30,
      fy: 420,
      hGroundM: 6.0,
      hTypicalM: 6.0,
      beamMaxDepthMm: 300,
      braceX: BraceState.braced,
      braceY: BraceState.braced,
      braceWallsConcrete: true,
      braceSymmetric: true,
      braceNoLargeOpenings: true,
      braceNoSuddenStiffness: true,
      braceUniformLoads: true,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      alphaTop: 1,
      alphaBottom: 1,
    );
    expect(c.effectiveLength.ratio, closeTo(0.80, 1e-9));
    expect(c.effectiveLength.source, kEffectiveLengthGeneralBraced);

    // The same ends with no alpha stated: the table's cell is the answer, and
    // it is the one this building was designed on before an analysis measured
    // its joints.
    final ColumnsConfig noAlpha = ColumnsConfig(coverMm: testCoverMm,
      fcu: 30,
      fy: 420,
      hGroundM: 6.0,
      hTypicalM: 6.0,
      beamMaxDepthMm: 300,
      braceX: BraceState.braced,
      braceY: BraceState.braced,
      braceWallsConcrete: true,
      braceSymmetric: true,
      braceNoLargeOpenings: true,
      braceNoSuddenStiffness: true,
      braceUniformLoads: true,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );
    expect(noAlpha.effectiveLength.ratio, 0.75);
    expect(noAlpha.effectiveLength.source, kEffectiveLengthTableBraced);
  });
}
