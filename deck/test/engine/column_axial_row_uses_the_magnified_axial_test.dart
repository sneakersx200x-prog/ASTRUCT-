// The axial row divides the number the sheet's utilisation divides.
//
// The row took the raw Pu and the utilisation took pd - Pu raised for
// slenderness and for the eccentricity the joint moments give it - so one
// column printed "Util 0.99" over a green axial row at 0.90. The demand a check
// compares is the demand the design used.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

ColumnsConfig _config() => ColumnsConfig(coverMm: testCoverMm, 
      fcu: 30,
      fy: 420,
      hGroundM: 6.0,
      hTypicalM: 6.0,
      beamMaxDepthMm: 300,
      braceX: BraceState.unbraced,
      braceY: BraceState.unbraced,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );

ColumnGroupResult _group({double reactionKN = 900}) =>
    ColumnsDesign(_config(), <ColumnLocation>[
      ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: reactionKN,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 300,
        myKNm: 150,
      ),
    ]).groups.last;

void main() {
  test('the axial row is pd against the capacity, and its verdict is the '
      'utilisation\'s', () {
    final ColumnGroupResult g = _group();
    final ColumnCheck axial =
        columnChecks(g, lambdaLimit: 0).firstWhere((ColumnCheck c) => c.id == 'axial');
    expect(axial.value, g.pdKN);
    expect(axial.limit, g.pCapKN);
    // The row's ratio is the utilisation the sheet prints, not a smaller one.
    final double ratio = g.pdKN / g.pCapKN;
    expect(ratio, closeTo(g.axialUtil, 1e-9));
    expect(g.pdKN, greaterThan(g.puKN));
  });

  test('exactly at the limit is a pass, and 1e-9 of it is too', () {
    // The rule the reviewer set: a clause that says «لا يزيد عن» includes the
    // equal value, so a demand exactly at its limit is inside the rule. It was
    // REVIEW here, which made a column designed to the millimetre come back a
    // question. The float noise is the other half of the same rule: 0.1 + 0.2
    // is 1.0000000001 over, and one bit of a float is not a failure.
    expect(verdictAgainst(value: 100, limit: 100), CheckVerdict.pass);
    expect(verdictAgainst(value: 100.0, limit: 100.0), CheckVerdict.pass);
    expect(verdictAgainst(value: 100 + 1e-10, limit: 100), CheckVerdict.pass);
    // The review band is below the limit, and it did not move.
    expect(verdictAgainst(value: 95, limit: 100), CheckVerdict.review);
    expect(verdictAgainst(value: 94, limit: 100), CheckVerdict.pass);
    expect(verdictAgainst(value: 100.5, limit: 100), CheckVerdict.fail);
  });
}
