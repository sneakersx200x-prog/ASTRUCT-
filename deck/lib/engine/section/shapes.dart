// The shapes a structural engineer actually draws, each one an area with six
// integrals and an outline.
//
// Two routes to every number, on purpose. A named shape has a closed form built
// from its own rectangles or its own circle formula, and it also has an
// outline - the polygon of its corners - which the same Green's theorem
// integrates. The test file checks the two against each other for every shape,
// so a transposed flange width cannot survive: the closed form and the outline
// would disagree.
//
// Orientation is stated per shape and is not a matter of taste, because a T
// upside down is a different section:
//
//   rectangle      bottom face on y = 0, unless moved
//   circle         centre at the origin, unless moved
//   T              flange at the TOP (the compression flange of a sagging beam)
//   inverted T     flange at the BOTTOM
//   L              vertical leg on the left, horizontal leg at the TOP - the
//                  same L the beam deflection chain already takes from
//                  design/beam/section_properties.dart, so the two agree
//                  number for number and the regression test can say so
//   I              symmetric, top and bottom flanges equal
//   channel        web on the left, both flanges pointing right
//
// The engineer's habit is to measure a section from its top face downwards.
// That is the reinforced-concrete file's language, not this one: here y is up.
// The conversion lives there, in one place, and is tested.
import 'dart:math' as math;

import 'geometry.dart';

/// An area that can be asked for its integrals and its outline.
///
/// [momentsAbove] is the one operation that is not a plain integral of the whole
/// area, and it is the one the cracked-section analysis is built on: the part of
/// the section above a horizontal line, with its own six integrals about the
/// original origin. A composite overrides it, because clipping the outline of a
/// shape made of three pieces is not the same as clipping the three pieces.
abstract class SectionShape {
  const SectionShape();

  /// What this section is called on a report, in the caller's words.
  String get label;

  /// The six integrals of the whole area, about the origin the shape was placed
  /// in.
  RawMoments get moments;

  /// The box the shape occupies.
  Bounds get bounds;

  /// The boundary, as a closed polygon. Curved boundaries are many-sided
  /// polygons here; their areas and inertias are exact through [moments].
  List<Point2> get outline;

  /// The six integrals of the part of the area above y = [yCutMm], still about
  /// the origin. For a void the answer is the void's own part, positive, and the
  /// composite that owns the void subtracts it.
  RawMoments momentsAbove(double yCutMm) {
    final clipped = clipAbove(outline, yCutMm);
    // A cut above the top of the section leaves nothing, and nothing is a set
    // of six zeros - not a polygon, and not an error.
    if (clipped.length < 3) return RawMoments.zero;
    return polygonMoments(clipped);
  }

  /// The area above a horizontal line, mm2 - the function the concrete engine
  /// needs for its equivalent block, and the one the plastic modulus bisects.
  double areaAboveMm2(double yMm) => momentsAbove(yMm).areaMm2;

  /// The width of the section at a horizontal line, mm: the total length of
  /// material the line crosses, voids taken out.
  double widthAtMm(double yMm) => polygonWidthAt(outline, yMm);

  /// The six integrals of the part of the area left of x = [xCutMm], about the
  /// original origin.
  ///
  /// A vertical cut is the horizontal one with the axes swapped, so the plane
  /// is rotated by -90 degrees, the existing clip does the work, and the result
  /// is rotated back. For a circle and a composite the override is exact and
  /// part by part, because a rotated circle is a circle.
  RawMoments momentsLeftOf(double xCutMm) {
    final rotated =
        outline.map((p) => Point2(p.yMm, -p.xMm)).toList(growable: false);
    final clipped = clipAbove(rotated, -xCutMm);
    if (clipped.length < 3) return RawMoments.zero;
    return polygonMoments(clipped).rotated(-math.pi / 2);
  }

  /// Whether the section is one piece. A single outline is; a composite is
  /// asked, because two rectangles a metre apart are a valid area with a
  /// meaningless section modulus.
  bool get isSinglePiece => true;
}

/// The six integrals of an axis-aligned rectangle, in closed form.
RawMoments rectangleMoments({
  required double leftMm,
  required double bottomMm,
  required double widthMm,
  required double depthMm,
}) {
  final a = widthMm * depthMm;
  final cx = leftMm + widthMm / 2;
  final cy = bottomMm + depthMm / 2;
  return RawMoments(
    areaMm2: a,
    firstAboutXMm3: a * cy,
    firstAboutYMm3: a * cx,
    secondAboutXMm4: widthMm * depthMm * depthMm * depthMm / 12 + a * cy * cy,
    secondAboutYMm4: depthMm * widthMm * widthMm * widthMm / 12 + a * cx * cx,
    productMm4: a * cx * cy,
  );
}

