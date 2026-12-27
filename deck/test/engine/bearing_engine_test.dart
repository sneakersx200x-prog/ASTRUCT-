// 4-2-4 bearing, against hand arithmetic from ص.4-49.
//
// 0.67 * A1 * f_cu / gamma_c with gamma_c 1.5 and A1 40000 at f_cu 35:
// 0.67 * 40000 = 26800; 26800 * 35 / 1.5 = 625333.33 N.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/bearing_engine.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  group('the confinement factor, item 1 of 4-2-4-1', () {
    test('no A2 is no lift', () {
      expect(bearingConfinement(a1Mm2: 40000), 1.0);
    });

    test('A2 four times A1 is sqrt(4) = 2, the ceiling', () {
      expect(bearingConfinement(a1Mm2: 40000, a2Mm2: 160000), closeTo(2.0, 1e-9));
    });

    test('A2 sixteen times A1 is still 2, not 4', () {
      expect(bearingConfinement(a1Mm2: 40000, a2Mm2: 640000), closeTo(2.0, 1e-9));
    });

    test('A2 of 2.25 A1 is 1.5', () {
      expect(bearingConfinement(a1Mm2: 40000, a2Mm2: 90000), closeTo(1.5, 1e-9));
    });

    test('A2 smaller than A1 does not divide the capacity', () {
      expect(bearingConfinement(a1Mm2: 40000, a2Mm2: 10000), 1.0);
    });
  });

  group('the resistance', () {
    test('0.67 A1 f_cu / gamma_c at 35 MPa and gamma_c 1.5', () {
      expect(
        bearingResistance(fcuNPerMm2: 35, gammaC: 1.5, a1Mm2: 40000),
        closeTo(625333.333333, 1e-3),
      );
    });

    test('with A2 at four times A1 the capacity doubles', () {
      expect(
        bearingResistance(
          fcuNPerMm2: 35,
          gammaC: 1.5,
          a1Mm2: 40000,
          a2Mm2: 160000,
        ),
        closeTo(1250666.666667, 1e-3),
      );
    });

    test('gamma_c is the caller\'s number, and it moves the answer', () {
      final atOneFive = bearingResistance(
        fcuNPerMm2: 35,
        gammaC: 1.5,
        a1Mm2: 40000,
      );
      final atOneSix = bearingResistance(
        fcuNPerMm2: 35,
        gammaC: 1.6,
        a1Mm2: 40000,
      );
      expect(atOneSix, lessThan(atOneFive));
      expect(atOneSix, closeTo(0.67 * 40000 * 35 / 1.6, 1e-6));
    });
  });

  group('A2 from the 1:2 spread, item 2', () {
    test('a 300 x 300 area at 200 mm deep grows by 2d on every side', () {
      // spread = 2 * 200 = 400 mm each side: (300 + 800) squared
      expect(
        bearingA2FromSpread(widthMm: 300, lengthMm: 300, depthMm: 200),
        closeTo(1100.0 * 1100.0, 1e-6),
      );
    });

    test('the member\'s own surface caps it', () {
      expect(
        bearingA2FromSpread(
          widthMm: 300,
          lengthMm: 300,
          depthMm: 200,
          resistingSurfaceMm2: 500000,
        ),
        500000,
      );
    });
  });

  group('the row', () {
    test('a demand inside the resistance passes', () {
      final row = bearingCheck(
        fcuNPerMm2: 35,
        gammaC: 1.5,
        a1Mm2: 40000,
        demandN: 600000,
      );
      expect(row.verdict, CheckVerdict.pass);
      expect(row.source.page, '4-49');
      expect(row.limit, closeTo(625333.333333, 1e-3));
    });

    test('a demand over it fails', () {
      final row = bearingCheck(
        fcuNPerMm2: 35,
        gammaC: 1.5,
        a1Mm2: 40000,
        demandN: 700000,
      );
      expect(row.verdict, CheckVerdict.fail);
    });

    test('a demand exactly at the resistance passes', () {
      final row = bearingCheck(
        fcuNPerMm2: 35,
        gammaC: 1.5,
        a1Mm2: 40000,
        demandN: 625333.333333,
      );
      expect(row.verdict, CheckVerdict.pass);
      expect(row.ratio, closeTo(1.0, 1e-6));
    });
  });
}
