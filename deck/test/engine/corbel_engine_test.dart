// A corbel, against hand arithmetic from pp.4-33..4-35.
//
// Q_u 200 kN, N_u 50 kN, a 150, d 400, b 300, f_cu 30, f_y 420, gamma_s 1.15,
// mu_f 1.20 (cast in place), alpha_f 90 degrees. Equation, substitution,
// result - one line each:
//
//   f_yd = f_y/gamma_s = 420/1.15                     = 365.2174 N/mm2
//   the N_u floor is 0.20 Q_u = 0.20 * 200 kN         = 40 kN, and 50 > 40
//   A_n  = N_u/f_yd = 50000/365.2174                  = 136.904 mm2   [4-52]
//   A_f  = Q_u/[f_yd (mu_f sin a_f + cos a_f)]
//        = 200000/[365.2174 (1.20*1 + 0)]
//        = 200000/438.2609                             = 456.351 mm2   [4-49]
//   A_sf = A_f + N_u/(f_yd sin a_f)
//        = 456.351 + 50000/365.2174
//        = 456.351 + 136.904                          = 593.255 mm2   [4-48-b]
//   A_s  = max(A_n + A_f, A_n + (2/3) A_sf)
//        = max(136.904 + 456.351, 136.904 + 395.503)
//        = max(593.255, 532.407)                      = 593.255 mm2   [4-49],[4-50]
//   A_h  = 0.50 (A_s - A_n) = 0.50 (593.255 - 136.904) = 228.176 mm2   [4-53]
//   mu   = A_s/(b d) = 593.255/(300*400)              = 0.004944
//   floor= 0.03 f_cu/f_y = 0.03*30/420                = 0.002143
//
// A_f is the Q_u term alone because [4-49] names it that way; taking the whole
// A_sf there would count N_u in A_n and again in the friction steel, and would
// give A_s 730.158 and A_h 296.627 - 23 % more steel than the clause asks for.
//
// A roughened joint takes mu_f 0.80 instead of 1.20, so
//   A_f = 200000/(365.2174*0.80) = 684.523 mm2
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/corbel_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';

const _geometry = CorbelGeometry(
  aMm: 150,
  dMm: 400,
  heightAtFaceMm: 500,
  heightAtMidMm: 300,
);

CorbelInput _input({
  double qu = 200000,
  double nu = 50000,
  double fy = 420,
  FrictionSurface surface = FrictionSurface.castInPlace,
  double? bearingArea,
  double? gammaC,
  CorbelGeometry geometry = _geometry,
}) => CorbelInput(
  quN: qu,
  nuN: nu,
  geometry: geometry,
  widthMm: 300,
  fcuNPerMm2: 30,
  fyNPerMm2: fy,
  frictionSurface: surface,
  bearingAreaMm2: bearingArea,
  gammaCBearing: gammaC,
);

void main() {
  group('the geometry of item 1', () {
    test('a <= d and a taper no steeper than half', () {
      expect(_geometry.isCorbel, isTrue);
      expect(_geometry.withinTwoDepths, isTrue);
    });

    test('a deeper than d is not a corbel', () {
      const g = CorbelGeometry(
        aMm: 450,
        dMm: 400,
        heightAtFaceMm: 500,
        heightAtMidMm: 300,
      );
      expect(g.isCorbel, isFalse);
    });

    test('a mid-length height under half the face is not a corbel', () {
      const g = CorbelGeometry(
        aMm: 150,
        dMm: 400,
        heightAtFaceMm: 500,
        heightAtMidMm: 200,
      );
      expect(g.isCorbel, isFalse);
    });
  });

  group('the steel', () {
    test('A_n from Eq [4-52]', () {
      expect(designCorbel(_input()).anMm2, closeTo(136.904, 1e-3));
    });

    test('N_u is not taken under 0.20 Q_u', () {
      final d = designCorbel(_input(nu: 10000));
      // the floor is 40 kN, so A_n is 40000/365.2174 and not 10000/365.2174
      expect(d.anMm2, closeTo(40000 / (420 / 1.15), 1e-6));
    });

    test('A_f is the Q_u term of Eq [4-48-أ] at alpha_f 90', () {
      // the sine of 90 degrees is 0.9999999999 in the series this file uses,
      // which is a 1e-3 mm2 difference and not a different formula
      expect(designCorbel(_input()).afMm2, closeTo(456.351, 1e-2));
    });

    test('A_sf adds the N_u term to A_f, Eq [4-48-ب]', () {
      expect(designCorbel(_input()).asfMm2, closeTo(593.255, 1e-2));
    });

    test('A_s is the greater of Eqs [4-49] and [4-50]', () {
      expect(designCorbel(_input()).asMm2, closeTo(593.255, 1e-2));
    });

    test('A_h is half the difference, Eq [4-53]', () {
      expect(designCorbel(_input()).ahMm2, closeTo(228.176, 1e-2));
    });

    test('a roughened joint is a lower mu and more steel', () {
      final inPlace = designCorbel(_input()).afMm2;
      final joint = designCorbel(
        _input(surface: FrictionSurface.roughenedJoint),
      ).afMm2;
      expect(joint, greaterThan(inPlace));
      expect(joint, closeTo(200000 / (420 / 1.15 * 0.8), 1e-2));
    });

    test('f_y above 420 is taken as 420', () {
      final at420 = designCorbel(_input(fy: 420)).asMm2;
      final at500 = designCorbel(_input(fy: 500)).asMm2;
      expect(at500, closeTo(at420, 1e-9));
    });

    test('the steel ratio clears 0.03 f_cu/f_y', () {
      final d = designCorbel(_input());
      expect(d.steelRatio, closeTo(0.0049438, 1e-7));
      expect(d.minimumRatio, closeTo(0.0021429, 1e-7));
      expect(d.steelRatio, greaterThan(d.minimumRatio));
      expect(d.pass, isTrue);
    });
  });

  group('the rows', () {
    test('the corbel, the load, the steel, the ratio, A_h and the side steel', () {
      final d = designCorbel(_input());
      expect(d.checks.length, 6);
      expect(d.checks[0].verdict, CheckVerdict.pass);
      expect(d.checks[1].verdict, CheckVerdict.pass);
      expect(d.checks[3].verdict, CheckVerdict.pass);
      expect(d.checks[5].verdict, CheckVerdict.silent);
    });

    test('a deep a makes the geometry row not applicable, not a pass', () {
      final d = designCorbel(
        _input(
          geometry: const CorbelGeometry(
            aMm: 450,
            dMm: 400,
            heightAtFaceMm: 500,
            heightAtMidMm: 300,
          ),
        ),
      );
      expect(d.checks[0].verdict, CheckVerdict.notApplicable);
    });

    test('the bearing row appears only when its two inputs are there', () {
      expect(designCorbel(_input()).checks.length, 6);
      final withBearing = designCorbel(
        _input(bearingArea: 45000, gammaC: 1.5),
      );
      expect(withBearing.checks.length, 7);
      final row = withBearing.checks[5];
      expect(row.source.page, '4-49');
      expect(row.verdict, CheckVerdict.pass);
      expect(row.limit, closeTo(0.67 * 45000 * 30 / 1.5, 1e-3));
    });

    test('the side steel row is an acknowledgement, not a citation', () {
      final row = designCorbel(_input()).checks.last;
      expect(row.verdict, CheckVerdict.silent);
      expect(row.source.kind, SourceKind.office);
      expect(row.source.isPrintedCode, isFalse);
      expect(row.source.reference, contains('3-2-4'));
      expect(row.source.reference, contains('no such clause'));
    });
  });
}