List<Point2> rectangleOutline({
  required double leftMm,
  required double bottomMm,
  required double widthMm,
  required double depthMm,
}) =>
    <Point2>[
      Point2(leftMm, bottomMm),
      Point2(leftMm + widthMm, bottomMm),
      Point2(leftMm + widthMm, bottomMm + depthMm),
      Point2(leftMm, bottomMm + depthMm),
    ];

/// A solid rectangle.
class RectangleSection extends SectionShape {
  const RectangleSection({
    required this.widthMm,
    required this.depthMm,
    this.leftMm = 0,
    this.bottomMm = 0,
    this.label = 'rectangle',
  }) : assert(widthMm > 0 && depthMm > 0, 'a rectangle needs two sides');

  final double widthMm, depthMm, leftMm, bottomMm;

  @override
  final String label;

  @override
  RawMoments get moments => rectangleMoments(
        leftMm: leftMm,
        bottomMm: bottomMm,
        widthMm: widthMm,
        depthMm: depthMm,
      );

  @override
  Bounds get bounds => Bounds(
        minXMm: leftMm,
        maxXMm: leftMm + widthMm,
        minYMm: bottomMm,
        maxYMm: bottomMm + depthMm,
      );

  @override
  List<Point2> get outline => rectangleOutline(
        leftMm: leftMm,
        bottomMm: bottomMm,
        widthMm: widthMm,
        depthMm: depthMm,
      );
}

/// A solid circle, exact through pi d^4 / 64.
class CircleSection extends SectionShape {
  const CircleSection({
    required this.diameterMm,
    this.centerXMm = 0,
    this.centerYMm = 0,
    this.label = 'circle',
  }) : assert(diameterMm > 0, 'a circle needs a diameter');

  final double diameterMm, centerXMm, centerYMm;

  @override
  final String label;

  double get radiusMm => diameterMm / 2;

  @override
  RawMoments get moments {
    final r = radiusMm;
    final a = math.pi * r * r;
    final i0 = math.pi * r * r * r * r / 4;
    return RawMoments(
      areaMm2: a,
      firstAboutXMm3: a * centerYMm,
      firstAboutYMm3: a * centerXMm,
      secondAboutXMm4: i0 + a * centerYMm * centerYMm,
      secondAboutYMm4: i0 + a * centerXMm * centerXMm,
      productMm4: a * centerXMm * centerYMm,
    );
  }

  @override
  Bounds get bounds => Bounds(
        minXMm: centerXMm - radiusMm,
        maxXMm: centerXMm + radiusMm,
        minYMm: centerYMm - radiusMm,
        maxYMm: centerYMm + radiusMm,
      );

  @override
  List<Point2> get outline => circleOutline(
        diameterMm: diameterMm,
        centerXMm: centerXMm,
        centerYMm: centerYMm,
      );

  /// The segment above a line, in closed form: no polygon, at any size.
  ///
  /// With h the line's height above the centre and theta0 = asin(h / R):
  ///   A   = R^2 (pi/2 - theta0) - h sqrt(R^2 - h^2)
  ///   Qx  = (2/3) (R^2 - h^2)^(3/2)            about the centre line
  ///   Ixx = (R^4/4) (pi/2 - theta0 + sin(4 theta0)/4)
  ///   Iyy = (2/3) (3 pi R^4/16 - F(h)),
  ///         F(y) = (y/8)(5R^2 - 2y^2) sqrt(R^2 - y^2) + (3R^4/8) asin(y/R)
  /// and the product is zero about the centre because the segment is symmetric
  /// in x. At h = 0 these are the half circle's own numbers, which is the check
  /// the test makes.
  @override
  RawMoments momentsAbove(double yCutMm) => circleSegmentAbove(
        radiusMm: radiusMm,
        centerXMm: centerXMm,
        centerYMm: centerYMm,
        yCutMm: yCutMm,
      );

  @override
  double widthAtMm(double yMm) {
    final dy = yMm - centerYMm;
    final r = radiusMm;
    if (dy.abs() >= r) return 0;
    return 2 * math.sqrt(r * r - dy * dy);
  }

