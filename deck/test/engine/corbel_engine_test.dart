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
  heightAtEndMm: 300,
);

CorbelInput _input({
  double qu = 200000,
  double nu = 50000,
  double fy = 420,
  double angle = 90,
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
  frictionAngleDeg: angle,
  bearingAreaMm2: bearingArea,
  gammaCBearing: gammaC,
);

void main() {
  group('the geometry of item 1', () {
    test('a <= d and the end height no less than half the face height', () {
      expect(_geometry.isCorbel, isTrue);
      expect(_geometry.withinTwoDepths, isTrue);
    });

    test('a deeper than d is not a corbel', () {
      const g = CorbelGeometry(
        aMm: 450,
        dMm: 400,
        heightAtFaceMm: 500,
        heightAtEndMm: 300,
      );
      expect(g.isCorbel, isFalse);
    });

    test('an end height under half the face is not a corbel', () {
      const g = CorbelGeometry(
        aMm: 150,
        dMm: 400,
        heightAtFaceMm: 500,
        heightAtEndMm: 200,
      );
      expect(g.isCorbel, isFalse);
    });

    // ص.4-33 item 1 puts the second height at the corbel's END
    // («عند نهايتها»), not at its mid-length. This case is the one that tells
    // the two stations apart: the end is short, and if the code were still
    // reading a mid-length it would have nothing to reject with.
    test('the station is the end, and the end alone decides', () {
      const endShort = CorbelGeometry(
        aMm: 150,
        dMm: 400,
        heightAtFaceMm: 500,
        heightAtEndMm: 240, // under half of 500
      );
      expect(endShort.isCorbel, isFalse);

      const endClear = CorbelGeometry(
        aMm: 150,
        dMm: 400,
        heightAtFaceMm: 500,
        heightAtEndMm: 260, // over half of 500
      );
      expect(endClear.isCorbel, isTrue);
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
            heightAtEndMm: 300,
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

  group('the N_u floor of [4-52], ص.4-35', () {
    // The clause: «تعامل القوة N_u على أساس حمل، وألا تقل قيمتها في التصميم عن
    // 0.20 Q_u». The floor is on N_u itself, so it reaches every place N_u
    // enters the design, not A_n alone.
    //
    // Q_u 200 kN, N_u 36 kN, mu_f 1.20, alpha_f 30, f_y 420, gamma_s 1.15:
    //   floor  = 0.20 x 200                                   = 40 kN
    //   f_yd   = 420/1.15                                     = 365.2174
    //   sin 30 = 0.5000, cos 30 = 0.866025
    //   denom  = 365.2174 (1.20 x 0.5000 + 0.866025)          = 535.4180
    //   A_f    = 200000/535.4180                              = 373.540  [4-49]
    //   A_n    = 40000/365.2174                               = 109.524  [4-52]
    //   A_sf   = 373.540 + 40000/(365.2174 x 0.5000)
    //          = 373.540 + 219.048                            = 592.588  [4-50]
    //   A_s    = max(109.524 + 373.540, 109.524 + 0.6667 x 592.588)
    //          = max(483.064, 504.582)                        = 504.582
    //   A_h    = 0.50 (504.582 - 109.524)                     = 197.529  [4-53]
    //
    // With the raw N_u the same beam gives A_sf 570.683 and A_s 489.979:
    // 14.603 mm2 less steel, 2.98 %.
    test('the floor reaches the inclined steel and the area it governs', () {
      final r = designCorbel(_input(qu: 200000, nu: 36000, angle: 30));
      expect(r.afMm2, closeTo(373.540, 0.01));
      expect(r.anMm2, closeTo(109.524, 0.01));
      expect(r.asfMm2, closeTo(592.588, 0.01));
      expect(r.asMm2, closeTo(504.582, 0.01));
      expect(r.ahMm2, closeTo(197.529, 0.01));
    });

    // Vertical steel: the second branch needs N_u above 0.417 Q_u at mu_f 1.20,
    // so inside the floor's range the first branch always governs and the floor
    // cannot move A_s. A_s is A_n + A_f either way, and that is worth a test so
    // nobody "fixes" a difference that cannot exist.
    test('with vertical steel the floor moves A_n and not A_s', () {
      final r = designCorbel(_input(qu: 200000, nu: 5000, angle: 90));
      expect(r.anMm2, closeTo(40000 / 365.2174, 0.01));
      expect(r.asMm2, closeTo(r.anMm2 + r.afMm2, 0.01));
    });
  });
}
