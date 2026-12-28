// engine: section_properties
// verification: level 2 (closed form) + level 1 (identity)
// source: the section specification, §6 reference cases and §10 test list
// units: mm, mm2, mm3, mm4, degrees  (no conversion inside the engine)
// tolerance: rel 1e-9 for analytic values, rel 1e-6 where a value comes from an
//            iteration (the plastic modulus) or from a polygon outline
// does NOT prove: that any design using these numbers is right; that a shape
//                 not in the table behaves
// reviewer: the numbers in §6 were re-derived by hand, case by case, before
//           they were written here (see the note on each test)
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/section/section_engine.dart';

void expectRel(
  num actual,
  num expected, {
  // The reference table of §6 prints six decimals. A number printed to six
  // decimals cannot be compared to nine, so the comparison here is 1e-6
  // relative - which on the smallest of these (a section modulus of 2e6 mm3) is
  // still 2 mm3. The engine's own accuracy is far better than that: the
  // geometry tests hold 1e-12 on the same integrals.
  double tolerance = 1e-6,
  String? reason,
}) {
  printOnFailure(
    'actual=$actual expected=$expected '
    'diff=${actual - expected} rel=${(actual - expected).abs() / (expected == 0 ? 1 : expected.abs())}',
  );
  // A zero expectation cannot be compared relatively: the polygon integration
  // leaves a residue of a few 1e-10 mm4 where the exact answer is zero, and a
  // relative test on zero would fail on an answer that is right to twelve
  // significant figures.
  expect(
    actual,
    expected == 0
        ? closeTo(0, 1e-6)
        : closeTo(expected, expected.abs() * tolerance),
    reason: reason,
  );
}

const rect300x500 = <Point2>[
  Point2(-150, -250),
  Point2(150, -250),
  Point2(150, 250),
  Point2(-150, 250),
];

/// T: flange 600 x 150 on a web 250 x 500, bottom face at y = 0.
const teePolygon = <Point2>[
  Point2(175, 0),
  Point2(425, 0),
  Point2(425, 500),
  Point2(600, 500),
  Point2(600, 650),
  Point2(0, 650),
  Point2(0, 500),
  Point2(175, 500),
];

/// L 400 x 400, 100 thick, both legs at the bottom-left.
const ellPolygon = <Point2>[
  Point2(0, 0),
  Point2(400, 0),
  Point2(400, 100),
  Point2(100, 100),
  Point2(100, 400),
  Point2(0, 400),
];

