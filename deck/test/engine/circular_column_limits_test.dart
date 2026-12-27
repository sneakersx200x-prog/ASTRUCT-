// The circular column's four slenderness limits, tested where the gap is.
//
// lambda_D = clear height / diameter. Table 6-8 allows 18 unbraced, and
// lambda_i = 4 lambda_D against 70 allows 17.5. A column at 17.8 passes the
// first and fails the second, which is the same gap the rectangular column has
// between its two columns of the table.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/circular_column.dart';

CircularColumnResult _design({
  required double clearHeightMm,
  bool? braced = false,
}) =>
    circularColumnDesign(
      CircularColumnInput(
        diameterMm: 400,
        clearHeightMm: clearHeightMm,
        coverMm: 40,
        barDiaMm: 16,
        linkDiaMm: 8,
        bars: 8,
        linkSpacingMm: 200,
        puKn: 1200,
        mxKnm: 40,
        myKnm: 30,
        fcu: 30,
        fy: 400,
        braced: braced,
      ),
    );

CircularCheck _check(CircularColumnResult r, String name) =>
    r.checks.firstWhere((c) => c.name == name);

void main() {
  test('lambda_D = 17.8 passes table 6-8 and fails lambda_i', () {
    // 17.8 x 400 = 7120 mm of clear height.
    final r = _design(clearHeightMm: 7120);
    final ceiling = _check(r, 'slenderness ceiling (6-8)');
    final lambdaI = _check(r, 'lambda_i (6-8)');
    expect(ceiling.state, CircularState.pass,
        reason: '17.8 is under the 18 of table 6-8');
    expect(lambdaI.state, CircularState.fail,
        reason: 'lambda_i = 4 x 17.8 = 71.2, over the 70 of table 6-8');
  });

  test('a stocky circular column passes both', () {
    final r = _design(clearHeightMm: 3000); // lambda_D = 7.5
    expect(_check(r, 'slenderness ceiling (6-8)').state, CircularState.pass);
    expect(_check(r, 'lambda_i (6-8)').state, CircularState.pass);
  });

  test('an unknown bracing computes none of the three limits', () {
    final r = _design(clearHeightMm: 7120, braced: null);
    expect(_check(r, 'slenderness').state, CircularState.notComputed);
    expect(_check(r, 'slenderness ceiling (6-8)').state,
        CircularState.notComputed);
    expect(_check(r, 'lambda_i (6-8)').state, CircularState.notComputed);
  });

  test('the effective length is named as an assumption, not a verdict', () {
    final r = _design(clearHeightMm: 3000);
    final check = _check(r, 'effective length (assumed)');
    expect(check.state, CircularState.notApplicable);
    expect(check.note, contains('k = 1.0'));
  });
}
