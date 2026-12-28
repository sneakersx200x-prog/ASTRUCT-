// The arithmetic every section shares: the six integrals a plane area is made
// of, and the three moves between axes - a shift of origin, a rotation, and the
// move to the centroid.
//
// Convention, the only one in this directory: x to the right, y upward,
// right-handed, millimetres everywhere. A shape is placed where it is drawn, so
// a rectangle standing on y = 0 has its bottom face there and its depth is a y.
//
// The reinforced-concrete files speak the engineer's language instead - an
// effective depth d measured DOWN from the compression face - and convert to
// this one in two places, both in rc_section.dart and both tested. The
// conversion is the only place a sign can be lost, so it is done twice and
// nowhere else.
//
// Every moment here is the closed-form boundary integral of Green's theorem,
// not a sum of strips. A polygon is exact to the last bit of a double, whatever
// its shape; a circle is exact through its own formula in shapes.dart, and is
// carried here as a many-sided polygon only where a boundary has to be cut.
//
// Units: lengths in mm, areas mm2, first moments mm3, second moments mm4.
// Nothing here takes a code number: a second moment of area is arithmetic, and
// the only code figures near it are the stress limits that use it, which live
// in the reinforced-concrete files and are cited there.
import 'dart:math' as math;

/// A point in the section's own plane, millimetres.
class Point2 {
  const Point2(this.xMm, this.yMm);

  final double xMm;
  final double yMm;

  @override
  String toString() => '(${xMm.toStringAsFixed(3)}, ${yMm.toStringAsFixed(3)})';
}

/// The smallest box a shape fits in, in the same axes the shape is drawn in.
class Bounds {
  const Bounds({
    required this.minXMm,
    required this.maxXMm,
    required this.minYMm,
    required this.maxYMm,
  });

  final double minXMm, maxXMm, minYMm, maxYMm;

  double get widthMm => maxXMm - minXMm;
  double get depthMm => maxYMm - minYMm;
}

/// The six integrals a plane area is made of, taken about the axes through the
/// origin of the coordinates the shape was given in.
///
/// Two of them are first moments and four are second: [firstAboutXMm3] is the
/// integral of y, [firstAboutYMm3] the integral of x, [secondAboutXMm4] the
/// integral of y squared (the usual I about the x axis), [productMm4] the
/// integral of x times y.
///
/// They are carried as a set because a section is assembled from parts: two
/// parts add by adding all six, a void subtracts all six, and only then is the
/// result moved to the centroid. Adding inertias about the centroid of each
/// part is the classic way to get a composite section wrong.
class RawMoments {
  const RawMoments({
    required this.areaMm2,
    required this.firstAboutXMm3,
    required this.firstAboutYMm3,
    required this.secondAboutXMm4,
    required this.secondAboutYMm4,
    required this.productMm4,
  });

  /// Nothing at all: the identity for [operator +].
  static const RawMoments zero = RawMoments(
    areaMm2: 0,
    firstAboutXMm3: 0,
    firstAboutYMm3: 0,
    secondAboutXMm4: 0,
    secondAboutYMm4: 0,
    productMm4: 0,
  );

  final double areaMm2;

  /// The integral of y over the area: the first moment about the x axis.
  final double firstAboutXMm3;

  /// The integral of x over the area: the first moment about the y axis.
  final double firstAboutYMm3;

  /// The integral of y squared: the second moment about the x axis.
  final double secondAboutXMm4;

  /// The integral of x squared: the second moment about the y axis.
  final double secondAboutYMm4;

  /// The integral of x times y: the product of inertia about the two axes.
  final double productMm4;

  RawMoments operator +(RawMoments other) => RawMoments(
        areaMm2: areaMm2 + other.areaMm2,
        firstAboutXMm3: firstAboutXMm3 + other.firstAboutXMm3,
        firstAboutYMm3: firstAboutYMm3 + other.firstAboutYMm3,
        secondAboutXMm4: secondAboutXMm4 + other.secondAboutXMm4,
        secondAboutYMm4: secondAboutYMm4 + other.secondAboutYMm4,
        productMm4: productMm4 + other.productMm4,
      );

  RawMoments operator -(RawMoments other) => this + other.scaled(-1);