  @override
  RawMoments momentsLeftOf(double xCutMm) => circleSegmentAbove(
        radiusMm: radiusMm,
        centerXMm: centerYMm,
        centerYMm: -centerXMm,
        yCutMm: -xCutMm,
      ).rotated(-math.pi / 2);
}

/// The six integrals of the part of a circle above a horizontal line.
RawMoments circleSegmentAbove({
  required double radiusMm,
  required double centerXMm,
  required double centerYMm,
  required double yCutMm,
}) {
  final r = radiusMm;
  final h = (yCutMm - centerYMm).clamp(-r, r).toDouble();
  if (h >= r) return RawMoments.zero;
  final theta0 = math.asin(h / r);
  final root = math.sqrt(math.max(0.0, r * r - h * h));
  final area = r * r * (math.pi / 2 - theta0) - h * root;
  final qxLocal = (2.0 / 3.0) * root * root * root;
  final ixxLocal =
      (r * r * r * r / 4) * (math.pi / 2 - theta0 + math.sin(4 * theta0) / 4);
  double f(double y) =>
      (y / 8) *
          (5 * r * r - 2 * y * y) *
          math.sqrt(math.max(0, r * r - y * y)) +
      (3 * r * r * r * r / 8) * math.asin((y / r).clamp(-1.0, 1.0));
  final iyyLocal = (2.0 / 3.0) * (3 * math.pi * r * r * r * r / 16 - f(h));
  return RawMoments(
    areaMm2: area,
    firstAboutXMm3: qxLocal + centerYMm * area,
    firstAboutYMm3: centerXMm * area,
    secondAboutXMm4:
        ixxLocal + 2 * centerYMm * qxLocal + centerYMm * centerYMm * area,
    secondAboutYMm4: iyyLocal + centerXMm * centerXMm * area,
    productMm4: centerXMm * qxLocal + centerXMm * centerYMm * area,
  );
}

/// A pipe: a circle with a concentric circle taken out of it.
class HollowCircleSection extends SectionShape {
  const HollowCircleSection({
    required this.outerDiameterMm,
    required this.innerDiameterMm,
    this.centerXMm = 0,
    this.centerYMm = 0,
    this.label = 'hollow circle',
  }) : assert(
          outerDiameterMm > innerDiameterMm && innerDiameterMm >= 0,
          'the bore has to be smaller than the outside',
        );

  final double outerDiameterMm, innerDiameterMm, centerXMm, centerYMm;

  @override
  final String label;

  @override
  RawMoments get moments {
    final outer = CircleSection(
      diameterMm: outerDiameterMm,
      centerXMm: centerXMm,
      centerYMm: centerYMm,
    ).moments;
    if (innerDiameterMm == 0) return outer;
    return outer -
        CircleSection(
          diameterMm: innerDiameterMm,
          centerXMm: centerXMm,
          centerYMm: centerYMm,
        ).moments;
  }

  @override
  Bounds get bounds => CircleSection(
        diameterMm: outerDiameterMm,
        centerXMm: centerXMm,
        centerYMm: centerYMm,
      ).bounds;

  @override
  List<Point2> get outline => circleOutline(
        diameterMm: outerDiameterMm,
        centerXMm: centerXMm,
        centerYMm: centerYMm,
      );

  @override
  RawMoments momentsLeftOf(double xCutMm) =>
      CircleSection(
        diameterMm: outerDiameterMm,
        centerXMm: centerXMm,
        centerYMm: centerYMm,
      ).momentsLeftOf(xCutMm) -
      (innerDiameterMm == 0
          ? RawMoments.zero
          : CircleSection(
              diameterMm: innerDiameterMm,
              centerXMm: centerXMm,
              centerYMm: centerYMm,
            ).momentsLeftOf(xCutMm));

  @override
  double widthAtMm(double yMm) =>
      CircleSection(
        diameterMm: outerDiameterMm,
        centerXMm: centerXMm,
        centerYMm: centerYMm,
      ).widthAtMm(yMm) -
      (innerDiameterMm == 0
          ? 0
          : CircleSection(
              diameterMm: innerDiameterMm,
              centerXMm: centerXMm,
              centerYMm: centerYMm,
            ).widthAtMm(yMm));

