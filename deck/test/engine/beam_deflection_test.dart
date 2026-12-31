// One beam span, against hand arithmetic.
//
// The worked case: b 300, h 700, d 650, span 6000, A_s 1500, A_s' 500, f_cu 30,
// f_y 420, E_c 25000, n 10, dead 15 kN/m, live 10 kN/m, half the live sustained,
// zeta 2.00 and 1.00, 5/384. Every number below was worked out from the
// equations by hand:
//   I_g = 300 * 700^3 / 12 = 8.575e9 mm4
//   f_ctr = 0.6 sqrt(30) = 3.286335, M_cr = 3.286335 * 8.575e9 / 350 = 80.5152 kN.m
//   I_cr: b x^2/2 = n A_s (d - x) gives x = 209.8076 and I_cr = 3.830097e9 mm4
//   M_D = 15 * 6^2/8 = 67.5 kN.m, M_D+L = 25 * 6^2/8 = 112.5 kN.m
//   I_e,D = I_g (uncracked), I_e,D+L = 5.569514e9 mm4
//   delta_D = 1.180758 mm, delta_D+L = 3.029887 mm, delta_L = 1.849129 mm
//   mu' = 500/(300*650) = 0.0025641, alpha1 = 1.7727273, alpha2 = 0.8863636
//   delta_incr = (1.180758 + 0.924565)(alpha1 - alpha2) + (1.849129 - 0.924565)
//              = 2.790646 mm
import 'package:astruct/engine/design/beam/section_properties.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_deflection.dart';

BeamDeflectionInputs _inputs({
  double? igMm4,
  double? ytMm,
  double spanMm = 6000,
  double wDead = 15,
  double wLive = 10,
}) => BeamDeflectionInputs(
  widthMm: 300,
  depthMm: 700,
  effectiveDepthMm: 650,
  spanMm: spanMm,
  asMm2: 1500,
  asDashMm2: 500,
  fcu: 30,
  fy: 420,
  eNmm2: 25000,
  modularRatio: 10,
  wDeadKnm: wDead,
  wLiveKnm: wLive,
  sustainedLiveFraction: 0.5,
  tensionFace: TensionFace.bottom,
  zeta1: 2.0,
  zeta2: 1.0,
  // cl. 4-3-1-2's limb, answered the way the reference building answers it:
  // the adjoining elements are affected, so the part after the finishes is held
  // to L/480 (Eq 4-78).
  adjoiningAffected: true,
  supportFactor: 5 / 384,
  igMm4: igMm4,
  ytMm: ytMm,
);

void main() {
  group('the section, Eq 4-71 and the cracked analysis', () {
    test('I_g and y_t default to the rectangle, and say so', () {
      final r = beamDeflection(_inputs());
      expect(r.igMm4, closeTo(8575000000.0, 1.0));
      expect(r.ytMm, closeTo(350, 1e-9));
    });

    test('the cracking moment is f_ctr I_g / y_t', () {
      final r = beamDeflection(_inputs());
      expect(r.mCrKNm, closeTo(80.5152, 1e-4));
    });

    test('the cracked inertia comes from the transformed section', () {
      final r = beamDeflection(_inputs());
      expect(r.icrMm4, closeTo(3830097114.673, 1.0));
    });

    test('a flanged section passes its own I_g and y_t', () {
      final rectangle = beamDeflection(_inputs());
      final flanged = beamDeflection(
        _inputs(igMm4: 1.52e10, ytMm: 466),
      );
      // a bigger I_g lifts M_cr and stiffens the section: both deflections fall
      expect(flanged.mCrKNm, greaterThan(rectangle.mCrKNm));
      expect(flanged.deltaDeadLiveMm, lessThan(rectangle.deltaDeadLiveMm));
    });
  });

  group('the service moments and the effective inertia', () {
    test('M = w L^2 / 8 for the two load cases', () {
      final r = beamDeflection(_inputs());
      expect(r.maDeadKNm, closeTo(67.5, 1e-9));
      expect(r.maDeadLiveKNm, closeTo(112.5, 1e-9));
    });

    test('under dead alone the section is whole, so I_e is I_g', () {
      final r = beamDeflection(_inputs());
      expect(r.ieDeadMm4, closeTo(r.igMm4, 1.0));
    });

    test('under dead plus live it has cracked', () {
      final r = beamDeflection(_inputs());
      expect(r.ieDeadLiveMm4, closeTo(5569513861.444, 1.0));
      expect(r.ieDeadLiveMm4, lessThan(r.igMm4));
      expect(r.ieDeadLiveMm4, greaterThan(r.icrMm4));
    });
  });

  group('the deflections', () {
    test('dead, dead plus live, and the live part by Eq 4-77', () {
      final r = beamDeflection(_inputs());
      expect(r.deltaDeadMm, closeTo(1.180758, 1e-5));
      expect(r.deltaDeadLiveMm, closeTo(3.029887, 1e-5));
      expect(r.deltaLiveMm, closeTo(1.849129, 1e-5));
      expect(r.deltaLiveSustainedMm, closeTo(0.924565, 1e-5));
    });

    test('the creep factors of Eq 4-73 at the two times', () {
      final r = beamDeflection(_inputs());
      expect(r.alpha1, closeTo(1.77272727, 1e-7));
      expect(r.alpha2, closeTo(0.88636364, 1e-7));
    });

    test('the part added after the finishes, Eq 4-80', () {
      final r = beamDeflection(_inputs());
      expect(r.deltaIncrementalMm, closeTo(2.790646, 1e-5));
    });

    test('both limits pass on this span', () {
      final r = beamDeflection(_inputs());
      expect(r.totalCheck.allowedMm, closeTo(24.0, 1e-9));
      expect(r.incrementalCheck!.allowedMm, closeTo(6000 / 480, 1e-6));
      expect(r.totalCheck.ok, isTrue);
      expect(r.incrementalCheck!.ok, isTrue);
      expect(r.passes, isTrue);
    });

    test('a longer span with the same section fails the total limit', () {
      final r = beamDeflection(_inputs(spanMm: 12000));
      expect(r.totalCheck.ok, isFalse);
      expect(r.passes, isFalse);
    });
  });

  group('what the input must not leave out', () {
    test('the sustained share is an argument, not the live share of the design load', () {
      final half = beamDeflection(_inputs());
      final none = BeamDeflectionInputs(
        widthMm: 300,
        depthMm: 700,
        effectiveDepthMm: 650,
        spanMm: 6000,
        asMm2: 1500,
        asDashMm2: 500,
        fcu: 30,
        fy: 420,
        eNmm2: 25000,
        modularRatio: 10,
        wDeadKnm: 15,
        wLiveKnm: 10,
        sustainedLiveFraction: 0,
        zeta1: 2.0,
        zeta2: 1.0,
        supportFactor: 5 / 384,
        tensionFace: TensionFace.bottom,
      );
      final r = beamDeflection(none);
      expect(r.deltaLiveSustainedMm, 0);
      // Eq 4-80 multiplies the sustained part by (alpha1 - alpha2), which here is
      // 0.886, and adds the part that arrives later at 1.0. So moving live load
      // out of "sustained" and into "arrives later" raises the incremental
      // deflection: 2.8957 with nothing sustained against 2.7906 with half of it.
      expect(r.deltaIncrementalMm, greaterThan(half.deltaIncrementalMm));
      expect(r.deltaIncrementalMm, closeTo(2.895710, 1e-5));
    });
  });
}
