// The beam's two charts against arithmetic done by hand.
//
// `beam_interaction.dart` had no test on `deck-main` at `30c6355`. It draws the
// flexure and shear charts a screen shows, and the file's own header states the
// property that makes it worth testing: the engine sizes steel from a moment and
// the chart reads the moment back from the steel, so the two have to agree. A
// curve that agrees with itself proves nothing; these numbers come from the
// equations the file cites, computed outside the engine.
//
//   section 250 wide x 500 deep, d = 440 mm, f_cu 30, f_y 400, flange = web.
//   f_cd = 0.67 x 30 / 1.5   = 13.4 N/mm2      Eq [4-1], p.4-4 (cl. 4-2-1-2-أ)
//   f_yd = 400 / 1.15        = 347.826087      Eq [3-15-b], p.3-5 (cl. 3-2-1-2)
//   A_s  = 1000 mm2  ->  x = A_s f_yd / (f_cd b) = 103.828683 mm
//   M_u = f_cd b x (d - x/2) = 134.986316 kN.m
//   A_s at x = d (the section full) = 4237.75 mm2
//   M at x = d = f_cd b d (d/2) = 324.28 kN.m
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/beam_interaction.dart';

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

BeamFlexureCurve _flexure({double asMin = 200}) => BeamFlexureCurve(
  widthMm: 250,
  depthMm: 440,
  grossDepthMm: 500,
  fcu: 30,
  fy: 400,
  asMinMm2: asMin,
  flangeWidthMm: 250,
);

void main() {
  test('the two design stresses are the code\'s, not the engine\'s', () {
    final c = _flexure();
    _pin(
      'f_cd',
      'ECP Eq [4-1], p.4-4 (cl. 4-2-1-2-أ): 0.67 f_cu / 1.5',
      13.4,
      c.fcd,
    );
    _pin(
      'f_yd',
      'ECP Eq [3-15-b], p.3-5 (cl. 3-2-1-2): f_y / 1.15',
      347.82608695652175,
      c.fyd,
      tolerance: 1e-9,
    );
  });

  test('a section with 1000 mm2 carries what the block says it carries', () {
    final c = _flexure();
    _pin(
      'the neutral axis at A_s = 1000',
      'A_s f_yd = f_cd b x',
      103.82868267358857,
      c.neutralAxisMm(1000),
      tolerance: 1e-9,
    );
    _pin(
      'the moment at A_s = 1000',
      'M_u = f_cd b x (d - x/2), kN.m',
      134.9863160567672,
      c.momentKNm(1000),
      tolerance: 1e-9,
    );
    _pin(
      'the section full at x = d',
      'A_s = f_cd b d / f_yd',
      4237.75,
      c.fullSteelMm2,
      tolerance: 1e-9,
    );
    _pin(
      'the most this section can take',
      'x = d: M = f_cd b d (d/2)',
      324.28,
      c.maxMomentKNm,
      tolerance: 1e-9,
    );
  });

  test('the chart and the design are the same model, both ways', () {
    final c = _flexure();
    // The property the file's header states: steel in, moment out, moment in,
    // steel out, and the same number comes back.
    for (final as in [300.0, 1000.0, 2000.0, 4000.0]) {
      final m = c.momentKNm(as);
      expect(
        c.steelMm2(m),
        closeTo(as, 1e-6),
        reason:
            'steel $as -> moment $m -> steel ${c.steelMm2(m)}: the chart and '
            'the design are two readings of one section',
      );
    }
    // Past x = d the curve turns over: more steel adds nothing, which is the
    // ceiling the section has and not a bug in the chart.
    expect(
      c.momentKNm(c.fullSteelMm2 * 1.5),
      closeTo(c.maxMomentKNm, 1e-9),
      reason: 'steel past the full section cannot buy more moment',
    );
  });

  test('the minimum steel is drawn as a floor, and it is the beam engine\'s', () {
    final c = _flexure(asMin: 300);
    // Not a fraction of the 1000 mm2 moment: x moves with the steel, so the
    // moment is not linear in it. At A_s = 300: x = 31.148605 mm, and
    // M = 13.4 x 250 x 31.148605 x (440 - 15.574302) / 1e6.
    _pin(
      'the moment at the minimum steel',
      'the same M_u relation at A_s,min = 300: x = 31.148605 mm',
      44.287898879891664,
      c.momentAtMinSteelKNm,
      tolerance: 1e-9,
    );
    expect(c.steelInRange(299), isFalse, reason: 'under the floor');
    expect(c.steelInRange(300), isTrue);
    expect(
      c.steelInRange(c.fullSteelMm2 + 1),
      isFalse,
      reason: 'past the section\'s own ceiling',
    );
  });

  test('the steel percentage is on the gross section, not on a guessed cover', () {
    final c = _flexure();
    _pin(
      'A_s / (b x h) at 1000 mm2',
      '1000 / (250 x 500) x 100: the overall depth, not d + 60',
      0.8,
      c.steelPct(1000),
      tolerance: 1e-12,
    );
  });

  test('the shear capacity is the concrete plus the stirrups', () {
    final s = BeamShearCurve(
      widthMm: 250,
      depthMm: 440,
      fcu: 30,
      qcuMPa: 0.7155417527999333,
      qUmaxMPa: 3.1304951684997055,
      fys: 240,
      stirrupLegs: 2,
      stirrupBarMm: 8,
    );
    // Concrete: q_cu b d / 1000.
    _pin(
      'the concrete alone',
      'q_cu b d / 1000 with q_cu = 0.16 sqrt(f_cu/1.5) = 0.715542 N/mm2',
      0.7155417527999333 * 250 * 440 / 1000,
      s.concreteKN,
      tolerance: 1e-9,
    );
    // One stirrup set: A_sv = 2 x pi x 8^2/4 = 100.5309649 mm2.
    _pin(
      'the stirrup area, two legs of 8 mm',
      'A_sv = 2 x pi x 8^2 / 4',
      100.53096491487338,
      s.asvMm2,
      tolerance: 1e-9,
    );
    // At 200 mm: A_sv f_yds d / s / 1000.
    _pin(
      'the steel at 200 mm spacing',
      'A_sv (f_ys/1.15) d / s / 1000',
      100.53096491487338 * (240 / 1.15) * 440 / 200 / 1000,
      s.capacityKN(200) - s.concreteKN,
      tolerance: 1e-9,
    );
    // The ceiling is Eq [4-27] p.4-18 with its 4.4 N/mm2 cap: q_umax b d.
    _pin(
      'the section\'s shear ceiling',
      'Eq [4-27], p.4-18: q_umax b d / 1000',
      3.1304951684997055 * 250 * 440 / 1000,
      s.ceilingKN,
      tolerance: 1e-9,
    );
    // Closing the spacing raises the capacity until the ceiling stops it.
    expect(
      s.capacityKN(50),
      greaterThan(s.capacityKN(200)),
      reason: 'closer stirrups carry more, up to the ceiling',
    );
  });
}