  @override
  RawMoments momentsAbove(double yCutMm) {
    final outer = CircleSection(
      diameterMm: outerDiameterMm,
      centerXMm: centerXMm,
      centerYMm: centerYMm,
    ).momentsAbove(yCutMm);
    if (innerDiameterMm == 0) return outer;
    return outer -
        CircleSection(
          diameterMm: innerDiameterMm,
          centerXMm: centerXMm,
          centerYMm: centerYMm,
        ).momentsAbove(yCutMm);
  }
}

/// A T: a flange at the top on a web below it, the web centred under the
/// flange, with the bottom face on y = 0.
class TSection extends SectionShape {
  const TSection({
    required this.flangeWidthMm,
    required this.flangeThicknessMm,
    required this.overallDepthMm,
    required this.webWidthMm,
    this.label = 'T',
  }) : assert(
          overallDepthMm > flangeThicknessMm,
          'the web needs a depth of its own',
        );

  final double flangeWidthMm, flangeThicknessMm, overallDepthMm, webWidthMm;

  @override
  final String label;

  double get webDepthMm => overallDepthMm - flangeThicknessMm;

  @override
  RawMoments get moments =>
      rectangleMoments(
        leftMm: (flangeWidthMm - webWidthMm) / 2,
        bottomMm: 0,
        widthMm: webWidthMm,
        depthMm: webDepthMm,
      ) +
      rectangleMoments(
        leftMm: 0,
        bottomMm: webDepthMm,
        widthMm: flangeWidthMm,
        depthMm: flangeThicknessMm,
      );

  @override
  Bounds get bounds => Bounds(
        minXMm: 0,
        maxXMm: flangeWidthMm,
        minYMm: 0,
        maxYMm: overallDepthMm,
      );

  @override
  List<Point2> get outline {
    final x0 = (flangeWidthMm - webWidthMm) / 2;
    final x1 = x0 + webWidthMm;
    return <Point2>[
      Point2(x0, 0),
      Point2(x1, 0),
      Point2(x1, webDepthMm),
      Point2(flangeWidthMm, webDepthMm),
      Point2(flangeWidthMm, overallDepthMm),
      Point2(0, overallDepthMm),
      Point2(0, webDepthMm),
      Point2(x0, webDepthMm),
    ];
  }
}

/// An inverted T: the flange at the bottom, the web standing on it. The shape
/// of a precast rib, and the reason the flange face is not assumed to be the
/// top of anything in this file.
class InvertedTSection extends SectionShape {
  const InvertedTSection({
    required this.flangeWidthMm,
    required this.flangeThicknessMm,
    required this.overallDepthMm,
    required this.webWidthMm,
    this.label = 'inverted T',
  }) : assert(
          overallDepthMm > flangeThicknessMm,
          'the web needs a depth of its own',
        );

  final double flangeWidthMm, flangeThicknessMm, overallDepthMm, webWidthMm;

  @override
  final String label;

  double get webDepthMm => overallDepthMm - flangeThicknessMm;

  @override
  RawMoments get moments =>
      rectangleMoments(
        leftMm: 0,
        bottomMm: 0,
        widthMm: flangeWidthMm,
        depthMm: flangeThicknessMm,
      ) +
      rectangleMoments(
        leftMm: (flangeWidthMm - webWidthMm) / 2,
        bottomMm: flangeThicknessMm,
        widthMm: webWidthMm,
        depthMm: webDepthMm,
      );

  @override
  Bounds get bounds => Bounds(
        minXMm: 0,
        maxXMm: flangeWidthMm,
        minYMm: 0,
        maxYMm: overallDepthMm,
      );

  @override
  List<Point2> get outline {
    final x0 = (flangeWidthMm - webWidthMm) / 2;
    final x1 = x0 + webWidthMm;
    return <Point2>[
      Point2(0, 0),
      Point2(flangeWidthMm, 0),
      Point2(flangeWidthMm, flangeThicknessMm),
      Point2(x1, flangeThicknessMm),
      Point2(x1, overallDepthMm),
      Point2(x0, overallDepthMm),
      Point2(x0, flangeThicknessMm),
      Point2(0, flangeThicknessMm),
    ];
  }
}

/// An L: the vertical leg on the left, the horizontal leg at the top, the
/// corner counted once.
class LSection extends SectionShape {
  const LSection({
    required this.verticalDepthMm,
    required this.horizontalWidthMm,
    required this.verticalThicknessMm,
    required this.horizontalThicknessMm,
    this.horizontalLegAtBottom = false,
    this.label = 'L',
  }) : assert(
          horizontalWidthMm > verticalThicknessMm &&
              verticalDepthMm > horizontalThicknessMm,
          'each leg has to reach past the other',
        );