void main() {
  group('§6 the eleven reference cases', () {
    test('rect_300x500_all', () {
      // b h^3/12 = 300*500^3/12 = 3.125e9; h b^3/12 = 500*300^3/12 = 1.125e9
      // Sx = Ix/250 = 1.25e7; Zx = b h^2/4 = 300*250000/4 = 1.875e7
      // rx = sqrt(3.125e9/1.5e5) = 144.337567; ry = sqrt(1.125e9/1.5e5) = 86.602540
      final p = propertiesOf(outer: rect300x500, label: 'rect 300x500');
      expectRel(p.areaMm2, 150000);
      expect(p.cxMm.abs(), lessThan(1e-6));
      expect(p.cyMm.abs(), lessThan(1e-6));
      expectRel(p.ixMm4, 3125000000);
      expectRel(p.iyMm4, 1125000000);
      expect(p.ixyMm4.abs(), lessThan(1e-6));
      expectRel(p.sxTopMm3, 12500000);
      expectRel(p.sxBottomMm3, 12500000);
      expectRel(p.syLeftMm3, 7500000);
      expectRel(p.syRightMm3, 7500000);
      expectRel(p.zxMm3!, 18750000, tolerance: 1e-9);
      expectRel(p.yPnaMm!, 0, tolerance: 1e-6);
      expectRel(p.rxMm, 144.337567);
      expectRel(p.ryMm, 86.602540);
      expectRel(p.i1Mm4, 3125000000);
      expectRel(p.i2Mm4, 1125000000);
      expect(p.thetaPDeg.abs(), lessThan(1e-6));
      expect(p.isConnected, isTrue);
      expect(p.warnings, isEmpty);
    });

    test('circle_500_analytic', () {
      // A = pi R^2 = 196349.540849; I = pi D^4/64 = 3067961575.771
      // Sx = I/250 = 12271846.303; Zx = D^3/6 = 20833333.333
      final p = SectionProperties.of(const CircleSection(diameterMm: 500));
      expectRel(p.areaMm2, 196349.540849);
      expectRel(p.ixMm4, 3067961575.771);
      expectRel(p.iyMm4, 3067961575.771);
      expect(p.ixyMm4.abs(), lessThan(1e-6));
      expectRel(p.sxTopMm3, 12271846.303);
      expectRel(p.zxMm3!, 20833333.333, tolerance: 1e-9);
      expectRel(p.rxMm, 125, tolerance: 1e-12);
    });

    test('circle_not_polygonised', () {
      // A 256-sided outline is short of the circle by 0.0015 %, which is
      // exactly the difference the specification says must not appear in the
      // analytic path: the two areas have to disagree by more than 1e-4
      // relatively for this test to mean anything, and the analytic one has to
      // be the exact value.
      final analytic = SectionProperties.of(
        const CircleSection(diameterMm: 500),
      );
      final asPolygon = SectionProperties.of(
        PolygonSection(circleOutline(diameterMm: 500, sides: 256)),
      );
      final gap =
          (analytic.areaMm2 - asPolygon.areaMm2).abs() / analytic.areaMm2;
      printOnFailure(
        'analytic=${analytic.areaMm2} polygon=${asPolygon.areaMm2} '
        'gap=$gap',
      );
      expect(gap, greaterThan(1e-4));
      expectRel(analytic.areaMm2, math.pi * 250 * 250);
    });

    test('hollow_circle_500_300', () {
      // A = pi(250^2 - 150^2) = 125663.706144
      // I = pi(500^4 - 300^4)/64 = 2670353755.551
      // Sx = I/250 = 10681415.022; Z = (D^3 - d^3)/6 = 16333333.333
      final p = SectionProperties.of(
        const HollowCircleSection(outerDiameterMm: 500, innerDiameterMm: 300),
      );
      expectRel(p.areaMm2, 125663.706144);
      expectRel(p.ixMm4, 2670353755.551);
      expectRel(p.sxTopMm3, 10681415.022);
      expectRel(p.zxMm3!, 16333333.333, tolerance: 1e-9);
    });

    test('hollow_rect_400x600_250x400', () {
      // (400*600^3 - 250*400^3)/12 = 5866666666.667
      // (600*400^3 - 400*250^3)/12 = 2679166666.667
      // Sx = Ix/300 = 19555555.556; Zx = (400*600^2 - 250*400^2)/4 = 26e6
      final p = propertiesOf(
        outer: const <Point2>[
          Point2(-200, -300),
          Point2(200, -300),
          Point2(200, 300),
          Point2(-200, 300),
        ],
        holes: const <List<Point2>>[
          <Point2>[
            Point2(-125, -200),
            Point2(125, -200),
            Point2(125, 200),
            Point2(-125, 200),
          ],
        ],
        label: 'hollow rect',
      );
      expectRel(p.areaMm2, 140000);
      expectRel(p.ixMm4, 5866666666.667);
      expectRel(p.iyMm4, 2679166666.667);
      expectRel(p.sxTopMm3, 19555555.556);
      expectRel(p.zxMm3!, 26000000, tolerance: 1e-9);
    });

    test('tee_600x150_250x500', () {
      // A = 600*150 + 250*500 = 215000
      // Cy = (90000*575 + 125000*250)/215000 = 386.046512
      // Ix = 8299806201.550; Iy = 3351041666.667
      // Sx top = Ix/(650-386.046512) = 31444199.751
      // Sx bottom = Ix/386.046512 = 21499497.971
      // y_PNA = 430 because 90000 + 70*250 = 107500 = A/2
      // Zx = 2*107500*215 = 46225000
      final p = propertiesOf(outer: teePolygon, label: 'T');
      expectRel(p.areaMm2, 215000);
      expectRel(p.cyMm, 386.046512);
      expectRel(p.cxMm, 300);
      expectRel(p.ixMm4, 8299806201.550);
      expectRel(p.iyMm4, 3351041666.667);
      expectRel(p.sxTopMm3, 31444199.751);
      expectRel(p.sxBottomMm3, 21499497.971);
      expectRel(p.yPnaMm!, 430, tolerance: 1e-6);
      expectRel(p.zxMm3!, 46225000, tolerance: 1e-9);
      expectRel(p.rxMm, 196.478370);
      expectRel(p.ryMm, 124.844865);
      expectRel(p.i1Mm4, 8299806201.550);
      expectRel(p.i2Mm4, 3351041666.667);
      expectRel(p.thetaPDeg, 0, tolerance: 1e-9);
    });

    test('ell_400x400_t100_concave', () {
      // A = 400*100 + 300*100 = 70000; Cx = Cy = 135.714286
      // Ix = Iy = 944047619.048; Ixy = -514285714.286
      // Sx top = Ix/264.285714 = 3572072.072; bottom = Ix/135.714286 = 6956140.351
      // y_PNA = 87.5 because 400*87.5 = 35000 = A/2; Zx = 2*35000*43.75
      // I1 = 1458333333.333; I2 = 429761904.762; theta_p = 45
      final p = propertiesOf(outer: ellPolygon, label: 'L');
      expectRel(p.areaMm2, 70000);
      expectRel(p.cxMm, 135.714286);
      expectRel(p.cyMm, 135.714286);
      expectRel(p.ixMm4, 944047619.048);
      expectRel(p.iyMm4, 944047619.048);
      expectRel(p.ixyMm4, -514285714.286);
      expectRel(p.sxTopMm3, 3572072.072);
      expectRel(p.sxBottomMm3, 6956140.351);
      expectRel(p.yPnaMm!, 87.5, tolerance: 1e-6);
      expectRel(p.zxMm3!, 3062500, tolerance: 1e-9);
      expectRel(p.i1Mm4, 1458333333.333);
      expectRel(p.i2Mm4, 429761904.762);
      expectRel(p.thetaPDeg, 45, tolerance: 1e-9);
      expectRel(p.rxMm, 116.130937);
      expectRel(p.ryMm, 116.130937);
      // A concave outline is supported, not refused, and it is still one piece.
      expect(p.isConnected, isTrue);
      expect(p.warns(SectionWarningKind.principalAxesRotated), isTrue);
    });

    test('i_section_300_20_10_500', () {
      // A = 2*300*20 + 10*460 = 16600
      // Ix = 2*(300*20^3/12 + 6000*240^2) + 10*460^3/12 = 772713333.333
      // Iy = 2*20*300^3/12 + 460*10^3/12 = 90038333.333
      // Sx = Ix/250 = 3090853.333; Zx = 2*(6000*240 + 2300*115) = 3409000
      final p = SectionProperties.of(
        const ISection(
          overallDepthMm: 500,
          flangeWidthMm: 300,
          flangeThicknessMm: 20,
          webThicknessMm: 10,
        ),
      );
      expectRel(p.areaMm2, 16600);
      expectRel(p.ixMm4, 772713333.333);
      expectRel(p.iyMm4, 90038333.333);
      expectRel(p.sxTopMm3, 3090853.333);
      expectRel(p.zxMm3!, 3409000, tolerance: 1e-9);
      expectRel(p.rxMm, 215.752163);
      expectRel(p.ryMm, 73.647783);
    });

    test('channel_300x100', () {
      // web 10 x 300 + two flanges 90 x 15
      // A = 5700; Cx = (3000*5 + 2700*55)/5700 = 28.684211
      // Ix = 77377500; Iy = 5400131.579; Sx = Ix/150 = 515850
      // Zx = 2*(150*2850 - (1500*75 + 1350*7.5)) = 609750
      final p = SectionProperties.of(
        const ChannelSection(
          overallDepthMm: 300,
          flangeWidthMm: 100,
          flangeThicknessMm: 15,
          webThicknessMm: 10,
        ),
      );
      expectRel(p.areaMm2, 5700);
      expectRel(p.cxMm, 28.684211);
      expectRel(p.cyMm, 150);
      expectRel(p.ixMm4, 77377500);
      expectRel(p.iyMm4, 5400131.579);
      expectRel(p.sxTopMm3, 515850);
      expectRel(p.zxMm3!, 609750, tolerance: 1e-9);
    });

    test('triangle_300x400', () {
      // (0,0), (300,0), (0,400): A = 60000, C = (100, 133.333333)
      // Ix = 300*400^3/36 = 533333333.333; Iy = 400*300^3/36 = 3e8
      // Ixy = -b^2 h^2/72 = -2e8
      // Sx top = Ix/266.666667 = 2e6; bottom = Ix/133.333333 = 4e6
      // y_PNA: 0.375 y^2 - 300 y + 30000 = 0 -> y = 117.157288
      // Zx = 3715728.752; I1 = 648207399.824; I2 = 185125933.509
      // theta_p = 29.871781; rx = 94.280904; ry = 70.710678
      final p = propertiesOf(
        outer: const <Point2>[Point2(0, 0), Point2(300, 0), Point2(0, 400)],
        label: 'triangle',
      );
      expectRel(p.areaMm2, 60000);
      expectRel(p.cxMm, 100);
      expectRel(p.cyMm, 133.333333);
      expectRel(p.ixMm4, 533333333.333);
      expectRel(p.iyMm4, 300000000);
      expectRel(p.ixyMm4, -200000000);
      expectRel(p.sxTopMm3, 2000000);
      expectRel(p.sxBottomMm3, 4000000);
      expectRel(p.yPnaMm!, 117.157288, tolerance: 1e-6);
      expectRel(p.zxMm3!, 3715728.752, tolerance: 1e-9);
      expectRel(p.i1Mm4, 648207399.824);
      expectRel(p.i2Mm4, 185125933.509);
      expectRel(p.thetaPDeg, 29.871781);
      expectRel(p.rxMm, 94.280904);
      expectRel(p.ryMm, 70.710678);
    });
  });

  group('§6 invariance', () {
    test('rotation_invariance', () {
      // The 300 x 500 rectangle turned 30 degrees about the origin:
      //   Ix' = Ix cos^2 + Iy sin^2 = 2.625e9
      //   Iy' = Ix sin^2 + Iy cos^2 = 1.625e9
      //   Ixy' = cs (Iyy - Ixx) = 0.4330127 * (-2e9) = -866025403.784
      // and the principal moments must be the unrotated ones exactly: this is
      // the test that catches a sign error in Ixy, which is the error this
      // engine had before this file existed.
      const c = 0.8660254037844387;
      const s = 0.49999999999999994;
      final turned = SectionProperties.of(
        PolygonSection(
          rect300x500
              .map((p) => Point2(p.xMm * c - p.yMm * s, p.xMm * s + p.yMm * c))
              .toList(growable: false),
        ),
      );
      final base = propertiesOf(outer: rect300x500);
      expectRel(turned.ixMm4, 2625000000);
      expectRel(turned.iyMm4, 1625000000);
      expectRel(turned.ixyMm4, -866025403.784);
      expectRel(turned.sxTopMm3, 9004949.606);
      expectRel(turned.i1Mm4, base.i1Mm4, tolerance: 1e-9);
      expectRel(turned.i2Mm4, base.i2Mm4, tolerance: 1e-9);
    });

    test('translation_invariance', () {
      final moved = propertiesOf(
        outer: rect300x500
            .map((p) => Point2(p.xMm + 1000, p.yMm + 1000))
            .toList(growable: false),
      );
      final base = propertiesOf(outer: rect300x500);
      expectRel(moved.cxMm, 1000, tolerance: 1e-12);
      expectRel(moved.cyMm, 1000, tolerance: 1e-12);
      expectRel(moved.ixMm4, base.ixMm4, tolerance: 1e-12);
      expectRel(moved.iyMm4, base.iyMm4, tolerance: 1e-12);
      expect(moved.ixyMm4.abs(), lessThan(1e-6));
      expectRel(moved.i1Mm4, base.i1Mm4, tolerance: 1e-12);
      expectRel(moved.i2Mm4, base.i2Mm4, tolerance: 1e-12);
    });

    test('winding_normalisation', () {
      final reversed = propertiesOf(
        outer: rect300x500.reversed.toList(growable: false),
      );
      final base = propertiesOf(outer: rect300x500);
      expectRel(reversed.areaMm2, base.areaMm2, tolerance: 1e-12);
      expectRel(reversed.ixMm4, base.ixMm4, tolerance: 1e-12);
      expectRel(reversed.iyMm4, base.iyMm4, tolerance: 1e-12);
      expect(reversed.warns(SectionWarningKind.windingReversed), isTrue);
    });

    test('composite_equals_polygon', () {
      final asPolygon = propertiesOf(outer: teePolygon, label: 'T polygon');
      final asParts = SectionProperties.of(
        CompositeSection(
          label: 'T parts',
          parts: <SectionPart>[
            const SectionPart(
              shape: RectangleSection(widthMm: 250, depthMm: 500, leftMm: 175),
              label: 'web',
            ),
            const SectionPart(
              shape: RectangleSection(
                widthMm: 600,
                depthMm: 150,
                bottomMm: 500,
              ),
              label: 'flange',
            ),
          ],
        ),
      );
      expectRel(asParts.areaMm2, asPolygon.areaMm2, tolerance: 1e-12);
      expectRel(asParts.cyMm, asPolygon.cyMm, tolerance: 1e-12);
      expectRel(asParts.ixMm4, asPolygon.ixMm4, tolerance: 1e-12);
      expectRel(asParts.iyMm4, asPolygon.iyMm4, tolerance: 1e-12);
      expectRel(asParts.zxMm3!, asPolygon.zxMm3!, tolerance: 1e-9);
    });

    test('composite_with_hole', () {
      // 400 x 600 minus a 200 circle: A = 240000 - 31415.927 = 208584.073
      // Ix = 7.2e9 - 78539816.3 = 7121460183.8; Iy = 2.4e9 - 78539816.3
      final withHole = SectionProperties.of(
        CompositeSection(
          label: 'rect with hole',
          parts: <SectionPart>[
            const SectionPart(
              shape: RectangleSection(widthMm: 400, depthMm: 600),
              label: 'solid',
            ),
            const SectionPart(
              shape: CircleSection(
                diameterMm: 200,
                centerXMm: 200,
                centerYMm: 300,
              ),
              sign: -1,
              label: 'hole',
            ),
          ],
        ),
      );
      expectRel(withHole.areaMm2, 208584.073, tolerance: 1e-6);
      expectRel(withHole.ixMm4, 7121460183.8, tolerance: 1e-6);
      expectRel(withHole.iyMm4, 3121460183.8, tolerance: 1e-6);
    });
  });

  group('§7 refusals and flags', () {
    test('bowtie_rejected', () {
      expect(
        () => propertiesOf(
          outer: const <Point2>[
            Point2(0, 0),
            Point2(200, 200),
            Point2(200, 0),
            Point2(0, 200),
          ],
        ),
        throwsA(
          isA<SectionGeometryException>().having(
            (e) => e.error,
            'error',
            SectionGeometryError.selfIntersecting,
          ),
        ),
      );
    });

    test('zero_area_rejected', () {
      expect(
        () => propertiesOf(
          outer: const <Point2>[Point2(0, 0), Point2(100, 0), Point2(200, 0)],
        ),
        throwsA(
          isA<SectionGeometryException>().having(
            (e) => e.error,
            'error',
            SectionGeometryError.zeroArea,
          ),
        ),
      );
    });

    test('duplicate_vertex_rejected', () {
      expect(
        () => propertiesOf(
          outer: const <Point2>[
            Point2(0, 0),
            Point2(100, 0),
            Point2(100, 0),
            Point2(100, 100),
          ],
        ),
        throwsA(
          isA<SectionGeometryException>().having(
            (e) => e.error,
            'error',
            SectionGeometryError.duplicateVertex,
          ),
        ),
      );
    });

    test('hole_outside_rejected', () {
      expect(
        () => propertiesOf(
          outer: rect300x500,
          holes: const <List<Point2>>[
            <Point2>[
              Point2(200, -50),
              Point2(300, -50),
              Point2(300, 50),
              Point2(200, 50),
            ],
          ],
        ),
        throwsA(
          isA<SectionGeometryException>().having(
            (e) => e.error,
            'error',
            SectionGeometryError.holeOutsideOuter,
          ),
        ),
      );
    });

    test('disconnected_flagged', () {
      final p = SectionProperties.of(
        CompositeSection(
          label: 'two boxes',
          parts: const <SectionPart>[
            SectionPart(
              shape: RectangleSection(widthMm: 100, depthMm: 100),
              label: 'left',
            ),
            SectionPart(
              shape: RectangleSection(widthMm: 100, depthMm: 100, leftMm: 500),
              label: 'right',
            ),
          ],
        ),
      );
      expect(p.isConnected, isFalse);
      expect(p.zxMm3, isNull);
      expect(p.zyMm3, isNull);
      expect(p.warns(SectionWarningKind.disconnectedSection), isTrue);
      // The area and the second moments are still right, and still reported.
      expectRel(p.areaMm2, 20000);
      // Two 100 x 100 boxes at x = 50 and x = 550: the centroid is at x = 300,
      // so each box is 250 from it, and Iy = 2(100*100^3/12 + 10000*250^2).
      expectRel(p.iyMm4, 2 * (100 * 100 * 100 * 100 / 12 + 10000 * 250 * 250));
    });

    test('plastic_modulus_beats_the_naive_sum', () {
      // The naive plastic modulus is the one every hand calculation starts
      // with: add A_i |d_i| over the rectangles either side of the axis.
      // For a 400 x 600 rectangle with a 200 hole through its middle, the two
      // half-rectangles give
      //   120000 * 150 + 120000 * 150 = 36,000,000 mm3
      // and that number is wrong, because the hole is not there. The right
      // answer is twice the first moment of the half that exists:
      //   lower half = 400 x 300 = 120,000, centroid 150 from the axis
      //              - the hole's lower semicircle, area pi*100^2/2 = 15707.963,
      //                centroid 4R/(3 pi) = 42.441 mm from the axis
      //   S  = 120000*150 - 15707.963*42.441 = 17,333,333.3
      //   Zx = 2 S = 34,666,666.7 mm3
      final p = SectionProperties.of(
        CompositeSection(
          label: 'rect with a round hole',
          parts: <SectionPart>[
            const SectionPart(
              shape: RectangleSection(widthMm: 400, depthMm: 600),
              label: 'solid',
            ),
            const SectionPart(
              shape: CircleSection(
                diameterMm: 200,
                centerXMm: 200,
                centerYMm: 300,
              ),
              sign: -1,
              label: 'hole',
            ),
          ],
        ),
      );
      const naive = 120000.0 * 150 + 120000.0 * 150;
      final semicircle = math.pi * 100 * 100 / 2;
      final closedForm =
          2 * (120000.0 * 150 - semicircle * (4 * 100 / (3 * math.pi)));
      printOnFailure(
          'bisection=${p.zxMm3} closed form=$closedForm naive=$naive');
      expectRel(p.yPnaMm!, 300, tolerance: 1e-9);
      expectRel(p.zxMm3!, closedForm);
      expectRel(p.zxMm3!, 34666666.667);
      // And the naive number is not close: it is 3.8 % high, which on a plastic
      // check is the difference between a section that passes and one that does
      // not.
      expect((naive - p.zxMm3!).abs() / p.zxMm3!, greaterThan(0.03));
    });

    test('area_above_width_at', () {
      final s = Section(outer: teePolygon, label: 'T');
      expectRel(areaAboveMm2(s, 650), 0, tolerance: 1e-12);
      expectRel(areaAboveMm2(s, 0), 215000);
      expectRel(areaAboveMm2(s, 430), 107500);
      expectRel(widthAtMm(s, 575), 600);
      expectRel(widthAtMm(s, 250), 250);
      expectRel(widthAtMm(s, 650), 0, tolerance: 1e-12);
      // Left of x = 175 the T has only the flange over the web's left edge:
      // 175 mm wide by the flange's 150 mm.
      expectRel(s.areaLeftOfMm2(175), 175 * 150);
    });
  });
}
