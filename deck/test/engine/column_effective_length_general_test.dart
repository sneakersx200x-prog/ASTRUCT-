// The general route of p.6-44: Eq [6-33a/b] braced, Eq [6-34a/b] unbraced, with
// alpha from Eq [6-35] and the page's own 10 at a base not designed for moment.
//
// The two printed tables carry end cases 1 to 3 at the bottom, so a cantilever
// column - a case-4 end - had no H0 at all and was refused. The clause prints
// the route for exactly that column, and this is it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import '../fixtures/cover_fixture.dart';

ColumnsConfig _config({
  ColumnEndCase? top,
  ColumnEndCase? bottom,
  BraceState brace = BraceState.unbraced,
  double? alphaTop,
  double? alphaBottom,
  bool conditions = false,
}) => ColumnsConfig(coverMm: testCoverMm, 
  fcu: 30,
  fy: 420,
  brace: brace,
  braceWallsConcrete: conditions,
  braceSymmetric: conditions,
  braceNoLargeOpenings: conditions,
  braceNoSuddenStiffness: conditions,
  braceUniformLoads: conditions,
  topEndCase: top,
  bottomEndCase: bottom,
  alphaTop: alphaTop,
  alphaBottom: alphaBottom,
);

void main() {
  test('a column with a case-4 base reads 6-34a and 6-34b at alpha 10 and 1',
      () {
    // A case-4 bottom end has no cell in either table, so the general route
    // reads it: alpha 10 at the unrestrained end (case 4) and 1 at the fully
    // fixed one (case 1). 6-34a gives 1 + 0.15(11) = 2.65 and 6-34b gives
    // 2 + 0.3(1) = 2.30, so 2.30 governs - the same number the table prints,
    // 2.20, to within its own rounding.
    final ColumnsConfig c = _config(
      top: ColumnEndCase.one,
      bottom: ColumnEndCase.four,
    );
    final EffectiveLength e = c.effectiveLength;
    expect(e.ok, isTrue);
    expect(e.ratio, closeTo(2.30, 1e-9));
    expect(e.source, kEffectiveLengthGeneralUnbraced);
  });

  test('the pair the table does print keeps the table: case 4 top, case 1 base '
      'is 2.20', () {
    // The table prints this cell, so it is read from the table and not from the
    // general route - which is the clause's own order (the tables are allowed
    // for an ordinary building). The two disagree for the same ends: the table
    // gives 2.20 where Eq 6-34a/b at alpha 10 and 10 gives 4.00. The table is
    // what is applied, and the difference is recorded in the report.
    final ColumnsConfig c = _config(
      top: ColumnEndCase.four,
      bottom: ColumnEndCase.one,
    );
    expect(c.effectiveLength.ratio, closeTo(2.20, 1e-9));
    expect(c.effectiveLength.source, kEffectiveLengthTableUnbraced);
  });

  test('a stated alpha at the base replaces the cap, and the smaller equation '
      'governs', () {
    // alpha 1 at the base (fully fixed, the bottom of the page's range) and 10
    // at the free top: 6-34a gives 1 + 0.15(11) = 2.65, 6-34b gives
    // 2 + 0.3(1) = 2.3, so 2.3 governs.
    final ColumnsConfig c = _config(
      top: ColumnEndCase.four,
      bottom: ColumnEndCase.two,
      alphaBottom: 1,
    );
    final EffectiveLength e = c.effectiveLength;
    expect(e.ok, isTrue);
    expect(e.ratio, closeTo(2.3, 1e-9));
  });

  test('a monolithic base with no stated alpha is refused, and the sentence '
      'names alpha', () {
    final ColumnsConfig c = _config(
      top: ColumnEndCase.four,
      bottom: ColumnEndCase.two,
    );
    final EffectiveLength e = c.effectiveLength;
    expect(e.ok, isFalse);
    expect(e.refusalKey, kEffectiveLengthGeneralNoAlpha);
  });

  test('a case-4 end in a braced building keeps the table refusal', () {
    final ColumnsConfig c = _config(
      top: ColumnEndCase.four,
      bottom: ColumnEndCase.one,
      brace: BraceState.braced,
      conditions: true,
    );
    final EffectiveLength e = c.effectiveLength;
    expect(e.ok, isFalse);
    expect(e.refusalKey, kEffectiveLengthTopNotInTable);
  });

  test('the cantilever is designed, not refused with an empty table', () {
    final ColumnsDesign d = ColumnsDesign(
      _config(top: ColumnEndCase.one, bottom: ColumnEndCase.four),
      <ColumnLocation>[
        ColumnLocation(
          id: 1,
        xIndex: 0,
        yIndex: 0,
          type: ColumnType.interior,
          reactionKN: 800,
          deadKN: null,
          baseDeadKN: null,
          mxKNm: 120,
          myKNm: 60,
        ),
      ],
    );
    expect(d.groups, isNotEmpty);
    expect(d.effectiveLengthRefused, isFalse);
    expect(d.effectiveLength.ratio, closeTo(2.30, 1e-9));
  });
}
