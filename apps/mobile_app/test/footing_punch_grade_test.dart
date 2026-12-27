// The footing's punching and one-way shear resistances are the project's
// concrete, not a number frozen at C30.
//
// The punching resistance is 4-2-2-3: 4-46-a and 4-46-b, both of them a
// multiple of sqrt(fcu / gamma_c), with 4-46-c's ceiling
// 0.316 lambda_s sqrt(fcu / gamma_c). The one-way shear is Eq [4-29] under
// 4-2-2-2, 0.16 sqrt(fcu / gamma_c).
//
// The two figures his workbook stores for them on C30 - 1.41319496177987 and
// 0.715541752799933 - are what those two expressions give at 30 MPa and
// gamma_c 1.5. They are a result at one grade, and they must not be what the
// code holds: a footing asked for on C25 or C40 has to move, and this is the
// test that fails if anyone ever writes the evaluated number back in.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/footing_engine.dart';

FootingsDesign designAt(double fcu) => FootingsDesign(
  FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: fcu,
    fy: 400,
    serviceRatio: 1.44496908375492,
  ),
  const [
    FootingInput(
      code: 'F1',
      type: FootingType.interior,
      puKN: 2000,
      columnBMm: 500,
      columnHMm: 500,
      mxKNm: 0,
      myKNm: 0,
    ),
  ],
);

void main() {
  final c25 = designAt(25).results.single;
  final c30 = designAt(30).results.single;
  final c40 = designAt(40).results.single;

  test('at C30 the punching resistance is the value his sheet stores', () {
    // 0.316 sqrt(30 / 1.5) = 0.316 sqrt(20), which is his C280.
    expect(c30.punchQcupNmm2, closeTo(1.41319496177987, 1e-12));
  });

  test('the punching resistance moves with the grade', () {
    expect(c25.punchQcupNmm2, lessThan(c30.punchQcupNmm2));
    expect(c40.punchQcupNmm2, greaterThan(c30.punchQcupNmm2));
    // q_cup goes with sqrt(fcu): 40 against 25 is sqrt(40/25).
    expect(c40.punchQcupNmm2 / c25.punchQcupNmm2, closeTo(1.264911, 1e-5));
  });

  test('the one-way shear depth moves with the grade', () {
    // d_shear is the load over the resistance, so a stronger concrete asks for
    // a shallower footing: the resistance itself is 0.16 sqrt(fcu / gamma_c),
    // and 0.715541752799933 is what it is at C30, not what it is written as.
    expect(c25.dShear, greaterThan(c30.dShear));
    expect(c40.dShear, lessThan(c30.dShear));
    // And the footing itself: a stronger concrete is a shallower pad, and the
    // thickness the design adopts follows the shear and punching depths.
    expect(c40.thicknessMm, lessThanOrEqualTo(c25.thicknessMm));
  });
}
