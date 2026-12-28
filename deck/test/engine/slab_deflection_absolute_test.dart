// Slab deflection against numbers computed by hand, not by the engine.
//
// `slab_deflection.dart` (457 lines) had no test at all on `deck-main` at
// `30c6355`, and it is the check that stands in when the thickness exemption
// does not: a panel outside Eq 4-82's five conditions is designed on the numbers
// in this file.
//
// Every anchor below is arithmetic done independently of the engine, from the
// equation the file itself cites. Where the code prints a value it is the
// code's; where it does not, the comment says so and the test still pins the
// number, because a section analysis that drifts is as wrong as a clause that
// drifts.
//
//   creep, Eq [4-73], p.4-62:      zeta / (1 + 50 mu') = 2.00 / 1.20
//   f_ctr, Eq [4-71-b], p.4-62:    0.6 sqrt(30) = 3.286335345 N/mm2  (f_y <= 500)
//   M_cr, Eq 4-71-a, p.4-62:       f_ctr I_g / y_t
//   I_cr, transformed section:     b x^2/2 = n A_s (d - x), then I about x
//   I_e, Eq 4-70, p.4-61:          (M_cr/M_a)^3 I_g + (1 - (M_cr/M_a)^3) I_cr
//   I_e continuous, Eqs 4-72-a/b:  0.70 mid + 0.15 (end1 + end2)
//   deflection, structural analysis (the code prints no coefficient here):
//                                  factor w L^4 / (E I)
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_deflection.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-6,
}) {
  final delta = actual - expected;
  final pct = expected == 0 ? double.infinity : delta / expected * 100;
  expect(
    actual,
    closeTo(expected, tolerance),
    reason:
        '$what\n'
        '  source    : $source\n'
        '  old value : $expected\n'
        '  new value : $actual\n'
        '  difference: $delta (${pct.toStringAsFixed(3)}%)',
  );
}

