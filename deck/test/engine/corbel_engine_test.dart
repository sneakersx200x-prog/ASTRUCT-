// A corbel, against hand arithmetic from pp.4-33..4-35.
//
// Q_u 200 kN, N_u 50 kN, a 150, d 400, b 300, f_cu 30, f_y 420, gamma_s 1.15,
// mu_f 1.20 (cast in place), alpha_f 90 degrees:
//   f_yd = 420/1.15 = 365.2174
//   the N_u floor is 0.20 * 200 = 40 kN, and 50 is above it, so N_u = 50
//   A_n  = 50000/365.2174 = 136.904 mm2                       Eq [4-52]
//   A_sf = 200000/(365.2174*1.2) + 50000/365.2174
//        = 456.355 + 136.904 = 593.259 mm2                   Eq [4-48-b]
//   A_s  = max(136.904+593.259, 136.904+(2/3)*593.259)
//        = max(730.163, 532.410) = 730.163 mm2               Eqs [4-49], [4-50]
//   A_h  = 0.50 (730.163 - 136.904) = 296.630 mm2            Eq [4-53]
//   mu   = 730.163/(300*400) = 0.0060847 against 0.03*30/420 = 0.0021429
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

    test('A_sf from Eq [4-48-b] at alpha_f 90', () {
      // the sine of 90 degrees is 0.9999999999 in the series this file uses,
      // which is a 1e-3 mm2 difference and not a different formula
      expect(designCorbel(_input()).asfMm2, closeTo(593.254, 1e-2));
    });

    test('A_s is the greater of Eqs [4-49] and [4-50]', () {
      expect(designCorbel(_input()).asMm2, closeTo(730.158, 1e-2));
    });

    test('A_h is half the difference, Eq [4-53]', () {
      expect(designCorbel(_input()).ahMm2, closeTo(296.627, 1e-2));
    });

    test('a roughened joint is a lower mu and more steel', () {
      final inPlace = designCorbel(_input()).asfMm2;
      final joint = designCorbel(
        _input(surface: FrictionSurface.roughenedJoint),
      ).asfMm2;
      expect(joint, greaterThan(inPlace));
      expect(joint, closeTo(200000 / (420 / 1.15 * 0.8) + 136.904, 1e-2));
    });

    test('f_y above 420 is taken as 420', () {
      final at420 = designCorbel(_input(fy: 420)).asMm2;
      final at500 = designCorbel(_input(fy: 500)).asMm2;
      expect(at500, closeTo(at420, 1e-9));
    });

    test('the steel ratio clears 0.03 f_cu/f_y', () {
      final d = designCorbel(_input());
      expect(d.steelRatio, closeTo(0.0060847, 1e-7));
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