  final double verticalDepthMm, horizontalWidthMm;
  final double verticalThicknessMm, horizontalThicknessMm;

  /// Which way the horizontal leg points. The default - at the top - is the L
  /// the beam deflection chain already takes from
  /// design/beam/section_properties.dart, so the two agree number for number
  /// and the regression test can say so. A foot at the bottom is the same
  /// section mirrored, and it is a different set of numbers: the centroid moves
  /// and the product of inertia changes sign.
  final bool horizontalLegAtBottom;

  @override
  final String label;

  /// The bottom of the horizontal leg: 0 for a foot, the top face for an L
  /// hanging from its horizontal arm.
  double get horizontalLegBottomMm =>
      horizontalLegAtBottom ? 0 : verticalDepthMm - horizontalThicknessMm;

  @override
  RawMoments get moments =>
      rectangleMoments(
        leftMm: 0,
        bottomMm: 0,
        widthMm: verticalThicknessMm,
        depthMm: verticalDepthMm,
      ) +
      rectangleMoments(
        leftMm: verticalThicknessMm,
        bottomMm: horizontalLegBottomMm,
        widthMm: horizontalWidthMm - verticalThicknessMm,
        depthMm: horizontalThicknessMm,
      );

  @override
  Bounds get bounds => Bounds(
        minXMm: 0,
        maxXMm: horizontalWidthMm,
        minYMm: 0,
        maxYMm: verticalDepthMm,
      );

  @override
  List<Point2> get outline => horizontalLegAtBottom
      ? <Point2>[
          Point2(0, 0),
          Point2(horizontalWidthMm, 0),
          Point2(horizontalWidthMm, horizontalThicknessMm),
          Point2(verticalThicknessMm, horizontalThicknessMm),
          Point2(verticalThicknessMm, verticalDepthMm),
          Point2(0, verticalDepthMm),
        ]
      : <Point2>[
          Point2(0, 0),
          Point2(verticalThicknessMm, 0),
          Point2(verticalThicknessMm, verticalDepthMm - horizontalThicknessMm),
          Point2(horizontalWidthMm, verticalDepthMm - horizontalThicknessMm),
          Point2(horizontalWidthMm, verticalDepthMm),
          Point2(0, verticalDepthMm),
        ];
}

/// An I or an H: two equal flanges on a central web.
class ISection extends SectionShape {
  const ISection({
    required this.overallDepthMm,
    required this.flangeWidthMm,
    required this.flangeThicknessMm,
    required this.webThicknessMm,
    this.label = 'I',
  }) : assert(
          2 * flangeThicknessMm < overallDepthMm,
          'the web has to show between the flanges',
        );

  final double overallDepthMm, flangeWidthMm;
  final double flangeThicknessMm, webThicknessMm;

  @override
  final String label;

  @override
  RawMoments get moments {
    final webLeft = (flangeWidthMm - webThicknessMm) / 2;
    final webDepth = overallDepthMm - 2 * flangeThicknessMm;
    return rectangleMoments(
          leftMm: 0,
          bottomMm: 0,
          widthMm: flangeWidthMm,
          depthMm: flangeThicknessMm,
        ) +
        rectangleMoments(
          leftMm: webLeft,
          bottomMm: flangeThicknessMm,
          widthMm: webThicknessMm,
          depthMm: webDepth,
        ) +
        rectangleMoments(
          leftMm: 0,
          bottomMm: overallDepthMm - flangeThicknessMm,
          widthMm: flangeWidthMm,
          depthMm: flangeThicknessMm,
        );
  }

  @override
  Bounds get bounds => Bounds(
        minXMm: 0,
        maxXMm: flangeWidthMm,
        minYMm: 0,
        maxYMm: overallDepthMm,
      );

  @override
  List<Point2> get outline {
    final x0 = (flangeWidthMm - webThicknessMm) / 2;
    final x1 = x0 + webThicknessMm;
    final y1 = overallDepthMm - flangeThicknessMm;
    return <Point2>[
      Point2(0, 0),
      Point2(flangeWidthMm, 0),
      Point2(flangeWidthMm, flangeThicknessMm),
      Point2(x1, flangeThicknessMm),
      Point2(x1, y1),
      Point2(flangeWidthMm, y1),
      Point2(flangeWidthMm, overallDepthMm),
      Point2(0, overallDepthMm),
      Point2(0, y1),
      Point2(x0, y1),
      Point2(x0, flangeThicknessMm),
      Point2(0, flangeThicknessMm),
    ];
  }
}

