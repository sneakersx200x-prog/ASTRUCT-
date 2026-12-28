// The six integrals, the three moves between axes, and the one cut.
//
// Every expected value here is a closed form written out in the comment above
// it, so a reader can check the arithmetic without running anything.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/section/geometry.dart';

void main() {
  group('a polygon integrates to its own closed form', () {
    // A 300 x 600 rectangle with its bottom-left corner at the origin, taken
    // anticlockwise from (0, 0):
    //   A   = 300 * 600            = 180 000 mm2
    //   Qx  = A * 300              = 54 000 000 mm3   (centroid at mid-depth)
    //   Qy  = A * 150              = 27 000 000 mm3
    //   Ixx = 300 * 600^3 / 12 + A * 300^2 = 5.4e9 + 1.62e10 = 2.16e10 mm4
    //   Iyy = 600 * 300^3 / 12 + A * 150^2 = 1.35e9 + 4.05e9 = 5.4e9 mm4
    //   Ixy = A * 150 * 300        = 8.1e9 mm4
    const rect = <Point2>[
      Point2(0, 0),
      Point2(300, 0),
      Point2(300, 600),
      Point2(0, 600),
    ];

    test('area, first moments, second moments and the product', () {
      final m = polygonMoments(rect);
      expect(m.areaMm2, closeTo(180000, 1e-9));
      expect(m.firstAboutXMm3, closeTo(54e6, 1e-6));
      expect(m.firstAboutYMm3, closeTo(27e6, 1e-6));
      expect(m.secondAboutXMm4, closeTo(2.16e10, 1e-2));
      expect(m.secondAboutYMm4, closeTo(5.4e9, 1e-2));
      expect(m.productMm4, closeTo(8.1e9, 1e-2));
      expect(m.centroidXMm, closeTo(150, 1e-12));
      expect(m.centroidYMm, closeTo(300, 1e-12));
    });

    test('winding the other way negates every integral', () {
      final cw = polygonMoments(rect.reversed.toList());
      final ccw = polygonMoments(rect);
      expect(cw.areaMm2, closeTo(-ccw.areaMm2, 1e-6));
      expect(cw.firstAboutXMm3, closeTo(-ccw.firstAboutXMm3, 1e-3));
      expect(cw.secondAboutXMm4, closeTo(-ccw.secondAboutXMm4, 1e-1));
      expect(cw.productMm4, closeTo(-ccw.productMm4, 1e-1));
      expect(signedAreaMm2(rect), closeTo(180000, 1e-9));
      expect(signedAreaMm2(rect.reversed.toList()), closeTo(-180000, 1e-9));
    });

    test('a right triangle about its own base and centroid', () {
      // (0,0), (300,0), (0,600): b = 300, h = 600.
      //   A       = b h / 2 = 90 000 mm2
      //   Ixx     = b h^3 / 12 = 300 * 600^3 / 12 = 5.4e9 mm4 about the base
      //   centroid y = h / 3 = 200
      //   about the centroid: Ixx - A * 200^2 = 5.4e9 - 3.6e9 = 1.8e9 mm4
      final tri = polygonMoments(const <Point2>[
        Point2(0, 0),
        Point2(300, 0),
        Point2(0, 600),
      ]);
      expect(tri.areaMm2, closeTo(90000, 1e-9));
      expect(tri.centroidYMm, closeTo(200, 1e-9));
      expect(tri.centroidXMm, closeTo(100, 1e-9));
      expect(tri.secondAboutXMm4, closeTo(5.4e9, 1e-2));
      expect(tri.aboutCentroid.secondAboutXMm4, closeTo(1.8e9, 1e-2));
    });
  });

  group('moving the axes', () {
    test('to the centroid, and back', () {
      final m = polygonMoments(const <Point2>[
        Point2(0, 0),
        Point2(300, 0),
        Point2(300, 600),
        Point2(0, 600),
      ]);
      final c = m.aboutCentroid;
      // The centroidal second moment is the rectangle's own b h^3 / 12.
      expect(c.secondAboutXMm4, closeTo(300 * 600 * 600 * 600 / 12, 1e-2));
      expect(c.secondAboutYMm4, closeTo(600 * 300 * 300 * 300 / 12, 1e-2));
      expect(c.productMm4, closeTo(0, 1e-3));
      expect(c.firstAboutXMm3, closeTo(0, 1e-6));
      expect(c.firstAboutYMm3, closeTo(0, 1e-6));
    });

    test('the parallel-axis move, one part at a time, equals the whole', () {
      // Two 300 x 300 squares stacked: 0..300 and 300..600.
      //   each: A = 90 000, own Ixx = 300 * 300^3 / 12 = 6.75e8,
      //   centroids at 150 and 450, so the whole is
      //   Ixx = 2 * (6.75e8 + 90 000 * 150^2) = 2 * (6.75e8 + 2.025e9)
      //       = 5.4e9 mm4 about the base of the lower square? No - about y = 0:
      //   the lower square's centroid is 150 from it, the upper's 450.
      //   Ixx(y=0) = 2 * 6.75e8 + 90 000 * 150^2 + 90 000 * 450^2
      //            = 1.35e9 + 2.025e9 + 1.8225e10 = 2.16e10
      final lower = polygonMoments(const <Point2>[
        Point2(0, 0),
        Point2(300, 0),
        Point2(300, 300),
        Point2(0, 300),
      ]);
      final upper = polygonMoments(const <Point2>[
        Point2(0, 300),
        Point2(300, 300),
        Point2(300, 600),
        Point2(0, 600),
      ]);
      final whole = polygonMoments(const <Point2>[
        Point2(0, 0),
        Point2(300, 0),
        Point2(300, 600),
        Point2(0, 600),
      ]);
      final sum = lower + upper;
      expect(sum.areaMm2, closeTo(whole.areaMm2, 1e-6));
      expect(sum.secondAboutXMm4, closeTo(whole.secondAboutXMm4, 1e-1));
      expect(sum.secondAboutXMm4, closeTo(2.16e10, 1e-1));
      expect(sum.productMm4, closeTo(whole.productMm4, 1e-1));
    });

    test('a void subtracts its own six integrals', () {
      // A 300 x 600 rectangle with a 100 x 100 square hole centred in it.
      //   A = 180 000 - 10 000 = 170 000
      //   Ixx about the centroid (y = 300) = 5.4e9 - 100*100^3/12 = 5.4e9 - 8.33e5
      //   (the hole is centred on the centroid, so no parallel-axis term)
      final outer = polygonMoments(const <Point2>[
        Point2(0, 0),
        Point2(300, 0),
        Point2(300, 600),
        Point2(0, 600),
      ]);
      final hole = polygonMoments(const <Point2>[
        Point2(100, 250),
        Point2(200, 250),
        Point2(200, 350),
        Point2(100, 350),
      ]);
      final net = outer - hole;
      expect(net.areaMm2, closeTo(170000, 1e-6));
      expect(
        net.aboutCentroid.secondAboutXMm4,
        closeTo(5.4e9 - 100 * 100 * 100 * 100 / 12, 1e-2),
      );
    });
  });

  group('rotating', () {
    test('the integrals rotate the way the shape does', () {
      // Rotating a 300 x 600 rectangle by 30 degrees and integrating its
      // rotated vertices has to give the same six numbers as rotating the six
      // integrals. The two routes share no arithmetic: one moves points, the
      // other moves moments.
      final points = <Point2>[
        const Point2(0, 0),
        const Point2(300, 0),
        const Point2(300, 600),
        const Point2(0, 600),
      ];
      const angle = 0.5235987755982988; // 30 degrees
      final c = 0.8660254037844387;
      final s = 0.49999999999999994;
      final moved = points
          .map((p) => Point2(p.xMm * c - p.yMm * s, p.xMm * s + p.yMm * c))
          .toList();
      final byPoints = polygonMoments(moved);
      final byMoments = polygonMoments(points).rotated(angle);
      expect(byPoints.areaMm2, closeTo(byMoments.areaMm2, 1e-6));
      expect(byPoints.firstAboutXMm3, closeTo(byMoments.firstAboutXMm3, 1e-3));
      expect(byPoints.firstAboutYMm3, closeTo(byMoments.firstAboutYMm3, 1e-3));
      expect(
        byPoints.secondAboutXMm4,
        closeTo(byMoments.secondAboutXMm4, 1e-1),
      );
      expect(
        byPoints.secondAboutYMm4,
        closeTo(byMoments.secondAboutYMm4, 1e-1),
      );
      expect(byPoints.productMm4, closeTo(byMoments.productMm4, 1e-1));
    });

    test('a quarter turn swaps the two second moments', () {
      // Turning the rectangle 90 degrees about the origin puts its 600 along x,
      // so Ixx and Iyy swap and the product changes sign.
      final points = polygonMoments(const <Point2>[
        Point2(0, 0),
        Point2(300, 0),
        Point2(300, 600),
        Point2(0, 600),
      ]);
      const quarter = 1.5707963267948966;
      final turned = points.rotated(quarter);
      expect(turned.secondAboutXMm4, closeTo(points.secondAboutYMm4, 1e-1));
      expect(turned.secondAboutYMm4, closeTo(points.secondAboutXMm4, 1e-1));
      expect(turned.productMm4, closeTo(-points.productMm4, 1e-1));
    });
  });

  group('the cut above a line', () {
    const rect = <Point2>[
      Point2(0, 0),
      Point2(300, 0),
      Point2(300, 600),
      Point2(0, 600),
    ];

    test('the part above y = 400 is a 300 x 200 strip', () {
      //   A   = 300 * 200 = 60 000 mm2
      //   Qx  = A * 500 = 3e7 mm3
      //   Ixx = 300 * 200^3 / 12 + A * 500^2 = 2e8 + 1.5e10 = 1.52e10 mm4
      final top = polygonMoments(clipAbove(rect, 400));
      expect(top.areaMm2, closeTo(60000, 1e-6));
      expect(top.firstAboutXMm3, closeTo(3e7, 1e-3));
      expect(top.secondAboutXMm4, closeTo(1.52e10, 1e-2));
    });

    test('a cut at the top leaves nothing, and nothing is six zeros', () {
      // A cut exactly on the top edge keeps the edge itself: a polygon of four
      // coincident points and no area. A cut above it keeps nothing at all.
      expect(polygonMoments(clipAbove(rect, 600)).areaMm2, closeTo(0, 1e-9));
      expect(clipAbove(rect, 601), isEmpty);
      final below = clipAbove(rect, 0);
      expect(below.length, 4);
      expect(polygonMoments(below).areaMm2, closeTo(180000, 1e-6));
    });

    test('a cut through the corner of a triangle keeps the right piece', () {
      // (0,0), (300,0), (0,600) cut at y = 300 leaves a triangle of base 150
      // and height 300: A = 22 500, centroid at (50, 400).
      final piece = polygonMoments(
        clipAbove(const <Point2>[
          Point2(0, 0),
          Point2(300, 0),
          Point2(0, 600),
        ], 300),
      );
      expect(piece.areaMm2, closeTo(22500, 1e-6));
      expect(piece.centroidXMm, closeTo(50, 1e-6));
      expect(piece.centroidYMm, closeTo(400, 1e-6));
    });
  });

  group('a circle given as a polygon', () {
    test('converges on pi d^4 / 64 as the sides multiply', () {
      // The exact value for d = 600 is 6.3617251e9 mm4. A 1440-sided polygon
      // is short of it by the sagitta of one side, which is a relative 1e-6.
      final exact = 3.141592653589793 * 600 * 600 * 600 * 600 / 64;
      final coarse = polygonMoments(
        circleOutline(diameterMm: 600, centerXMm: 300, centerYMm: 300),
      );
      expect(coarse.aboutCentroid.secondAboutXMm4 / exact, closeTo(1, 1e-5));
      expect(coarse.areaMm2, closeTo(3.141592653589793 * 300 * 300, 1));
    });
  });
}
