// The moment-curvature curve, against closed forms: the ultimate moment of an
// under-reinforced rectangle, of a doubly reinforced one, and - with the
// triangular concrete law - the cracked elastic section the RC file already
// solves by algebra.
//
// Section used unless a test says otherwise: 300 x 600, As = 1500 mm2 at
// d = 550, fcu = 30, fy = 400.
//
//   fcd = 0.67 * 30 / 1.5        = 13.4 MPa      (Eq [4-1], p.4-4)
//   fyd = 400 / 1.15             = 347.826 MPa   (Eq [3-15-b], p.3-5)
//   a   = As fyd / (fcd b)       = 1500*347.826 / (13.4*300) = 129.78585 mm
//   x_u = a / 0.8                = 162.23232 mm
//   Mu  = As fyd (d - a/2)       = 521 739.1 * 485.1071 = 253.0993 kN m
//   phi_u = 0.003 / x_u          = 1.8492e-5 1/mm
//   eps_s at ultimate = 0.003 (550 - 162.23) / 162.23 = 0.0071706 > eps_yd,
//   so the steel has yielded: an under-reinforced section.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/section/moment_curvature.dart';
import 'package:astruct/engine/section/rc_section.dart';

const double _fcu = 30;
const double _fy = 400;
const double _es = 200000;

double get _ec => 4400 * math.sqrt(_fcu);

ReinforcedSection _section({double asMm2 = 1500, double asDashMm2 = 0}) =>
    rectangularReinforced(
      widthMm: 300,
      overallDepthMm: 600,
      asMm2: asMm2,
      effectiveDepthMm: 550,
      asDashMm2: asDashMm2,
      asDashDepthMm: 50,
      esMpa: _es,
      ecMpa: _ec,
    );

