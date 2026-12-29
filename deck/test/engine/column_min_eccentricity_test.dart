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

import 'dart:math' as math;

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
    // The section the demand asks for at 300: the design moment is the whole
    // of this column's own analysis moment (the frame already distributed the
    // joint), so the demand is larger than the halved one this test used to
    // read and the section grew from 250 to 300. 0.05 x 300 = 15 is still
    // under the printed 20 mm floor, so the rule under test still decides.
    expect(g.bMm, 300);
    expect(g.hMm, 300);
    // H0/H = 1.20 (table 6-2, (1,1)) on a clear height of 2.80 m:
    //   lambda = 1.20 x 2800 / 300 = 11.20, over the 10 limit: slender.
    final double lambdaMm = 1.20 * 2800;
    final double delta = lambdaMm * lambdaMm / (2000 * 300);
    //   ex = 1.0 x 10 000 / 632.3625 + 18.816 - 20 = 14.6298 mm
    //   ey = 0 + 18.816 - 20 < 0, floored at zero
    final double ex = 1.0 * 10 * 1000 / g.puKN + delta - minEccentricityMm(300);
    final double ey = math.max(0, delta - minEccentricityMm(300));
    expect(g.pdKN, closeTo(g.puKN * (1 + 6 * ex / 300 + 6 * ey / 300), 0.01));
    // With the 12.5 mm floor the engine used on this line, ex = 22.1298 and the
    // same arithmetic gives 912.3 kN - a section sized on a smaller
    // eccentricity than the page prints.
    final double exOld = 1.0 * 10 * 1000 / g.puKN + delta - 12.5;
    final double eyOld = math.max(0, delta - 12.5);
    expect(
      g.pdKN,
      lessThan(g.puKN * (1 + 6 * exOld / 300 + 6 * eyOld / 300)),
    );
  });
}
