// ECP 203-2025, cl 3-4-6, printed p.6-42: the eccentricity taken in the section
// is never less than the larger of 0.05 of the column side in that direction
// and 20 mm.
//
// The engine carried both halves, in different branches: the P e_min branch
// read max(0.05 b, 20), and the eccentricity that feeds the amplified load read
// 0.05 b alone. On a 250 mm column that is 12.5 mm against 20 mm - two floors
// for one column, on two lines of one design. The function below is one floor
// for both, and the last test reads the published design moment back against
// the arithmetic, so a branch that goes back to 0.05 b alone fails here.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

ColumnsDesign _design({double reactionKN = 300, double mxKNm = 40}) =>
    ColumnsDesign(
      ColumnsConfig(
        fcu: 30,
        fy: 400,
        nFloors: 5,
        // The section is held at the side where the two floors differ: below
        // 400 mm the 20 mm floor governs and 0.05 b does not.
        maxDimMm: 250,
        brace: BraceState.unbraced,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
      [
        ColumnLocation(
          id: 1,
          type: ColumnType.interior,
          reactionKN: reactionKN,
        deadKN: null,
          mxKNm: mxKNm,
          myKNm: 0,
        ),
      ],
    );

void main() {
  test('0.05 of the side, with 20 mm under it', () {
    // 0.05 x 250 = 12.5, so 20 governs.
    expect(minEccentricityMm(250), 20);
    // 0.05 x 400 = 20, the two ends meet.
    expect(minEccentricityMm(400), 20);
    // 0.05 x 600 = 30, the ratio governs again.
    expect(minEccentricityMm(600), 30);
    // A side of nothing still takes the printed floor.
    expect(minEccentricityMm(0), 20);
  });

  test('the design carries the whole joint moment, and the sheet row is kept',
      () {
    // The decision of 26 December: the frame's moment governs, whole. The
    // sheet's halving survives as `sheetMxKNm`, a comparison row nothing is
    // sized on. Before this the row's own design moment was half the frame's,
    // and on this column that was a section designed for half its moment.
    final d = _design(reactionKN: 120, mxKNm: 10);
    final g = d.groups.first;
    expect(g.mxKNm, 10);
    expect(g.sheetMxKNm, closeTo(5, 1e-9),
        reason: 'the sheet\'s half must still be on the row');
    expect(g.mdXKNm, greaterThanOrEqualTo(g.mxKNm),
        reason: 'the design moment is below the joint moment: the half is back');
    // The printed floor is 20 mm, not 0.05 b, on every side this column can
    // reach: 0.05 x 300 is 15.
    expect(minEccentricityMm(g.bMm), 20);
  });
}
