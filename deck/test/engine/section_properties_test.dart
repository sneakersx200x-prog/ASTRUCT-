// A T and an L, against the reference tab's own example and hand arithmetic.
//
// Flange 1200 x 250 on a 300 mm web, overall depth 700:
//   A = 1200*250 + 300*450 = 300000 + 135000 = 435000 mm2
//   y from the flange face = (300000*125 + 135000*475)/435000 = 233.6207 mm
//     (the tab prints 234)
//   I = 1200*250^3/12 + 300000*(233.6207-125)^2
//     + 300*450^3/12  + 135000*(475-233.6207)^2
//     = 1.5625e9 + 3.53936e9 + 2.278125e9 + 7.86564e9 = 1.52456e10 mm4
//     (the tab prints 1.52e10)
//   the web rectangle alone is 300*700^3/12 = 8.575e9, so the ratio is 1.778
//     (the tab prints 1.8)
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/section_properties.dart';

void main() {
  group('the T of the reference tab', () {
    final t = tSectionProperties(
      const TSection(
        flangeWidthMm: 1200,
        flangeThicknessMm: 250,
        overallDepthMm: 700,
        webWidthMm: 300,
      ),
    );

    test('the web depth is the overall depth less the flange', () {
      const s = TSection(
        flangeWidthMm: 1200,
        flangeThicknessMm: 250,
        overallDepthMm: 700,
        webWidthMm: 300,
      );
      expect(s.webDepthMm, 450);
    });

    test('the area is the two rectangles', () {
      expect(t.areaMm2, closeTo(435000, 1e-6));
    });

    test('the centroid is 233.62 mm from the flange face', () {
      expect(t.centroidFromTopMm, closeTo(233.6207, 1e-4));
    });

    test('the inertia is 1.52456e10 mm4', () {
      expect(t.inertiaAboutXMm4, closeTo(1.52456e10, 1e6));
    });

    test('the web rectangle alone is 8.575e9, and the ratio is 1.778', () {
      expect(t.rectangleInertiaMm4, closeTo(8.575e9, 1e5));
      expect(t.ratioToRectangle, closeTo(1.778, 1e-3));
    });

    test('the tension fibre below the centroid is what M_cr needs', () {
      expect(t.tensionFibreFromBottom(700), closeTo(700 - 233.6207, 1e-4));
    });
  });

  group('a rectangle dressed as a T', () {
    test('a flange as wide as the web is the rectangle, exactly', () {
      final r = tSectionProperties(
        const TSection(
          flangeWidthMm: 300,
          flangeThicknessMm: 250,
          overallDepthMm: 700,
          webWidthMm: 300,
        ),
      );
      expect(r.areaMm2, closeTo(300 * 700, 1e-6));
      expect(r.centroidFromTopMm, closeTo(350, 1e-9));
      expect(r.inertiaAboutXMm4, closeTo(r.rectangleInertiaMm4, 1e-3));
      expect(r.ratioToRectangle, closeTo(1.0, 1e-12));
    });
  });

  group('the L', () {
    test('the corner is counted once and the centroid moves sideways', () {
      final l = lSectionProperties(
        const LSection(
          verticalDepthMm: 600,
          horizontalWidthMm: 400,
          verticalThicknessMm: 200,
          horizontalThicknessMm: 200,
        ),
      );
      // vertical leg 200 x 600 = 120000, plus 200 x 200 = 40000 beyond it
      expect(l.areaMm2, closeTo(160000, 1e-6));
      // y from the top: (120000*300 + 40000*100)/160000 = 250
      expect(l.centroidFromTopMm, closeTo(250, 1e-6));
      // x from the left: (120000*100 + 40000*300)/160000 = 150
      expect(l.centroidFromLeftMm, closeTo(150, 1e-6));
      // and the two inertias are not equal, which a rectangle's would be
      expect(l.inertiaAboutXMm4, isNot(closeTo(l.inertiaAboutYMm4, 1e6)));
    });
  });
}
