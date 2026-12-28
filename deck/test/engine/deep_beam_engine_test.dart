// The deep beam of 4-2-2-7-1, one clause item per test.
//
// Worked case: Q_u 600 kN, M_u 400 kN.m, b 300, d 1600, l_n 2000, f_cu 30,
// gamma_c 1.5, the ordinary q_cu 0.60 and the ordinary ceiling 1.60 N/mm2.
//   l_n/d = 2000/1600 = 1.25, and the simply supported limit is 1.25
//   delta_d  = 7/8 + 0.5/1.25 = 0.875 + 0.400          = 1.275      [4-56-ب]
//   delta_dc = 3.5 - 2.5 (400e6/(600e3*1600))
//            = 3.5 - 2.5*0.416667 = 3.5 - 1.041667     = 2.458      [4-56-ج]
//   q_u = Q_u/(b g) with g = min(d, l_n) = 1600
//       = 600000/(300*1600)                             = 1.250 N/mm2 [4-56-أ]
//   the ceiling = 1.60 * 1.275                          = 2.040
//   uncracked cap = 0.30 sqrt(30/1.5) = 0.30*4.472136   = 1.342      [4-56-د]
//   q_cu = 0.60 * 2.458 = 1.475, capped at 1.342        = 1.342
//   cracked cap = 0.23 sqrt(20) = 0.23*4.472136         = 1.029
//   q_cu(cracked) = min(1.342, 1.029)                   = 1.029
//   q_su = 1.250 - 1.0286                               = 0.2214     [4-56-هـ]
//   delta_h = (9-1.25)/10 = 0.775, delta_v = (1+1.25)/10 = 0.225  [4-56-ط/ي]
//   critical section: 0.15*2000 = 300 mm against d/2 = 800 mm  -> 300
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/deep_beam_engine.dart';
import 'package:astruct/engine/results/check.dart';

DeepBeamInput _input({
  double qu = 600000,
  double mu = 400e6,
  double b = 300,
  double d = 1600,
  double ln = 2000,
  double fcu = 30,
  double gammaC = 1.5,
  double qcuOrdinary = 0.60,
  double quMaxOrdinary = 1.60,
  double fy = 240,
  double gammaS = 1.15,
  double? vBar,
  int vLegs = 2,
  double? hBar,
  int hLegs = 2,
  bool continuous = false,
  double? a,
}) => DeepBeamInput(
  quN: qu,
  muNmm: mu,
  widthMm: b,
  effectiveDepthMm: d,
  clearSpanMm: ln,
  fcuNPerMm2: fcu,
  gammaC: gammaC,
  qcuOrdinaryNPerMm2: qcuOrdinary,
  quMaxOrdinaryNPerMm2: quMaxOrdinary,
  fyNPerMm2: fy,
  gammaS: gammaS,
  verticalBarDiameterMm: vBar,
  verticalLegs: vLegs,
  horizontalBarDiameterMm: hBar,
  horizontalLegs: hLegs,
  continuous: continuous,
  pointLoadDistanceMm: a,
);

/// The row that says which grade the minimum ratio was taken for.
Check _gradeRow(DeepBeamDesign r) => r.checks.firstWhere(
  (c) => c.nameKey == 'The grade the minimum web steel is taken for',
);

