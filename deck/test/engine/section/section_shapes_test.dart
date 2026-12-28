// Every shape against a hand-computable answer, and every shape's closed form
// against its own outline.
//
// The closed-form numbers below are worked out in the comment above each test:
// areas as sums of rectangles, centroids as sum(A y) / sum(A), second moments as
// the parts' own b h^3 / 12 plus A d^2 about the centroid. Nothing here is
// "it returns a number".
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/section/geometry.dart';
import 'package:astruct/engine/section/properties.dart';
import 'package:astruct/engine/section/shapes.dart';

void main() {
  group('a rectangle', () {
    const rect = RectangleSection(widthMm: 300, depthMm: 600);

    test('area, second moments, moduli and radii', () {
      // b = 300, h = 600.
      //   A   = b h            = 180 000 mm2
      //   Ix  = b h^3 / 12     = 5.4e9 mm4
      //   Iy  = h b^3 / 12     = 1.35e9 mm4
      //   Wx  = Ix / 300       = 1.8e7 mm3 at either face
      //   Wy  = Iy / 150       = 9e6 mm3 at either face
      //   rx  = sqrt(Ix / A)   = sqrt(30 000) = 173.2051 mm
      final p = SectionProperties.of(rect);
      expect(p.areaMm2, closeTo(180000, 1e-9));
      expect(p.cxMm, closeTo(150, 1e-12));
      expect(p.cyMm, closeTo(300, 1e-12));
      expect(p.ixMm4, closeTo(5.4e9, 1e-3));
      expect(p.iyMm4, closeTo(1.35e9, 1e-3));
      expect(p.ixyMm4, closeTo(0, 1e-6));
      expect(p.sxTopMm3, closeTo(1.8e7, 1e-3));
      expect(p.sxBottomMm3, closeTo(1.8e7, 1e-3));
      expect(p.syLeftMm3, closeTo(9e6, 1e-3));
      expect(p.rxMm, closeTo(math.sqrt(30000), 1e-9));
      expect(p.ryMm, closeTo(math.sqrt(7500), 1e-9));
      // A rectangle has no preferred direction: the principal angle is zero and
      // the two principal moments are Ix and Iy.
      expect(p.thetaPDeg, closeTo(0, 1e-12));
      expect(p.i1Mm4, closeTo(5.4e9, 1e-3));
      expect(p.i2Mm4, closeTo(1.35e9, 1e-3));
    });

    test('moved, it carries its centroid with it and keeps its inertia', () {
      const moved = RectangleSection(
        widthMm: 300,
        depthMm: 600,
        leftMm: 1000,
        bottomMm: -2000,
      );
      final p = SectionProperties.of(moved);
      expect(p.cxMm, closeTo(1150, 1e-9));
      expect(p.cyMm, closeTo(-1700, 1e-9));
      expect(p.ixMm4, closeTo(5.4e9, 1e-3));
      expect(p.iyMm4, closeTo(1.35e9, 1e-3));
    });
  });

  group('a circle', () {
    test('area pi d^2 / 4 and inertia pi d^4 / 64', () {
      // d = 600: A = pi * 300^2 = 282 743.34 mm2
      //          I = pi * 600^4 / 64 = 6.3617251e9 mm4
      //          W = I / 300 = 2.1205750e7 mm3
      //          r = sqrt(I / A) = d / 4 = 150 mm
      final p = SectionProperties.of(const CircleSection(diameterMm: 600));
      expect(p.areaMm2, closeTo(282743.3388230814, 1e-6));
      expect(p.ixMm4, closeTo(6361725123.519331, 1e-2));
      expect(p.iyMm4, closeTo(6361725123.519331, 1e-2));
      expect(p.ixyMm4, closeTo(0, 1e-3));
      expect(p.sxTopMm3, closeTo(6361725123.519331 / 300, 1e-2));
      expect(p.rxMm, closeTo(150, 1e-9));
      expect(p.i1Mm4, closeTo(p.i2Mm4, 1e-3));
    });

    test('a pipe: pi (D^4 - d^4) / 64', () {
      // D = 600, d = 400: A = pi (300^2 - 200^2) = 157 079.63 mm2
      //                  I = pi (600^4 - 400^4) / 64 = 5.1050881e9 mm4
      final p = SectionProperties.of(
        const HollowCircleSection(outerDiameterMm: 600, innerDiameterMm: 400),
      );
      expect(p.areaMm2, closeTo(157079.63267948964, 1e-6));
      expect(p.ixMm4, closeTo(5105088062.083414, 1e-2));
      expect(p.sxTopMm3, closeTo(5105088062.083414 / 300, 1e-2));
    });
  });

  group('the T of the reference tab', () {
    // Flange 1200 x 250 on a 300 web, overall depth 700, the flange at the top.
    //   A   = 1200*250 + 300*450 = 300 000 + 135 000 = 435 000 mm2
    //   from the flange face: (300 000*125 + 135 000*475) / 435 000 = 233.6207
    //   so from the bottom: 700 - 233.6207 = 466.3793 mm
    //   Ix  = 1200*250^3/12 + 300 000*(233.6207-125)^2
    //       + 300*450^3/12  + 135 000*(475-233.6207)^2 = 1.5245797e10 mm4
    //   Wx at the top    = Ix / 233.6207 = 6.5258764e7 mm3
    //   Wx at the bottom = Ix / 466.3793 = 3.2689695e7 mm3
    const t = TSection(
      flangeWidthMm: 1200,
      flangeThicknessMm: 250,
      overallDepthMm: 700,
      webWidthMm: 300,
    );

    test('area, centroid, inertia and both moduli', () {
      final p = SectionProperties.of(t);
      expect(p.areaMm2, closeTo(435000, 1e-6));
      expect(p.cyMm, closeTo(466.37931034482756, 1e-9));
      expect(p.cxMm, closeTo(600, 1e-9));
      expect(p.ixMm4, closeTo(15245797413.793102, 1e-2));
      expect(p.sxTopMm3, closeTo(65258763.83763837, 1e-1));
      expect(p.sxBottomMm3, closeTo(32689695.009242143, 1e-1));
      // The compression face is the flange, and it is the closer of the two to
      // the centroid: its modulus is the larger, which is the whole reason a T
      // is not analysed as its web rectangle.
      expect(p.sxTopMm3, greaterThan(p.sxBottomMm3));
      expect(p.sxTopMm3 / p.sxBottomMm3, closeTo(1.9963, 1e-3));
    });

    test('inverted, it is the same inertia and a mirrored centroid', () {
      final p = SectionProperties.of(
        const InvertedTSection(
          flangeWidthMm: 1200,
          flangeThicknessMm: 250,
          overallDepthMm: 700,
          webWidthMm: 300,
        ),
      );
      expect(p.areaMm2, closeTo(435000, 1e-6));
      expect(p.cyMm, closeTo(233.6206896551724, 1e-9));
      expect(p.ixMm4, closeTo(15245797413.793102, 1e-2));
    });
  });

  group('the L', () {
    // Vertical leg 200 x 600 on the left, horizontal leg 200 x 200 at the top,
    // so the whole is 400 wide and 600 deep.
    //   A  = 200*600 + 200*200 = 120 000 + 40 000 = 160 000 mm2
    //   cy = (120 000*300 + 40 000*500) / 160 000 = 350 mm from the bottom
    //   cx = (120 000*100 + 40 000*300) / 160 000 = 150 mm from the left
    //   Ix = 200*600^3/12 + 120 000*(300-350)^2
    //      + 200*200^3/12 + 40 000*(500-350)^2 = 4.9333333e9 mm4
    //   Iy = 600*200^3/12 + 120 000*(100-150)^2
    //      + 200*200^3/12 + 40 000*(300-150)^2 = 1.7333333e9 mm4
    //   Ixy = 120 000*(-50)(-50) + 40 000*(150)(150) = 1.2e9 mm4
    //   theta = 0.5 atan(-2*1.2e9 / (4.9333e9 - 1.7333e9)) = -18.4349 deg
    //   I1,2 = 3.3333e9 +/- sqrt(1.6e9^2 + 1.2e9^2) = 5.3333e9, 1.3333e9
    const l = LSection(
      verticalDepthMm: 600,
      horizontalWidthMm: 400,
      verticalThicknessMm: 200,
      horizontalThicknessMm: 200,
    );

    test('area, both centroid coordinates and both inertias', () {
      final p = SectionProperties.of(l);
      expect(p.areaMm2, closeTo(160000, 1e-6));
      expect(p.cxMm, closeTo(150, 1e-9));
      expect(p.cyMm, closeTo(350, 1e-9));
      expect(p.ixMm4, closeTo(4933333333.333334, 1e-2));
      expect(p.iyMm4, closeTo(1733333333.3333335, 1e-2));
      expect(p.ixyMm4, closeTo(1200000000, 1e-2));
    });

    test('the principal axes of an unsymmetric shape, by hand', () {
      final p = SectionProperties.of(l);
      expect(p.thetaPDeg, closeTo(-18.434948822922006, 1e-9));
      expect(p.i1Mm4, closeTo(5333333333.333334, 1e-2));
      expect(p.i2Mm4, closeTo(1333333333.3333337, 1e-2));
      // The two invariants, which any principal calculation has to keep:
      //   I1 + I2 = Ix + Iy    and    I1 I2 = Ix Iy - Ixy^2
      expect(p.i1Mm4 + p.i2Mm4, closeTo(p.ixMm4 + p.iyMm4, 1e-3));
      expect(
        p.i1Mm4 * p.i2Mm4,
        closeTo(p.ixMm4 * p.iyMm4 - p.ixyMm4 * p.ixyMm4, 1e9),
      );
    });
  });

  group('an I and a channel', () {
    // Both 600 deep, 300 wide overall, flanges 40 thick, web 20 thick.
    //   I:  A = 2*300*40 + 20*520 = 24 000 + 10 400 = 34 400 mm2
    //       Ix = 2*(300*40^3/12 + 12 000*280^2) + 20*520^3/12
    //          = 2*(1.6e6 + 9.408e8) + 2.34347e8 = 2.1191467e9 mm4
    //       Iy = 2*40*300^3/12 + 520*20^3/12 = 1.8e8 + 3.46667e5 mm4
    test('the I section', () {
      final p = SectionProperties.of(
        const ISection(
          overallDepthMm: 600,
          flangeWidthMm: 300,
          flangeThicknessMm: 40,
          webThicknessMm: 20,
        ),
      );
      expect(p.areaMm2, closeTo(34400, 1e-6));
      expect(p.cyMm, closeTo(300, 1e-9));
      expect(p.ixMm4, closeTo(2119146666.6666667, 1e-2));
      expect(p.iyMm4, closeTo(180346666.66666666, 1e-2));
      expect(p.thetaPDeg, closeTo(0, 1e-12));
    });

    test('the channel, whose centroid is not at mid-width', () {
      //   A  = 20*600 + 2*280*40 = 34 400 mm2
      //   cx = (12 000*10 + 2*11 200*160) / 34 400 = 107.67442 mm
      //   Ix = 2*(300*40^3/12 + 11 200*280^2) + 20*520^3/12 = 2.1191467e9 mm4
      //        (the flanges are 280 wide and the web is the full 600 deep)
      //   Iy = 600*20^3/12 + 12 000*(10-107.67442)^2
      //      + 2*(40*280^3/12 + 11 200*(160-107.67442)^2) = 3.2256062e8 mm4
      final p = SectionProperties.of(
        const ChannelSection(
          overallDepthMm: 600,
          flangeWidthMm: 300,
          flangeThicknessMm: 40,
          webThicknessMm: 20,
        ),
      );
      expect(p.areaMm2, closeTo(34400, 1e-6));
      expect(p.cxMm, closeTo(107.67441860465117, 1e-9));
      expect(p.ixMm4, closeTo(2119146666.6666667, 1e-2));
      expect(p.iyMm4, closeTo(322560620.1550387, 1e-1));
      expect(p.syLeftMm3, closeTo(p.iyMm4 / 107.67441860465117, 1e-3));
    });
  });

  group('every shape, two ways', () {
    // The closed form is built from the shape's own rectangles or its own
    // circle formula; the outline is the polygon of its corners, integrated by
    // Green's theorem. They share no arithmetic, so agreement is evidence.
    final straight = <String, SectionShape>{
      'rectangle': const RectangleSection(widthMm: 300, depthMm: 600),
      'T': const TSection(
        flangeWidthMm: 1200,
        flangeThicknessMm: 250,
        overallDepthMm: 700,
        webWidthMm: 300,
      ),
      'inverted T': const InvertedTSection(
        flangeWidthMm: 1200,
        flangeThicknessMm: 250,
        overallDepthMm: 700,
        webWidthMm: 300,
      ),
      'L': const LSection(
        verticalDepthMm: 600,
        horizontalWidthMm: 400,
        verticalThicknessMm: 200,
        horizontalThicknessMm: 200,
      ),
      'I': const ISection(
        overallDepthMm: 600,
        flangeWidthMm: 300,
        flangeThicknessMm: 40,
        webThicknessMm: 20,
      ),
      'channel': const ChannelSection(
        overallDepthMm: 600,
        flangeWidthMm: 300,
        flangeThicknessMm: 40,
        webThicknessMm: 20,
      ),
    };

    for (final entry in straight.entries) {
      test('${entry.key}: the closed form and the outline agree', () {
        final closed = entry.value.moments;
        final outline = polygonMoments(entry.value.outline);
        expect(outline.areaMm2, closeTo(closed.areaMm2, closed.areaMm2 * 1e-9));
        expect(
          outline.secondAboutXMm4,
          closeTo(closed.secondAboutXMm4, closed.secondAboutXMm4.abs() * 1e-9),
        );
        expect(
          outline.secondAboutYMm4,
          closeTo(closed.secondAboutYMm4, closed.secondAboutYMm4.abs() * 1e-9),
        );
        expect(
          outline.productMm4,
          closeTo(closed.productMm4, closed.productMm4.abs() * 1e-9 + 1),
        );
      });
    }

    test('the circle is exact and its outline is the approximation', () {
      const c = CircleSection(diameterMm: 600);
      final outline = polygonMoments(c.outline);
      expect(
        outline.areaMm2,
        closeTo(c.moments.areaMm2, c.moments.areaMm2 * 1e-5),
      );
      expect(
        outline.secondAboutXMm4,
        closeTo(c.moments.secondAboutXMm4, c.moments.secondAboutXMm4 * 1e-5),
      );
    });
  });

  group('the same shape three ways', () {
    // A T built as one polygon of eight corners, as the named shape, and as a
    // composite of two rectangles. All three are the same area and the same
    // inertia, or one of the three is wrong.
    const bf = 1200.0, tf = 250.0, h = 700.0, bw = 300.0;
    final asPolygon = PolygonSection(<Point2>[
      Point2((bf - bw) / 2, 0),
      Point2((bf + bw) / 2, 0),
      Point2((bf + bw) / 2, h - tf),
      Point2(bf, h - tf),
      Point2(bf, h),
      Point2(0, h),
      Point2(0, h - tf),
      Point2((bf - bw) / 2, h - tf),
    ]);
    final asComposite = CompositeSection(
      parts: <SectionPart>[
        const SectionPart(
          shape: RectangleSection(
            widthMm: bw,
            depthMm: h - tf,
            leftMm: (bf - bw) / 2,
          ),
          label: 'web',
        ),
        const SectionPart(
          shape: RectangleSection(widthMm: bf, depthMm: tf, bottomMm: h - tf),
          label: 'flange',
        ),
      ],
    );
    const named = TSection(
      flangeWidthMm: bf,
      flangeThicknessMm: tf,
      overallDepthMm: h,
      webWidthMm: bw,
    );

    test('area, centroid and inertia agree to the last digit', () {
      final a = SectionProperties.of(asPolygon);
      final b = SectionProperties.of(asComposite);
      final c = SectionProperties.of(named);
      for (final p in <SectionProperties>[b, c]) {
        expect(p.areaMm2, closeTo(a.areaMm2, 1e-6));
        expect(p.cyMm, closeTo(a.cyMm, 1e-9));
        expect(p.ixMm4, closeTo(a.ixMm4, 1e-2));
        expect(p.iyMm4, closeTo(a.iyMm4, 1e-2));
      }
    });

    test('and a void is subtracted, not ignored', () {
      // A 400 x 400 square with a 200 x 200 hole in the middle:
      //   A   = 160 000 - 40 000 = 120 000 mm2
      //   Ix  = 400*400^3/12 - 200*200^3/12 = 2.13333e9 - 1.33333e8 = 2e9 mm4
      final ring = rectangleWithHole(
        outer: const RectangleSection(widthMm: 400, depthMm: 400),
        hole: const RectangleSection(
          widthMm: 200,
          depthMm: 200,
          leftMm: 100,
          bottomMm: 100,
        ),
      );
      final p = SectionProperties.of(ring);
      expect(p.areaMm2, closeTo(120000, 1e-6));
      expect(p.ixMm4, closeTo(2e9, 1e-2));
      expect(p.iyMm4, closeTo(2e9, 1e-2));
      expect(p.cxMm, closeTo(200, 1e-9));
      expect(p.cyMm, closeTo(200, 1e-9));
    });
  });

  group('rotation', () {
    test('the principal moments do not care which way the shape faces', () {
      // The L of the group above, turned by three angles. A principal moment is
      // a property of the area, not of the axes, so it may not move; the
      // principal angle must move by exactly the angle of the turn.
      final base = PolygonSection(<Point2>[
        const Point2(0, 0),
        const Point2(200, 0),
        const Point2(200, 400),
        const Point2(400, 400),
        const Point2(400, 600),
        const Point2(0, 600),
      ]);
      final reference = SectionProperties.of(base);
      for (final degrees in <double>[37, 90, -12.5]) {
        final turned = SectionProperties.of(
          base.rotated(degrees * math.pi / 180),
        );
        expect(turned.areaMm2, closeTo(reference.areaMm2, 1e-6));
        expect(turned.i1Mm4, closeTo(reference.i1Mm4, reference.i1Mm4 * 1e-9));
        expect(turned.i2Mm4, closeTo(reference.i2Mm4, reference.i2Mm4 * 1e-9));
        final expected = reference.thetaPDeg + degrees;
        // The angle is reported in (-90, 90], so it comes back modulo 180.
        final difference = (turned.thetaPDeg - expected) % 180;
        expect(
          math.min(difference.abs(), 180 - difference.abs()),
          closeTo(0, 1e-6),
          reason: 'the principal angle should follow a turn of $degrees deg',
        );
      }
    });

    test('a square has the same principal moments at any angle', () {
      final square = PolygonSection(<Point2>[
        const Point2(0, 0),
        const Point2(400, 0),
        const Point2(400, 400),
        const Point2(0, 400),
      ]);
      final a = SectionProperties.of(square);
      final b = SectionProperties.of(square.rotated(math.pi / 7));
      expect(b.i1Mm4, closeTo(a.i1Mm4, a.i1Mm4 * 1e-12));
      expect(b.i2Mm4, closeTo(a.i2Mm4, a.i2Mm4 * 1e-12));
      final squareI = 400 * 400 * 400 * 400 / 12;
      expect(a.i1Mm4, closeTo(squareI, squareI * 1e-12));
    });
  });

  group('refusals', () {
    test('a polygon of two points is not a polygon', () {
      expect(
        () => PolygonSection(const <Point2>[Point2(0, 0), Point2(1, 1)]),
        throwsArgumentError,
      );
    });

    test('a polygon that encloses nothing is refused', () {
      expect(
        () => PolygonSection(const <Point2>[
          Point2(0, 0),
          Point2(100, 0),
          Point2(200, 0),
        ]),
        throwsArgumentError,
      );
    });

    test('a composite of voids only is refused', () {
      expect(
        () => CompositeSection(
          parts: <SectionPart>[
            const SectionPart(
              shape: RectangleSection(widthMm: 10, depthMm: 10),
              sign: -1,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });
  });
}