void main() {
  test('the creep factor is Eq [4-73]', () {
    // No compression steel: the denominator is 1 and the creep factor is zeta.
    _pin(
      'zeta 2.00 (five years or more) with no compression steel',
      'ECP 203/2025 Eq [4-73], p.4-62: zeta / (1 + 50 mu\'), mu\' = 0',
      2.0,
      creepFactor(zeta: 2.00, muDash: 0),
    );
    _pin(
      'the same with mu\' = 0.004',
      'Eq [4-73] with the compression ratio entered',
      2.00 / (1 + 50 * 0.004),
      creepFactor(zeta: 2.00, muDash: 0.004),
      tolerance: 1e-12,
    );
    // The four duration factors the page prints, so a change to the enum shows.
    _pin('three months', 'p.4-62', 1.00, LoadDuration.threeMonths.zeta);
    _pin('six months', 'p.4-62', 1.20, LoadDuration.sixMonths.zeta);
    _pin('twelve months', 'p.4-62', 1.40, LoadDuration.twelveMonths.zeta);
    _pin(
      'five years or more',
      'p.4-62',
      2.00,
      LoadDuration.fiveYearsOrMore.zeta,
    );
  });

  test('the cracking moment is f_ctr I_g / y_t', () {
    // A 160 mm strip, 1 m wide: I_g = 1000 x 160^3 / 12, y_t = 80 mm.
    const ig = 1000 * 160 * 160 * 160 / 12;
    _pin(
      'f_ctr at f_cu 30 and f_y 400',
      'ECP Eq [4-71-b], p.4-62: 0.6 sqrt(f_cu), for f_y <= 500',
      3.2863353450309964,
      fctrNmm2(fcu: 30, fy: 400),
      tolerance: 1e-9,
    );
    _pin(
      'M_cr',
      'ECP Eq 4-71-a, p.4-62: f_ctr x I_g / y_t',
      14021697.47211856,
      mCrNmm(fcu: 30, fy: 400, igMm4: ig, ytMm: 80),
      tolerance: 1e-3,
    );
  });

  test('the cracked inertia is the transformed section, not a fraction of I_g', () {
    _pin(
      'I_cr for b 1000, d 140, A_s 1005 mm2, n 9.44',
      'transformed section: b x^2/2 = n A_s (d - x); the code prints no I_cr, '
          'so this is a section analysis and the test says so',
      115767055.18467867,
      crackedInertiaMm4(bMm: 1000, dMm: 140, asMm2: 1005, modularRatio: 9.44),
      tolerance: 1e-3,
    );
    // A section with no steel has no cracked inertia: the engine refuses with a
    // NaN rather than returning the whole section, which would read as uncracked.
    expect(
      crackedInertiaMm4(bMm: 1000, dMm: 140, asMm2: 0, modularRatio: 9.44).isNaN,
      isTrue,
    );
  });

  test('the effective inertia is Eq 4-70', () {
    // M_cr / M_a = 0.5, so the cube is 0.125: an eighth whole, seven eighths
    // cracked.
    _pin(
      'I_e at M_cr / M_a = 0.50',
      'ECP Eq 4-70, p.4-61',
      387500000.0,
      effectiveInertiaMm4(
        mCrNmmValue: 50,
        maNmm: 100,
        igMm4: 1e9,
        icrMm4: 3e8,
      ),
      tolerance: 1e-3,
    );
    // Below the cracking moment the section is whole: the ratio is capped at 1.
    _pin(
      'I_e under the cracking moment',
      'Eq 4-70: the bracket is capped at the whole section',
      1e9,
      effectiveInertiaMm4(
        mCrNmmValue: 50,
        maNmm: 20,
        igMm4: 1e9,
        icrMm4: 3e8,
      ),
    );
  });

  test('the continuous inertia is Eqs 4-72-a and 4-72-b', () {
    _pin(
      'continuous at both ends',
      'Eq 4-72-a: 0.70 mid + 0.15 (end1 + end2)',
      925000000.0,
      continuousInertiaMm4(midMm4: 1e9, end1Mm4: 8e8, end2Mm4: 7e8),
    );
    _pin(
      'continuous at one end',
      'Eq 4-72-b: 0.85 mid + 0.15 end1',
      970000000.0,
      continuousInertiaMm4(midMm4: 1e9, end1Mm4: 8e8),
    );
  });

  test('the elastic deflection is the analysis, and the code prints no factor', () {
    // 1 m strip of a 160 mm slab, 10 kN/m2, 5 m span, E = 4400 sqrt(30).
    const e = 24099.79253022731;
    const i = 341333333.3333333;
    _pin(
      'delta for a simply supported span, factor 5/384',
      'structural analysis, not a code value: 5/384 x w L^4 / (E I)',
      9.892972265322392,
      elasticDeflectionMm(
        wKnm2: 10,
        spanMm: 5000,
        eNmm2: e,
        inertiaMm4: i,
        factor: 5 / 384,
      ),
      tolerance: 1e-6,
    );
    // Doubling the inertia halves it: the relation the formula promises.
    _pin(
      'the same span at twice the inertia',
      '5/384 x w L^4 / (E x 2I)',
      9.892972265322392 / 2,
      elasticDeflectionMm(
        wKnm2: 10,
        spanMm: 5000,
        eNmm2: e,
        inertiaMm4: 2 * i,
        factor: 5 / 384,
      ),
      tolerance: 1e-6,
    );
    expect(
      elasticDeflectionMm(
        wKnm2: 10,
        spanMm: 5000,
        eNmm2: 0,
        inertiaMm4: i,
        factor: 5 / 384,
      ).isNaN,
      isTrue,
      reason: 'no modulus is not a deflection of zero',
    );
  });

  test('the limits are the page\'s divisors', () {
    _pin('total, Eq [4-74]', 'p.4-63', 250, kLimitTotal.divisor);
    _pin(
      'cantilever, Eq [4-75]',
      'p.4-63',
      450,
      kLimitCantilever.divisor,
    );
    _pin(
      'instantaneous, Eq [4-76]',
      'p.4-64',
      360,
      kLimitLiveInstant.divisor,
    );
    _pin(
      'the limit on a 6 m span at L/250',
      'Eq [4-74] on the span entered',
      24.0,
      kLimitTotal.of(6000),
    );
  });
}
