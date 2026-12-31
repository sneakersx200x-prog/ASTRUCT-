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
import '../fixtures/cover_fixture.dart';

ColumnsDesign _design({double reactionKN = 300, double mxKNm = 40}) =>
    ColumnsDesign(
      ColumnsConfig(coverMm: testCoverMm, 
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
        xIndex: 0,
        yIndex: 0,
          type: ColumnType.interior,
          reactionKN: reactionKN,
        deadKN: null,
        baseDeadKN: null,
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

  test('a 250 mm column is raised on 20 mm, not on 12.5', () {
    // Reaction 120 kN, Mx 10 kNm on a 250 mm interior column. The first group
    // settles at b = h = 250, pu = 625.296875 kN, H0/H = 1.20 (table 6-2,
    // (1,1)) on a clear height of 2.80 m, so lambda = 1.20 x 2800 / 250 =
    // 13.44 and the column is slender (limit 10).
    final d = _design(reactionKN: 120, mxKNm: 10);
    final g = d.groups.first;
    expect(g.bMm, 250);
    expect(g.hMm, 250);
    // delta = lambda_mm^2 / (2000 b) = 3360^2 / (2000 x 250) = 22.5792 mm,
    //   on both axes.
    final delta = 3360 * 3360 / (2000 * 250);
    // The group carries the whole joint moment: share = 1.0, because this
    // fixture puts one column at the joint and a single column has no other to
    // share it with. The 0.50 written here first was an assumption about two
    // equal columns above and below, and this fixture has one.
    //   ex = 1.00 x 10 000 / 625.296875 + 22.5792 - 20 = 18.5755 mm
    //   ey = 0                       + 22.5792 - 20 =  2.5792 mm
    //   pd = 625.296875 (1 + 6 x 18.5755/250 + 6 x 2.5792/250) = 942.71 kN
    final ex = 1.0 * 10 * 1000 / g.puKN + delta - minEccentricityMm(250);
    final ey = delta - minEccentricityMm(250);
    expect(g.pdKN, closeTo(g.puKN * (1 + 6 * ex / 250 + 6 * ey / 250), 0.01));
    // With the 12.5 mm floor the engine used on this line, ex = 18.0755 and
    // ey = 10.0792, and the same arithmetic gives 1047.9 kN - a section sized
    // on a smaller eccentricity than the page prints.
    final exOld = 1.0 * 10 * 1000 / g.puKN + delta - 12.5;
    final eyOld = delta - 12.5;
    expect(
      g.pdKN,
      lessThan(g.puKN * (1 + 6 * exOld / 250 + 6 * eyOld / 250)),
    );
  });
}
