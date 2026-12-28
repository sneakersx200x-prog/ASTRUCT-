// The bearing under the column, 4-2-4-1 p.4-49, at the footing.
//
// The beam and the corbel have this check; the footing did not, and a footing
// is where the column's whole load arrives on a footprint the concrete under it
// has to carry. A1 is the column's footprint. A2 is the base of the 1:2 pyramid
// inside the footing, taken from the footing's real plan dimensions - a 2.00 m
// pad under a 450 mm column gives sqrt(A2/A1) = 4.44, and the clause's ceiling
// of 2 is what applies.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/bearing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/results/check.dart';

const FootingsConfig _config = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

FootingResult _row({double puKN = 1000, double mx = 0}) =>
    FootingsDesign(_config, <FootingInput>[
      FootingInput(
        code: 'B-G1',
        type: FootingType.interior,
        puKN: puKN,
        deadKN: puKN / 1.4,
        columnBMm: 450,
        columnHMm: 450,
        mxKNm: mx,
        myKNm: 0,
      ),
    ]).results.first;

void main() {
  test('a 2.00 m pad under a 450 mm column takes the cap of 2', () {
    // A2 is the pyramid's base, but never more than the pad that resists it:
    // 2.00 x 2.00 = 4.0e6 mm2 against A1 = 202 500 mm2.
    final double a2 = bearingA2FromSpread(
      widthMm: 450,
      lengthMm: 450,
      depthMm: 600,
      resistingSurfaceMm2: 2.0 * 2.0 * 1000000,
    );
    expect(a2, 2.0 * 2.0 * 1000000);
    expect(
      bearingConfinement(a1Mm2: 450 * 450, a2Mm2: a2),
      kBearingConfinementCap,
    );
  });

  test('a pad too small to hold the pyramid gets the spread it has', () {
    // 0.80 x 0.80 pad, 450 column, 150 thick: the pad itself is the limit, and
    // the factor is 1.78, not the cap. The ceiling is checked, not assumed.
    final double a2 = bearingA2FromSpread(
      widthMm: 450,
      lengthMm: 450,
      depthMm: 150,
      resistingSurfaceMm2: 0.8 * 0.8 * 1000000,
    );
    expect(a2, 0.8 * 0.8 * 1000000);
    final double factor = bearingConfinement(a1Mm2: 450 * 450, a2Mm2: a2);
    expect(factor, closeTo(1.7776, 0.001));
    expect(factor, lessThan(kBearingConfinementCap));
  });

  test('every footing row carries the check, with its own numbers', () {
    final FootingResult row = _row();
    expect(row.bearing.source.reference, contains('4-2-4-1'));
    expect(row.bearing.value, closeTo(1000 * 1000, 1));
    // 0.67 x A1 x f_cu/gamma_c x 2, with A1 = 450 x 450 and f_cu/gamma_c = 20.
    expect(row.bearing.limit, closeTo(0.67 * 450 * 450 * 20 * 2, 1));
    expect(row.bearing.verdict, CheckVerdict.pass);
  });

  test('a column the footprint cannot carry fails, and says by how much', () {
    // The same 450 mm footprint with 6 MN on it: the pad grows, but the bearing
    // is a property of the column's area and the concrete, not of the pad, so
    // the check is what catches it.
    final FootingResult row = _row(puKN: 6000);
    expect(row.bearing.verdict, CheckVerdict.fail);
    expect(row.bearing.value, greaterThan(row.bearing.limit!));
  });
}