  /// A multiple of the set: -1 turns a shape into a void, and that is the only
  /// use it has here.
  RawMoments scaled(double k) => RawMoments(
        areaMm2: areaMm2 * k,
        firstAboutXMm3: firstAboutXMm3 * k,
        firstAboutYMm3: firstAboutYMm3 * k,
        secondAboutXMm4: secondAboutXMm4 * k,
        secondAboutYMm4: secondAboutYMm4 * k,
        productMm4: productMm4 * k,
      );

  /// The same area, with the origin of the coordinates moved to
  /// ([x0Mm], [y0Mm]): the parallel-axis move, done once for all six integrals
  /// instead of once per part.
  RawMoments about(double x0Mm, double y0Mm) {
    final a = areaMm2;
    final qx = firstAboutXMm3 - y0Mm * a;
    final qy = firstAboutYMm3 - x0Mm * a;
    final ixx = secondAboutXMm4 - 2 * y0Mm * firstAboutXMm3 + y0Mm * y0Mm * a;
    final iyy = secondAboutYMm4 - 2 * x0Mm * firstAboutYMm3 + x0Mm * x0Mm * a;
    final ixy = productMm4 -
        x0Mm * firstAboutXMm3 -
        y0Mm * firstAboutYMm3 +
        x0Mm * y0Mm * a;
    return RawMoments(
      areaMm2: a,
      firstAboutXMm3: qx,
      firstAboutYMm3: qy,
      secondAboutXMm4: ixx,
      secondAboutYMm4: iyy,
      productMm4: ixy,
    );
  }

  /// The same area seen from axes rotated by [angleRad] counter-clockwise: the
  /// shape turns, the axes stay. This is what a rotation-invariance check on
  /// the principal moments is made of.
  RawMoments rotated(double angleRad) {
    final c = math.cos(angleRad);
    final s = math.sin(angleRad);
    final cc = c * c;
    final ss = s * s;
    final cs = c * s;
    // x' = x cos - y sin, y' = x sin + y cos.
    return RawMoments(
      areaMm2: areaMm2,
      firstAboutXMm3: firstAboutYMm3 * s + firstAboutXMm3 * c,
      firstAboutYMm3: firstAboutYMm3 * c - firstAboutXMm3 * s,
      secondAboutXMm4:
          secondAboutYMm4 * ss + 2 * productMm4 * cs + secondAboutXMm4 * cc,
      secondAboutYMm4:
          secondAboutXMm4 * ss - 2 * productMm4 * cs + secondAboutYMm4 * cc,
      // x'y' = (x c - y s)(x s + y c) = c s (x^2 - y^2) + (c^2 - s^2) x y, and
      // the integral of x^2 is the moment about the Y axis, not the X one.
      // Swapping those two is a sign error that only shows on a shape whose
      // principal axes are not the coordinate axes, which is why the rotation
      // test turns a shape that is not a square.
      productMm4:
          productMm4 * (cc - ss) + (secondAboutYMm4 - secondAboutXMm4) * cs,
    );
  }

  /// The origin of the coordinates, moved so that it sits at the centroid.
  RawMoments get aboutCentroid {
    if (areaMm2 == 0) return this;
    return about(firstAboutYMm3 / areaMm2, firstAboutXMm3 / areaMm2);
  }

  /// Where the centroid is, in the coordinates the shape was given in.
  double get centroidXMm =>
      areaMm2 == 0 ? double.nan : firstAboutYMm3 / areaMm2;
  double get centroidYMm =>
      areaMm2 == 0 ? double.nan : firstAboutXMm3 / areaMm2;
}