/// A channel: the web on the left, both flanges pointing right.
class ChannelSection extends SectionShape {
  const ChannelSection({
    required this.overallDepthMm,
    required this.flangeWidthMm,
    required this.flangeThicknessMm,
    required this.webThicknessMm,
    this.label = 'channel',
  }) : assert(
          2 * flangeThicknessMm < overallDepthMm,
          'the web has to show between the flanges',
        );

  final double overallDepthMm, flangeWidthMm;
  final double flangeThicknessMm, webThicknessMm;

  @override
  final String label;

  @override
  RawMoments get moments {
    // The web is the full depth; the two flanges are the parts beside it, and
    // the depth between them is the web's own, already counted by the first
    // rectangle.
    return rectangleMoments(
          leftMm: 0,
          bottomMm: 0,
          widthMm: webThicknessMm,
          depthMm: overallDepthMm,
        ) +
        rectangleMoments(
          leftMm: webThicknessMm,
          bottomMm: 0,
          widthMm: flangeWidthMm - webThicknessMm,
          depthMm: flangeThicknessMm,
        ) +
        rectangleMoments(
          leftMm: webThicknessMm,
          bottomMm: overallDepthMm - flangeThicknessMm,
          widthMm: flangeWidthMm - webThicknessMm,
          depthMm: flangeThicknessMm,
        );
  }

  @override
  Bounds get bounds => Bounds(
        minXMm: 0,
        maxXMm: flangeWidthMm,
        minYMm: 0,
        maxYMm: overallDepthMm,
      );

  @override
  List<Point2> get outline {
    final y1 = overallDepthMm - flangeThicknessMm;
    return <Point2>[
      Point2(0, 0),
      Point2(flangeWidthMm, 0),
      Point2(flangeWidthMm, flangeThicknessMm),
      Point2(webThicknessMm, flangeThicknessMm),
      Point2(webThicknessMm, y1),
      Point2(flangeWidthMm, y1),
      Point2(flangeWidthMm, overallDepthMm),
      Point2(0, overallDepthMm),
    ];
  }
}

/// Any polygon at all, given by its corners.
class PolygonSection extends SectionShape {
  PolygonSection(List<Point2> points, {this.label = 'polygon'})
      : _points = List<Point2>.unmodifiable(points) {
    if (points.length < 3) {
      throw ArgumentError.value(
        points.length,
        'points',
        'a polygon needs at least three points',
      );
    }
    if (signedAreaMm2(points).abs() < 1e-9) {
      throw ArgumentError('$label: the vertices enclose no area');
    }
  }

  final List<Point2> _points;

  @override
  final String label;

  /// The same polygon turned counter-clockwise by [angleRad] about the origin:
  /// the shape moves, the axes stay. This is what the rotation check rotates.
  PolygonSection rotated(double angleRad) {
    final c = math.cos(angleRad);
    final s = math.sin(angleRad);
    return PolygonSection(
      _points
          .map((p) => Point2(p.xMm * c - p.yMm * s, p.xMm * s + p.yMm * c))
          .toList(growable: false),
      label: '$label rotated',
    );
  }

  @override
  RawMoments get moments => polygonMoments(_points);

  @override
  Bounds get bounds => boundsOfPolygon(_points);

  @override
  List<Point2> get outline => _points;
}

/// One named piece of a composite section: a positive area, or a void.
class SectionPart {
  const SectionPart({required this.shape, this.sign = 1, this.label = ''})
      : assert(sign == 1 || sign == -1, 'a part is added or taken away');

  final SectionShape shape;

  /// +1 adds the part, -1 takes it away.
  final int sign;

  final String label;
}

/// A section built from named pieces: a rectangle plus an I plus a void, each
/// one still its own shape with its own numbers.
///
/// A void is a part with sign -1, and it has to sit wholly inside the solid -
/// there is no half-hole in a section, and a part hanging over the edge would be
/// counted out of an area that never had it.
class CompositeSection extends SectionShape {
  CompositeSection({required this.parts, this.label = 'composite'})
      : assert(parts.isNotEmpty, 'a composite needs at least one part') {
    if (!parts.any((p) => p.sign == 1)) {
      throw ArgumentError('$label: a composite of only voids is not a section');
    }
    if (moments.areaMm2 <= 0) {
      throw ArgumentError('$label: the parts leave no area');
    }
  }

