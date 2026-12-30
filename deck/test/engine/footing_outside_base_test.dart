// A footing whose resultant is outside the base is refused, not sized.
//
// e/B is the overturning moment over the resisting weight, divided by the base
// width. At half of it there is no contact left: the pad turns over. A pad in
// that state has no pressure, no reduced area and no bar area, and printing a
// steel area for it is printing a design nobody can build.
//
// The case that found this: on the reference building one row of
// footing_lateral_wired_test came out at e/B 0.511 - a corner column with 654.5
// kN of axial against its neighbour's 1113.2 - and the page printed a design.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';

const FootingsConfig _config = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
  soilDensity: 18,
  concreteDensity: 25,
);

/// One column on a pad, with a lateral case that turns it over.
///
/// N = 300 kN, H = 400 kN at 1.0 m above the base: the overturning moment is
/// 400 kN.m against a resisting weight of 300 + pad + soil, so the resultant
/// sits far outside a 1.5 m pad and the pad is refused.
FootingInput _input({required double momentKNm}) => FootingInput(
  name: 'C1',
  code: 'C1',
  type: FootingType.interior,
  puKN: 300,
  deadKN: 200,
  columnBMm: 400,
  columnHMm: 400,
  mxKNm: 20,
  myKNm: 0,
  seismicAxialKN: 300,
  horizontalKN: 400,
  lateralCaseName: 'S',
  overturningMomentKNm: momentKNm,
  frictionCoefficient: 0.5,
  requiredSlidingFactor: 1.5,
  requiredOverturningFactor: 1.5,
);

void main() {
  test('a pad the resultant leaves is refused by name, and sized for nothing',
      () {
    final FootingsDesign d = FootingsDesign(_config, <FootingInput>[
      _input(momentKNm: 900),
    ]);
    // Nothing was sized: the pad is not in the results, and the steel total is
    // zero because there is no footing to take steel.
    expect(d.results, isEmpty);
    expect(d.totalSteelKg, 0);
    // And the reason names it, with the ratio it was refused at.
    final String reasons =
        d.skipped.expand((s) => s.reasons).map((r) => r.key).join(' | ');
    expect(reasons, contains('outside the base itself'));
    expect(d.skipped.single.column, 'C1');
  });

  test('a pad the resultant stays inside is designed, and is not refused', () {
    // The same column with a moment the pad can hold: 120 kN.m against the same
    // resisting weight sits well inside half of the base.
    final FootingsDesign d = FootingsDesign(_config, <FootingInput>[
      _input(momentKNm: 120),
    ]);
    expect(d.results, hasLength(1));
    expect(
      d.skipped.expand((s) => s.reasons).map((r) => r.key).join(' | '),
      isNot(contains('outside the base itself')),
    );
    final FootingResult r = d.results.single;
    expect(r.kgTotal, greaterThan(0));
    expect(r.equilibrium!.eccentricityOverB(r.sizeBM), lessThan(0.5));
  });
}