/// The six integrals of a polygon, by Green's theorem over its boundary.
///
/// Exact for any simple polygon, whatever its shape and however many sides. The
/// vertices may be given clockwise or anticlockwise: clockwise gives the same
/// magnitudes with every integral negated, and [signedAreaMm2] is how a caller
/// tells which it got.
///
/// A hole is a second polygon wound the other way, which is what
/// [RawMoments.operator -] does explicitly instead - the signed convention here
/// is kept for the check, not relied on for subtraction.
RawMoments polygonMoments(List<Point2> points) {
  if (points.length < 3) {
    throw ArgumentError.value(
      points.length,
      'points',
      'a polygon needs at least three points',
    );
  }
  var a = 0.0;
  var qx = 0.0;
  var qy = 0.0;
  var ixx = 0.0;
  var iyy = 0.0;
  var ixy = 0.0;
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final q = points[(i + 1) % points.length];
    final cross = p.xMm * q.yMm - q.xMm * p.yMm;
    a += cross;
    qx += (p.yMm + q.yMm) * cross;
    qy += (p.xMm + q.xMm) * cross;
    ixx += (p.yMm * p.yMm + p.yMm * q.yMm + q.yMm * q.yMm) * cross;
    iyy += (p.xMm * p.xMm + p.xMm * q.xMm + q.xMm * q.xMm) * cross;
    ixy +=
        (p.xMm * q.yMm + q.xMm * p.yMm + 2 * (p.xMm * p.yMm + q.xMm * q.yMm)) *
            cross;
  }
  return RawMoments(
    areaMm2: a / 2,
    firstAboutXMm3: qx / 6,
    firstAboutYMm3: qy / 6,
    secondAboutXMm4: ixx / 12,
    secondAboutYMm4: iyy / 12,
    productMm4: ixy / 24,
  );
}

/// Twice the area with its sign: positive for anticlockwise vertices, negative
/// for clockwise. The sign is the only thing that says which way a polygon was
/// wound, and a self-intersecting one has no honest answer here.
double signedAreaMm2(List<Point2> points) {
  var a = 0.0;
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final q = points[(i + 1) % points.length];
    a += p.xMm * q.yMm - q.xMm * p.yMm;
  }
  return a / 2;
}

/// The box a polygon fits in.
Bounds boundsOfPolygon(List<Point2> points) {
  if (points.isEmpty) {
    throw ArgumentError.value(points, 'points', 'no points, no bounds');
  }
  var minX = points.first.xMm;
  var maxX = minX;
  var minY = points.first.yMm;
  var maxY = minY;
  for (final p in points.skip(1)) {
    if (p.xMm < minX) minX = p.xMm;
    if (p.xMm > maxX) maxX = p.xMm;
    if (p.yMm < minY) minY = p.yMm;
    if (p.yMm > maxY) maxY = p.yMm;
  }
  return Bounds(minXMm: minX, maxXMm: maxX, minYMm: minY, maxYMm: maxY);
}

/// The part of a polygon above the horizontal line y = [yCutMm].
///
/// This is the one cut the cracked-section analysis needs: the concrete in
/// compression above a neutral axis is the outline above a horizontal line, and
/// its area, its first moment about that line and its second moment about it
/// are the whole of the cracked stiffness.
///
/// Sutherland-Hodgman against a single half-plane, which is exact for a convex
/// outline and correct-but-approximate for a concave one only in the sense that
/// a concave outline can be cut into more than one piece by one line: the
/// pieces are returned joined along the cut, which is what the integrals want
/// and is not what a drawing wants.
List<Point2> clipAbove(List<Point2> points, double yCutMm) {
  if (points.isEmpty) return const <Point2>[];
  final out = <Point2>[];
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final q = points[(i + 1) % points.length];
    final pIn = p.yMm >= yCutMm;
    final qIn = q.yMm >= yCutMm;
    if (pIn) out.add(p);
    if (pIn != qIn) {
      final t = (yCutMm - p.yMm) / (q.yMm - p.yMm);
      out.add(Point2(p.xMm + (q.xMm - p.xMm) * t, yCutMm));
    }
  }
  return out;
}

/// A regular polygon standing in for a circle: [sides] vertices, first one at
/// [startRad].
///
/// Used where a curved boundary has to be cut by a straight line and no closed
/// form exists - the cracked neutral axis of a circular section. The error is
/// the sagitta of one side, R (1 - cos(pi/sides)), which at the default 1440
/// sides is 2.4e-6 of the radius: 0.0007 mm on a 300 mm radius. Everywhere else
/// a circle is its own formula, exact.
List<Point2> circleOutline({
  required double diameterMm,
  double centerXMm = 0,
  double centerYMm = 0,
  int sides = 1440,
  double startRad = 0,
}) {
  if (sides < 8) {
    throw ArgumentError.value(sides, 'sides', 'at least eight sides');
  }
  final r = diameterMm / 2;
  return List<Point2>.generate(sides, (i) {
    final t = startRad + 2 * math.pi * i / sides;
    return Point2(centerXMm + r * math.cos(t), centerYMm + r * math.sin(t));
  }, growable: false);
}