void main() {
  final block = ConcreteLaw.block(
    // The code layer's numbers, passed in here as the test's own call:
    // fcd = 0.67 fcu / 1.5, block depth 0.8 x, crushing strain 0.003.
    fcdMpa: 0.67 * _fcu / 1.5,
    blockDepthRatio: 0.8,
    ultimateStrain: 0.003,
  );
  final steel = SteelLaw(fydMpa: _fy / 1.15, esMpa: _es);

  group('the ultimate point of an under-reinforced rectangle', () {
    final curve = MomentCurvature.solve(
      section: _section(),
      concrete: block,
      steel: steel,
      steps: 40,
    );

    test('the ultimate moment is As fyd (d - a/2)', () {
      expect(curve.ultimateMomentKnm, closeTo(253.0993426064385, 0.02));
    });

    test('the neutral axis and the curvature at ultimate', () {
      expect(curve.ultimate.naDepthMm, closeTo(162.23231667748215, 0.02));
      expect(curve.ultimateCurvaturePerMm, closeTo(1.8492e-5, 1e-9));
      expect(curve.ultimate.topFibreStrain, closeTo(0.003, 1e-9));
    });

    test('the steel has yielded before the concrete crushed', () {
      expect(curve.steelYieldsBeforeUltimate, isTrue);
      expect(curve.ultimate.maxSteelStrain, closeTo(0.0071706, 1e-5));
      final yieldPoint = curve.firstYield!;
      expect(yieldPoint.maxSteelStrain, closeTo(steel.yieldStrain, 1e-6));
      expect(yieldPoint.curvaturePerMm, lessThan(curve.ultimateCurvaturePerMm));
      // The plateau, and it is not a bug: with a perfectly plastic steel and a
      // rectangular block, the compression resultant is fixed at As fyd from
      // the moment the steel yields, so the block depth a and the lever arm
      // d - a/2 are fixed with it. The moment cannot rise again before the
      // concrete crushes, and a model in which it did would be adding a
      // stiffness the laws do not have.
      expect(yieldPoint.momentKnm, closeTo(curve.ultimateMomentKnm, 1e-6));
      expect(curve.curvatureDuctility!, greaterThan(1));
    });

    test('equilibrium holds at every point on the curve', () {
      for (final p in curve.points) {
        expect(
          p.concreteForceKn + p.steelForceKn,
          closeTo(0, 1e-6),
          reason:
              'the two resultants have to cancel at phi ${p.curvaturePerMm}',
        );
      }
    });

    test('the moment rises to the steel yield and then holds', () {
      for (var i = 1; i < curve.points.length; i++) {
        expect(
          curve.points[i].momentKnm,
          greaterThanOrEqualTo(curve.points[i - 1].momentKnm - 1e-9),
        );
        expect(
          curve.points[i].curvaturePerMm,
          greaterThan(curve.points[i - 1].curvaturePerMm),
        );
      }
      // The first sample is well below yield and the last is the ultimate, so
      // the curve has a rising branch and then a flat one.
      expect(curve.points.first.momentKnm, lessThan(curve.ultimateMomentKnm));
      final yieldPhi = curve.firstYield!.curvaturePerMm;
      for (final p in curve.points) {
        if (p.curvaturePerMm >= yieldPhi) {
          expect(p.momentKnm, closeTo(curve.ultimateMomentKnm, 1e-6));
        }
      }
      expect(
        curve.points.last.momentKnm,
        closeTo(curve.ultimateMomentKnm, 1e-9),
      );
    });

    test('the neutral axis deepens with the curvature, then holds', () {
      // Under the block law the axis is not the elastic one. At a small
      // curvature the steel carries almost nothing, so the block that balances
      // it is shallow: x starts near 23 mm and deepens as the steel force
      // grows. It stops deepening at the yield depth, for the same reason the
      // moment stops: x = a / 0.8 with a fixed by the yielded steel.
      for (var i = 1; i < curve.points.length; i++) {
        expect(
          curve.points[i].naDepthMm,
          greaterThanOrEqualTo(curve.points[i - 1].naDepthMm - 1e-9),
        );
      }
      expect(
        curve.points.first.naDepthMm,
        lessThan(curve.points.last.naDepthMm),
      );
      expect(curve.ultimate.naDepthMm, closeTo(162.23231667748215, 0.02));
    });

    test('a point asked for directly is the same point', () {
      final p = curve.at(1e-5);
      expect(p.momentKnm, greaterThan(0));
      expect(p.curvaturePerMm, closeTo(1e-5, 1e-15));
    });
  });

  group('a doubly reinforced rectangle', () {
    // As = 2000 at d = 550, As' = 400 at d' = 50, both at fyd.
    //   (As - As') fyd = 1600 * 347.826 = 556 521.7 N = fcd b a
    //   a = 556 521.7 / 4020 = 138.43824 mm, x = a / 0.8 = 173.04780 mm
    //   eps' = 0.003 (173.048 - 50) / 173.048 = 0.0021332 > eps_yd = 0.0017391
    //   so the compression steel yields too, and
    //   Mu = Cc (d - a/2) + Cs (d - d')
    //      = 556 521.7 * 480.7809 + 139 130.4 * 500 = 337.1302 kN m
    final curve = MomentCurvature.solve(
      section: _section(asMm2: 2000, asDashMm2: 400),
      concrete: block,
      steel: steel,
      steps: 30,
    );

    test('the ultimate moment is the two-part closed form', () {
      expect(curve.ultimateMomentKnm, closeTo(337.1302278776251, 0.05));
    });

    test('and its neutral axis is the one the steel areas give', () {
      expect(curve.ultimate.naDepthMm, closeTo(173.04780445598098, 0.05));
    });
  });

  group('an over-reinforced rectangle', () {
    // As = 4000: the steel is still elastic when the concrete reaches 0.003,
    // so there is no yield point to report - and the section must not claim one.
    final curve = MomentCurvature.solve(
      section: _section(asMm2: 4000),
      concrete: block,
      steel: steel,
      steps: 20,
    );

    test('the steel does not yield, and the curve says so', () {
      expect(curve.steelYieldsBeforeUltimate, isFalse);
      expect(curve.firstYield, isNull);
      expect(curve.curvatureDuctility, isNull);
      expect(curve.ultimate.maxSteelStrain, lessThan(steel.yieldStrain));
    });

    test('equilibrium still holds, which is what makes it a solution', () {
      for (final p in curve.points) {
        expect(p.concreteForceKn + p.steelForceKn, closeTo(0, 1e-6));
      }
      expect(curve.ultimate.topFibreStrain, closeTo(0.003, 1e-9));
    });
  });

  group('the triangular law reproduces the cracked elastic section', () {
    // With the triangle instead of the block, the same solver has to land on the
    // algebra of rc_section.dart: the neutral axis is the root of
    // S_concrete(x) + n As (x - d) = 0 and the moment is Ec phi Icr.
    //
    //   n = Es / Ec = 200000 / 24099.7925 = 8.2988266
    //   nAs = 12 448.24
    //   x = (-nAs + sqrt(nAs^2 + 2*300*nAs*550)) / 300 = 176.14159 mm
    //   Icr = 300 x^3/3 + nAs (550 - x)^2 = 2.2863863e9 mm4
    //   at phi = 1e-6: M = Ec phi Icr = 55.1014 kN m
    final section = _section();
    final linear = ConcreteLaw.linear(ecMpa: _ec, ultimateStrain: 0.003);
    final curve = MomentCurvature.solve(
      section: section,
      concrete: linear,
      steel: steel,
      steps: 5,
    );

    test('the neutral axis is the cracked one', () {
      final p = curve.at(1e-6);
      expect(p.naDepthMm, closeTo(176.14159357387902, 1e-5));
      expect(
        p.naDepthMm,
        closeTo(
          crackedNeutralAxisRectangleMm(
            widthMm: 300,
            effectiveDepthMm: 550,
            asMm2: 1500,
            modularRatio: section.modularRatio,
          ),
          1e-5,
        ),
      );
    });

    test('the moment is Ec phi Icr, exactly', () {
      final icr = crackedInertiaRectangleMm4(
        widthMm: 300,
        effectiveDepthMm: 550,
        asMm2: 1500,
        modularRatio: section.modularRatio,
      );
      expect(icr, closeTo(2286386301.596159, 1e-2));
      for (final phi in <double>[1e-7, 1e-6, 4e-6]) {
        final p = curve.at(phi);
        expect(p.momentKnm, closeTo(_ec * phi * icr / 1e6, 1e-6));
      }
    });

    test('and the strains are the ones that curvature puts on that axis', () {
      // At phi = 1e-6 with x = 176.14159:
      //   compression face  eps_c = phi x       = 1.761416e-4
      //   steel             eps_s = phi (d - x) = 3.738584e-4
      //   concrete force    = Ec phi b x^2 / 2 = 112.157 kN
      //   steel force       = Es phi (d - x) As = 112.157 kN, the other way
      const phi = 1e-6;
      const x = 176.14159357387902;
      final p = curve.at(phi);
      expect(p.topFibreStrain, closeTo(phi * x, 1e-12));
      expect(p.maxSteelStrain, closeTo(phi * (550 - x), 1e-12));
      expect(p.concreteForceKn, closeTo(112.157, 0.01));
      expect(p.steelForceKn, closeTo(-112.157, 0.01));
    });
  });
}
