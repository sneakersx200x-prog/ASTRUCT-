// The size the engine computes is the size it builds, and no step is taken
// above the smallest one that carries its own demand.
//
// Two numbers used to sit on one row: the sizing loop's resting size (published
// as `computedBMm`) and the section the row was actually built at (`bMm`). The
// stacking rule, the self-weight settle and an override could each move the
// second without the first, so a card printed "computed 600" beside a column
// built 650 - a demand the section it described did not have. The published
// number is the adopted one now, and this holds it there across a sweep.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import '../fixtures/cover_fixture.dart';

ColumnsDesign _design(
  double reactionKN, {
  double mxKNm = 300,
  double myKNm = 150,
  ColumnType type = ColumnType.interior,
}) => ColumnsDesign(
  const ColumnsConfig(coverMm: testCoverMm, 
    fcu: 30,
    fy: 420,
    nFloors: 5,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  ),
  <ColumnLocation>[
    ColumnLocation(
      id: 8,
        xIndex: 0,
        yIndex: 0,
      type: type,
      reactionKN: reactionKN,
      deadKN: null,
      baseDeadKN: null,
      mxKNm: mxKNm,
      myKNm: myKNm,
    ),
  ],
);

void main() {
  test('the size published is the size the row is built at', () {
    // The reference column, swept over the range a building actually loads it
    // in, and the same column with an edge moment and a corner's factor.
    for (final ColumnType type in ColumnType.values) {
      if (type == ColumnType.none) continue;
      for (double r = 200; r <= 4000; r += 25) {
        final ColumnsDesign design = _design(r, type: type);
        expect(design.groups, isNotEmpty);
        for (final ColumnGroupResult g in design.groups) {
          expect(
            g.computedBMm,
            closeTo(g.bMm, 1e-9),
            reason: '${g.code} at ${r} kN: computed B is not the built B',
          );
          expect(
            g.computedHMm,
            closeTo(g.hMm, 1e-9),
            reason: '${g.code} at ${r} kN: computed H is not the built H',
          );
        }
      }
    }
  });

  test('the published size carries its own demand', () {
    for (double r = 200; r <= 4000; r += 25) {
      final ColumnsDesign design = _design(r);
      for (final ColumnGroupResult g in design.groups) {
        expect(
          g.requiredBAtSizeMm,
          lessThanOrEqualTo(g.bMm + 1e-9),
          reason: '${g.code} at ${r} kN',
        );
        expect(
          g.requiredHAtSizeMm,
          lessThanOrEqualTo(g.hMm + 1e-9),
          reason: '${g.code} at ${r} kN',
        );
        expect(g.sizeSettled, isTrue, reason: '${g.code} at ${r} kN');
      }
    }
  });

  test('a 600 demand comes back as 600, not the step above it', () {
    // 300 kN on the reference column: the sizing rule asks for 600 at 600, so
    // the column is 600. It used to be published as 600 and built as 600 here,
    // and as 600 published / 650 built a few rows up the stack; the number and
    // the section are one number now, and this is the row that says so.
    final ColumnsDesign design = _design(300);
    final ColumnGroupResult g = design.groups.last;
    expect(g.bMm, 600);
    expect(g.hMm, 600);
    expect(g.computedBMm, 600);
    expect(g.requiredBAtSizeMm, lessThanOrEqualTo(600));
    expect(g.sizeCarriedByStep, isFalse, reason: g.code);
  });
}