/// The width of a polygon at a horizontal line, mm: the sum of the x-extents
/// the line crosses.
///
/// The half-open rule `p.y <= y < q.y` is what keeps a vertex exactly on the
/// line from counting twice and turning a width of 250 into 500. A horizontal
/// edge lying on the line is not a crossing; the line is the boundary there and
/// the section is on one side of it.
double polygonWidthAt(List<Point2> points, double yMm) {
  final xs = <double>[];
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final q = points[(i + 1) % points.length];
    final pBelow = p.yMm <= yMm;
    final qBelow = q.yMm <= yMm;
    if (pBelow == qBelow) continue;
    final t = (yMm - p.yMm) / (q.yMm - p.yMm);
    xs.add(p.xMm + (q.xMm - p.xMm) * t);
  }
  if (xs.length < 2) return 0;
  xs.sort();
  var total = 0.0;
  for (var i = 0; i + 1 < xs.length; i += 2) {
    total += xs[i + 1] - xs[i];
  }
  return total;
}

/// Whether two closed segments cross or touch, with the shared-endpoint case
/// counted as touching.
bool segmentsIntersect(Point2 a, Point2 b, Point2 c, Point2 d) {
  double cross(Point2 o, Point2 p, Point2 q) =>
      (p.xMm - o.xMm) * (q.yMm - o.yMm) - (p.yMm - o.yMm) * (q.xMm - o.xMm);
  final d1 = cross(c, d, a);
  final d2 = cross(c, d, b);
  final d3 = cross(a, b, c);
  final d4 = cross(a, b, d);
  if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
    return true;
  }
  bool onSegment(Point2 p, Point2 q, Point2 r) =>
      q.xMm >= math.min(p.xMm, r.xMm) - 1e-12 &&
      q.xMm <= math.max(p.xMm, r.xMm) + 1e-12 &&
      q.yMm >= math.min(p.yMm, r.yMm) - 1e-12 &&
      q.yMm <= math.max(p.yMm, r.yMm) + 1e-12;
  if (d1.abs() < 1e-12 && onSegment(c, a, d)) return true;
  if (d2.abs() < 1e-12 && onSegment(c, b, d)) return true;
  if (d3.abs() < 1e-12 && onSegment(a, c, b)) return true;
  if (d4.abs() < 1e-12 && onSegment(a, d, b)) return true;
  return false;
}

/// Whether a point is inside a polygon, by the even-odd rule.
bool pointInPolygon(List<Point2> points, Point2 at) {
  var inside = false;
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final q = points[(i + 1) % points.length];
    if ((p.yMm > at.yMm) != (q.yMm > at.yMm)) {
      final x = p.xMm + (at.yMm - p.yMm) / (q.yMm - p.yMm) * (q.xMm - p.xMm);
      if (x > at.xMm) inside = !inside;
    }
  }
  return inside;
}

/// The shortest distance between two segments, mm. Used for the slender-neck
/// warning and for nothing else.
double segmentDistance(Point2 a, Point2 b, Point2 c, Point2 d) {
  double pointToSegment(Point2 p, Point2 s, Point2 e) {
    final dx = e.xMm - s.xMm;
    final dy = e.yMm - s.yMm;
    final len2 = dx * dx + dy * dy;
    if (len2 == 0) {
      return math.sqrt(math.pow(p.xMm - s.xMm, 2) + math.pow(p.yMm - s.yMm, 2));
    }
    var t = ((p.xMm - s.xMm) * dx + (p.yMm - s.yMm) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final x = s.xMm + t * dx;
    final y = s.yMm + t * dy;
    return math.sqrt(math.pow(p.xMm - x, 2) + math.pow(p.yMm - y, 2));
  }

  if (segmentsIntersect(a, b, c, d)) return 0;
  return <double>[
    pointToSegment(a, c, d),
    pointToSegment(b, c, d),
    pointToSegment(c, a, b),
    pointToSegment(d, a, b),
  ].reduce(math.min);
}

/// The centroid of a polygon, from its integrals.
Point2 polygonCentroid(List<Point2> points) {
  final m = polygonMoments(points);
  return Point2(m.centroidXMm, m.centroidYMm);
}