void main() {
  group('whether it is deep, 4-2-2-7-1-أ', () {
    test('l/d exactly at 1.25 is deep', () {
      expect(designDeepBeam(_input()).isDeep, isTrue);
    });

    test('l/d over 1.25 is not deep, and the row says not applicable', () {
      final r = designDeepBeam(_input(ln: 2400)); // l/d = 1.5
      expect(r.isDeep, isFalse);
      expect(r.checks.first.verdict.name, 'notApplicable');
    });

    test('a continuous beam is deep up to 2.5', () {
      final r = designDeepBeam(_input(ln: 2400, continuous: true));
      expect(r.isDeep, isTrue);
      expect(designDeepBeam(_input(ln: 2400)).isDeep, isFalse);
    });
  });

  group('delta_d, Eq [4-56-ب]', () {
    test('7/8 + 0.5/(l_n/d) at 1.25', () {
      expect(deepBeamDeltaD(1.25), closeTo(1.275, 1e-12));
    });

    test('at l/d 2 it is 1.125, and it falls as the beam gets shallower', () {
      expect(deepBeamDeltaD(2.0), closeTo(1.125, 1e-12));
      expect(deepBeamDeltaD(2.0), lessThan(deepBeamDeltaD(1.25)));
    });
  });

  group('delta_dc, Eq [4-56-ج], and its band', () {
    test('the worked value is 2.458', () {
      expect(
        deepBeamDeltaDc(muNmm: 400e6, quN: 600000, dMm: 1600),
        closeTo(2.4583, 1e-4),
      );
    });

    test('a small moment takes it to the ceiling of 2.5, not above', () {
      expect(
        deepBeamDeltaDc(muNmm: 0, quN: 600000, dMm: 1600),
        2.5,
      );
    });

    test('a large moment takes it to the floor of 1, not below', () {
      // M/(Q d) = 0.8 gives 3.5 - 2 = 1.5; 1.6 gives 3.5 - 4 = -0.5 -> 1
      expect(
        deepBeamDeltaDc(muNmm: 600000 * 1600 * 1.6, quN: 600000, dMm: 1600),
        1.0,
      );
      expect(
        deepBeamDeltaDc(muNmm: 600000 * 1600 * 0.8, quN: 600000, dMm: 1600),
        closeTo(1.5, 1e-9),
      );
    });
  });

  group('q_u and the raised ceiling', () {
    test('q_u = Q_u/(b g) with g the smaller of d and l_n', () {
      final r = designDeepBeam(_input());
      expect(r.quNPerMm2, closeTo(1.250, 1e-9));
    });

    test('a short span makes g the span, not the depth', () {
      final r = designDeepBeam(_input(ln: 1000, d: 1600));
      // g = 1000, so q_u = 600000/(300*1000)
      expect(r.quNPerMm2, closeTo(2.0, 1e-9));
    });

    test('the ceiling is Eq (4-27) times delta_d', () {
      final r = designDeepBeam(_input());
      expect(r.checks[1].limit, closeTo(1.60 * 1.275, 1e-9));
    });
  });

  group('the concrete capacity, Eq [4-56-د]', () {
    test('it is capped at 0.30 sqrt(f_cu/gamma_c)', () {
      final r = designDeepBeam(_input());
      expect(r.qcuCappedNPerMm2, closeTo(0.30 * 4.472136, 1e-6));
    });

    test('under the cap it is Eq (4-29) times delta_dc', () {
      // a small ordinary capacity never reaches the cap
      final r = designDeepBeam(_input(qcuOrdinary: 0.20));
      expect(r.qcuCappedNPerMm2, closeTo(0.20 * 2.4583, 1e-4));
    });
  });

  group('the shear the steel carries, Eq [4-56-هـ]', () {
    test('the worked value is 0.221', () {
      final r = designDeepBeam(_input());
      expect(r.qsuNPerMm2, closeTo(0.2214, 1e-4));
    });

    test('exactly at the cracked cap the steel carries nothing', () {
      // q_u set so that q_u - 0.23 sqrt(f_cu/gamma_c) is zero
      final cracked = 0.23 * 4.472136;
      final r = designDeepBeam(_input(qu: cracked * 300 * 1600));
      // The tolerance lives here, in the test, not in the engine: the engine
      // reports whatever the subtraction gives.
      expect(r.qsuNPerMm2, closeTo(0, 1e-6));
      expect(r.pass, isTrue);
    });

    test('above it, the steel carries the excess', () {
      final cracked = 0.23 * 4.472136;
      final r = designDeepBeam(_input(qu: (cracked + 0.1) * 300 * 1600));
      expect(r.qsuNPerMm2, closeTo(0.1, 1e-6));
    });
  });

  group('the split between the two directions', () {
    test('delta_h and delta_v at l/d 1.25', () {
      expect(deepBeamDeltaH(1.25), closeTo(0.775, 1e-12));
      expect(deepBeamDeltaV(1.25), closeTo(0.225, 1e-12));
    });

    test('and they always add to one', () {
      for (final r in [1.0, 1.25, 1.5, 2.0, 2.5]) {
        expect(deepBeamDeltaH(r) + deepBeamDeltaV(r), closeTo(1.0, 1e-12));
      }
    });
  });

  group('the critical section, 4-2-2-7-1-ب', () {
    test('a uniform load gives 0.15 l_n when that is under d/2', () {
      expect(designDeepBeam(_input()).criticalSectionMm, closeTo(300, 1e-9));
    });

    test('a concentrated load gives 0.50 a', () {
      final r = designDeepBeam(_input(a: 500));
      expect(r.criticalSectionMm, closeTo(250, 1e-9));
    });

    test('neither passes d/2', () {
      // 0.15 * 6000 = 900 > d/2 = 800
      final r = designDeepBeam(_input(ln: 6000));
      expect(r.criticalSectionMm, closeTo(800, 1e-9));
    });

    test('the case where 0.15 l_n and d/2 are equal', () {
      // 0.15 l_n = d/2 when l_n = (10/3) d; with d 1500 that is l_n 5000
      final r = designDeepBeam(_input(d: 1500, ln: 5000));
      expect(r.criticalSectionMm, closeTo(750, 1e-9));
    });
  });

  group('the hand-worked beam', () {
    // One beam, every number worked by hand from the paper, so the suite checks
    // the arithmetic and not only its own consistency.
    //
    //   b = 300 mm, d = 1550 mm, l_n = 1800 mm, Q_u = 900 kN, M_u = 180 kN m
    //   f_cu = 30 N/mm2, gamma_c = 1.5, q_cu(ordinary) = 0.75 N/mm2
    //
    //   l_n/d        = 1800/1550                              = 1.16129
    //   deep?        = 1.16129 <= 1.25 (simply supported)     = yes
    //   critical     = 0.15 x 1800 = 270 mm, d/2 = 775 mm     = 270 mm
    //   g            = min(d, l_n) = min(1550, 1800)          = 1550 mm
    //   q_u          = 900000/(300 x 1550)                    = 1.93548 N/mm2
    //   delta_d      = 0.875 + 0.5/1.16129                    = 1.30556
    //   delta_dc     = 3.5 - 2.5 x (180e6/(900e3 x 1550))
    //                = 3.5 - 2.5 x 0.129032 = 3.5 - 0.322581 = 3.17742
    //                held to 1 < delta_dc <= 2.5              = 2.5
    //   sqrt(30/1.5) = sqrt(20)                               = 4.472136
    //   uncracked cap= 0.30 x 4.472136                        = 1.341641
    //   q_cu         = 0.75 x 2.5 = 1.875, capped at 1.341641 = 1.341641
    //   cracked cap  = 0.23 x 4.472136                        = 1.028591
    //   q_cu(cracked)= min(1.341641, 1.028591)                = 1.028591
    //   q_su         = 1.93548 - 1.028591                     = 0.906893 N/mm2
    //   delta_h      = (9 - 1.16129)/10                       = 0.783871
    //   delta_v      = (1 + 1.16129)/10                       = 0.216129
    test('the paper arithmetic, substitution by substitution', () {
      final r = designDeepBeam(_input(
        qu: 900e3,
        mu: 180e6,
        b: 300,
        d: 1550,
        ln: 1800,
        fcu: 30,
        qcuOrdinary: 0.75,
      ));
      expect(r.isDeep, isTrue);
      expect(r.criticalSectionMm, closeTo(270.0, 1e-9));
      expect(r.quNPerMm2, closeTo(1.935484, 1e-6));
      expect(r.deltaD, closeTo(1.305556, 1e-6));
      expect(r.deltaDc, closeTo(2.5, 1e-9));
      expect(r.qcuCappedNPerMm2, closeTo(1.341641, 1e-6));
      expect(r.qsuNPerMm2, closeTo(0.906893, 1e-6));
      expect(r.deltaH, closeTo(0.783871, 1e-6));
      expect(r.deltaV, closeTo(0.216129, 1e-6));
    });
  });

  // 4-2-2-7-1-ك, ص.4-42: the minimum web steel and the 200 mm spacing.
  //
  // The clause names a grade rather than a threshold - 0.0030 for the mild
  // grade (B240), 0.0025 for the high-strength family (B350DWR) - and the two
  // numbers are the grade list of ص.2-15, not a line the clause prints.
  group('the minimum web steel, 4-2-2-7-1-ك', () {
    test('the required steel falls when f_y crosses 240 to 350', () {
      // Worked case: q_su 0.2214, delta_v 0.225, b 300. The ratio governs in
      // both grades, so A_v/s_v is 0.0030 x 300 = 0.900 at 240 and
      // 0.0025 x 300 = 0.750 at 350, and the horizontal direction the same.
      final mild = designDeepBeam(_input(fy: 240));
      final high = designDeepBeam(_input(fy: 350));

      expect(mild.minRatio, 0.0030);
      expect(high.minRatio, 0.0025);
      expect(mild.avPerSmm2PerMm, closeTo(0.900, 1e-12));
      expect(high.avPerSmm2PerMm, closeTo(0.750, 1e-12));
      expect(mild.ahPerSmm2PerMm, closeTo(0.900, 1e-12));
      expect(high.ahPerSmm2PerMm, closeTo(0.750, 1e-12));
      // The direction of the change is the point: the higher grade needs less.
      expect(high.avPerSmm2PerMm, lessThan(mild.avPerSmm2PerMm));
      expect(mild.vertical.shearGoverns, isFalse);
      expect(high.vertical.shearGoverns, isFalse);
    });

    test('a spacing the steel would allow past 200 is written as 200, and the '
        'row says the ceiling set it', () {
      // 2 x 16 mm = 402.1 mm2 a set against 0.900 mm2/mm gives 446.8 mm.
      final r = designDeepBeam(_input(fy: 240, vBar: 16, hBar: 16));
      expect(r.vertical.spacingFromSteelMm!, closeTo(446.8, 0.2));
      expect(r.vertical.spacingMm, 200);
      expect(r.vertical.governor, DeepBeamSpacingGovernor.maxSpacing);
      expect(r.horizontal.spacingMm, 200);
      expect(r.horizontal.governor, DeepBeamSpacingGovernor.maxSpacing);
      final sRow = r.checks.firstWhere(
        (c) => c.nameKey == 'Vertical web bar spacing s_v',
      );
      expect(sRow.value, 200);
      expect(sRow.limit, 200);
      expect(sRow.verdict, CheckVerdict.pass);
      expect(sRow.noteEn, contains('ceiling of 4-2-2-7-1-ك governs'));
    });

    test('under the ceiling the steel governs, and the spacing is written '
        'down to the step below it', () {
      // q_u = 5.0 N/mm2 (Q_u 2.4e6 over b g = 300 x 1600) -> q_su 3.9714;
      // A_v/s_v = 3.9714 x 0.225 x 300 x 1.15/240 = 1.2845 mm2/mm, which is
      // the shear and not the ratio. 2 x 10 mm = 157.08 mm2 a set gives
      // 122.3 mm, written as 100 mm and not 125.
      final r = designDeepBeam(_input(qu: 5.0 * 300 * 1600, vBar: 10, hBar: 10));
      expect(r.avPerSmm2PerMm, closeTo(1.2845, 1e-3));
      expect(r.vertical.shearGoverns, isTrue);
      expect(r.vertical.spacingFromSteelMm!, closeTo(122.3, 0.2));
      expect(r.vertical.spacingMm, 100);
      expect(r.vertical.governor, DeepBeamSpacingGovernor.steel);
      // Never above what the steel allows, whichever number set it.
      expect(r.vertical.spacingMm!, lessThanOrEqualTo(200));
      expect(r.vertical.spacingMm!, lessThanOrEqualTo(122.3));
      expect(r.horizontal.spacingMm!, lessThanOrEqualTo(200));
    });

    test('the 200 mm ceiling holds each direction on its own', () {
      // The clause caps s_v and s_h separately, so the two rows must bind
      // separately: 2 x 10 mm at 157.08 mm2 a set gives 174.5 mm in the
      // vertical, which the steel sets; 2 x 16 mm at 402.12 gives 446.8 mm in
      // the horizontal, which the ceiling cuts to 200.
      final r = designDeepBeam(_input(fy: 240, vBar: 10, hBar: 16));
      expect(r.vertical.governor, DeepBeamSpacingGovernor.steel);
      expect(r.vertical.spacingMm, 150);
      expect(r.horizontal.governor, DeepBeamSpacingGovernor.maxSpacing);
      expect(r.horizontal.spacingMm, 200);

      final vRow = r.checks.firstWhere(
        (c) => c.nameKey == 'Vertical web bar spacing s_v',
      );
      final hRow = r.checks.firstWhere(
        (c) => c.nameKey == 'Horizontal web bar spacing s_h',
      );
      expect(vRow.limit, 200);
      expect(hRow.limit, 200);
      expect(vRow.value, lessThanOrEqualTo(200));
      expect(hRow.value, lessThanOrEqualTo(200));
      expect(hRow.verdict, CheckVerdict.pass);
    });

    test('the row says the ratio is on A/(b s) and not on A/(b d)', () {
      final r = designDeepBeam(_input(fy: 240));
      final vRow = r.checks.firstWhere(
        (c) => c.nameKey == 'Vertical web steel A_v/s_v',
      );
      final hRow = r.checks.firstWhere(
        (c) => c.nameKey == 'Horizontal web steel A_h/s_h',
      );
      expect(vRow.noteEn, contains('A_v/(b s_v)'));
      expect(hRow.noteEn, contains('A_h/(b s_h)'));
      expect(vRow.noteEn, contains('is the ratio and not A/(b d)'));
    });

    test('f_y between the two grades is a REVIEW with its reason written, not '
        'a silent pick', () {
      final r = designDeepBeam(_input(fy: 280));
      final row = _gradeRow(r);
      expect(row.verdict, CheckVerdict.review);
      expect(r.grade, isNull);
      // The conservative reading is taken and said out loud: the mild ratio.
      expect(r.minRatio, 0.0030);
      expect(r.avPerSmm2PerMm, closeTo(0.900, 1e-12));
      expect(row.noteEn, contains('between 240'));
      expect(row.noteEn, contains('REVIEW'));
    });

    test('each grade says which one it is and why', () {
      final mild = _gradeRow(designDeepBeam(_input(fy: 240)));
      expect(mild.verdict, CheckVerdict.pass);
      expect(mild.valueText, 'mild');
      expect(mild.noteEn, contains('B240'));

      final high = _gradeRow(designDeepBeam(_input(fy: 350)));
      expect(high.verdict, CheckVerdict.pass);
      expect(high.valueText, 'high strength');
      expect(high.noteEn, contains('B350DWR'));
    });

    test('q_su is what sizes the steel, not only what is printed', () {
      // Two designs, the same section and grade, a different q_su. If q_su did
      // not reach the steel the two would give the same number.
      final one = designDeepBeam(_input(qu: 5.0 * 300 * 1600, vBar: 10));
      final two = designDeepBeam(_input(qu: 6.0 * 300 * 1600, vBar: 10));
      expect(two.avPerSmm2PerMm, greaterThan(one.avPerSmm2PerMm));
      // And the hand-worked value: (6.0 - 1.0285913) x 0.225 x 300 x 1.15/240
      // = 1.6079 mm2/mm
      expect(two.avPerSmm2PerMm, closeTo(1.6079, 1e-3));
      // The split is the clause's: the two shares add to the whole.
      final v = two.vertical.requiredPerMm;
      final h = two.horizontal.requiredPerMm;
      expect(h / v, closeTo(two.deltaH / two.deltaV, 1e-9));
    });

    test('with no bar stated the required steel stands and no spacing is '
        'claimed', () {
      final r = designDeepBeam(_input(fy: 240));
      expect(r.avPerSmm2PerMm, closeTo(0.900, 1e-12));
      expect(r.vertical.spacingMm, isNull);
      expect(r.vertical.governor, isNull);
      final row = r.checks.firstWhere(
        (c) => c.nameKey == 'Vertical web bar spacing s_v',
      );
      expect(row.verdict, CheckVerdict.notComputed);
      expect(row.hasFillIn, isTrue);
      expect(row.value, isNull);
    });

    test('a spacing under 50 mm is a REVIEW, not a number nobody can place', () {
      // q_u = 9.0 N/mm2 -> q_su 7.9714 -> A_v/s_v 2.578 mm2/mm; 2 x 6 mm =
      // 56.55 mm2 a set gives 21.9 mm, which is inside the 200 mm ceiling and
      // still cannot be placed. The number is written and the row says so.
      final r = designDeepBeam(_input(qu: 9.0 * 300 * 1600, vBar: 6, hBar: 6));
      expect(r.vertical.spacingMm!, lessThan(50));
      final row = r.checks.firstWhere(
        (c) => c.nameKey == 'Vertical web bar spacing s_v',
      );
      expect(row.verdict, CheckVerdict.review);
    });
  });
}