  final List<SectionPart> parts;

  @override
  final String label;

  @override
  RawMoments get moments => parts.fold(
        RawMoments.zero,
        (acc, p) => acc + p.shape.moments.scaled(p.sign.toDouble()),
      );

  @override
  Bounds get bounds {
    final solids = parts.where((p) => p.sign == 1).toList(growable: false);
    var box = solids.first.shape.bounds;
    for (final p in solids.skip(1)) {
      final b = p.shape.bounds;
      box = Bounds(
        minXMm: b.minXMm < box.minXMm ? b.minXMm : box.minXMm,
        maxXMm: b.maxXMm > box.maxXMm ? b.maxXMm : box.maxXMm,
        minYMm: b.minYMm < box.minYMm ? b.minYMm : box.minYMm,
        maxYMm: b.maxYMm > box.maxYMm ? b.maxYMm : box.maxYMm,
      );
    }
    return box;
  }

  /// The outline of the first solid part. A composite is drawn part by part;
  /// the outline exists so a composite is still a [SectionShape], and the cut
  /// below is done part by part instead of on this.
  @override
  List<Point2> get outline =>
      parts.firstWhere((p) => p.sign == 1).shape.outline;

  @override
  RawMoments momentsAbove(double yCutMm) => parts.fold(
        RawMoments.zero,
        (acc, p) =>
            acc + p.shape.momentsAbove(yCutMm).scaled(p.sign.toDouble()),
      );

  @override
  RawMoments momentsLeftOf(double xCutMm) => parts.fold(
        RawMoments.zero,
        (acc, p) =>
            acc + p.shape.momentsLeftOf(xCutMm).scaled(p.sign.toDouble()),
      );

  @override
  double widthAtMm(double yMm) =>
      parts.fold(0.0, (acc, p) => acc + p.sign * p.shape.widthAtMm(yMm));

  /// One piece when every solid part touches every other, directly or through
  /// a third. Two boxes that do not overlap are not connected; boxes that do
  /// are checked by their outlines, and by whether one holds the other.
  @override
  bool get isSinglePiece {
    final solids = parts.where((p) => p.sign == 1).toList(growable: false);
    if (solids.length <= 1) return true;
    final reached = <int>{0};
    final frontier = <int>[0];
    while (frontier.isNotEmpty) {
      final i = frontier.removeLast();
      for (var j = 0; j < solids.length; j++) {
        if (reached.contains(j)) continue;
        if (_touching(solids[i].shape, solids[j].shape)) {
          reached.add(j);
          frontier.add(j);
        }
      }
    }
    return reached.length == solids.length;
  }
}

/// Whether two shapes touch: their boxes overlap and their outlines meet, or
/// one is inside the other.
bool _touching(SectionShape a, SectionShape b) {
  final ba = a.bounds;
  final bb = b.bounds;
  const slack = 1e-9;
  if (ba.maxXMm < bb.minXMm - slack || bb.maxXMm < ba.minXMm - slack) {
    return false;
  }
  if (ba.maxYMm < bb.minYMm - slack || bb.maxYMm < ba.minYMm - slack) {
    return false;
  }
  final pa = a.outline;
  final pb = b.outline;
  for (var i = 0; i < pa.length; i++) {
    for (var j = 0; j < pb.length; j++) {
      if (segmentsIntersect(
        pa[i],
        pa[(i + 1) % pa.length],
        pb[j],
        pb[(j + 1) % pb.length],
      )) {
        return true;
      }
    }
  }
  if (pointInPolygon(pa, pb.first)) return true;
  if (pointInPolygon(pb, pa.first)) return true;
  return false;
}

/// A rectangle with a hole through it, as the two parts it is.
CompositeSection rectangleWithHole({
  required RectangleSection outer,
  required SectionShape hole,
  String label = 'rectangle with a void',
}) =>
    CompositeSection(
      label: label,
      parts: <SectionPart>[
        SectionPart(shape: outer, label: 'solid'),
        SectionPart(shape: hole, sign: -1, label: 'void'),
      ],
    );
