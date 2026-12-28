import 'dart:math' as math;

/// A point in real millimetres in model space.
class Pt {
  const Pt(this.x, this.y);

  final double x, y;

  static const Pt zero = Pt(0, 0);

  Pt operator +(Pt o) => Pt(x + o.x, y + o.y);
  Pt operator -(Pt o) => Pt(x - o.x, y - o.y);
  Pt operator *(double s) => Pt(x * s, y * s);
  Pt operator /(double s) => Pt(x / s, y / s);
  Pt get neg => Pt(-x, -y);

  double get length => math.sqrt(x * x + y * y);

  double dist(Pt o) => (this - o).length;

  /// The bearing from this point to [o], in degrees, measured from +x.
  double angleDegTo(Pt o) => radToDeg(math.atan2(o.y - y, o.x - x));

  /// The unit vector from this point towards [o]; +x when the two coincide.
  Pt unitTo(Pt o) {
    final d = dist(o);
    return d == 0 ? const Pt(1, 0) : (o - this) * (1 / d);
  }

  /// This point moved [d] along [dir], which must be a unit vector.
  Pt along(Pt dir, double d) => Pt(x + dir.x * d, y + dir.y * d);

  Pt get perpCcw => Pt(-y, x);
  Pt get perpCw => Pt(y, -x);

  Pt mid(Pt o) => Pt((x + o.x) / 2, (y + o.y) / 2);

  Pt rotated(Pt about, double deg) {
    final a = degToRad(deg);
    final c = math.cos(a), s = math.sin(a);
    final dx = x - about.x, dy = y - about.y;
    return Pt(about.x + dx * c - dy * s, about.y + dx * s + dy * c);
  }

  static Pt polar(Pt from, double deg, double len) {
    final a = degToRad(deg);
    return Pt(from.x + len * math.cos(a), from.y + len * math.sin(a));
  }

  @override
  bool operator ==(Object other) =>
      other is Pt && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Pt(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)})';
}

/// An axis-aligned box in real millimetres.
class BBox {
  const BBox(this.minX, this.minY, this.maxX, this.maxY);

  final double minX, minY, maxX, maxY;

  factory BBox.fromPoints(Iterable<Pt> pts) {
    var x0 = double.infinity, y0 = double.infinity;
    var x1 = double.negativeInfinity, y1 = double.negativeInfinity;
    for (final p in pts) {
      if (p.x < x0) x0 = p.x;
      if (p.y < y0) y0 = p.y;
      if (p.x > x1) x1 = p.x;
      if (p.y > y1) y1 = p.y;
    }
    return BBox(x0, y0, x1, y1);
  }

  static BBox around(Pt c, double halfW, double halfH) =>
      BBox(c.x - halfW, c.y - halfH, c.x + halfW, c.y + halfH);

  double get w => maxX - minX;
  double get h => maxY - minY;
  bool get isEmpty => !(maxX >= minX) || !(maxY >= minY);
  Pt get center => Pt((minX + maxX) / 2, (minY + maxY) / 2);
  Pt get lowerLeft => Pt(minX, minY);
  Pt get upperRight => Pt(maxX, maxY);

  BBox union(BBox o) => BBox(
    math.min(minX, o.minX),
    math.min(minY, o.minY),
    math.max(maxX, o.maxX),
    math.max(maxY, o.maxY),
  );

  BBox expand(double d) => BBox(minX - d, minY - d, maxX + d, maxY + d);

  bool contains(Pt p, {double eps = 0.001}) =>
      p.x >= minX - eps &&
      p.x <= maxX + eps &&
      p.y >= minY - eps &&
      p.y <= maxY + eps;

  bool containsBox(BBox o, {double eps = 0.001}) =>
      o.minX >= minX - eps &&
      o.maxX <= maxX + eps &&
      o.minY >= minY - eps &&
      o.maxY <= maxY + eps;

  bool overlaps(BBox o, {double eps = 0}) =>
      minX < o.maxX - eps &&
      maxX > o.minX + eps &&
      minY < o.maxY - eps &&
      maxY > o.minY + eps;

  BBox translated(Pt d) =>
      BBox(minX + d.x, minY + d.y, maxX + d.x, maxY + d.y);

  @override
  String toString() => 'BBox($minX, $minY, $maxX, $maxY)';
}

/// Helpers for open and closed point lists.
class Poly2 {
  const Poly2._();

  static double lengthOf(List<Pt> pts, {bool closed = false}) {
    var sum = 0.0;
    for (var i = 0; i + 1 < pts.length; i++) {
      sum += pts[i].dist(pts[i + 1]);
    }
    if (closed && pts.length > 2) sum += pts.last.dist(pts.first);
    return sum;
  }

  static BBox boundsOf(List<Pt> pts) => BBox.fromPoints(pts);

  static List<(Pt, Pt)> segmentsOf(List<Pt> pts, {bool closed = false}) {
    final out = <(Pt, Pt)>[];
    for (var i = 0; i + 1 < pts.length; i++) {
      out.add((pts[i], pts[i + 1]));
    }
    if (closed && pts.length > 2) out.add((pts.last, pts.first));
    return out;
  }

  static List<Pt> reversed(List<Pt> pts) => pts.reversed.toList(growable: false);

  /// Offsets an open polyline by [d] to the left of travel, mitred at each
  /// vertex. A positive [d] moves the line towards its left-hand side.
  static List<Pt> offsetOpen(List<Pt> pts, double d) {
    if (pts.length < 2) return List<Pt>.of(pts);
    final out = <Pt>[];
    for (var i = 0; i < pts.length; i++) {
      if (i == 0) {
        final dir = pts[0].unitTo(pts[1]);
        out.add(pts[0] + dir.perpCcw * d);
      } else if (i == pts.length - 1) {
        final dir = pts[i - 1].unitTo(pts[i]);
        out.add(pts[i] + dir.perpCcw * d);
      } else {
        final d0 = pts[i - 1].unitTo(pts[i]);
        final d1 = pts[i].unitTo(pts[i + 1]);
        final n0 = d0.perpCcw, n1 = d1.perpCcw;
        var n = n0 + n1;
        if (n.length < 1e-9) {
          out.add(pts[i] + n0 * d);
          continue;
        }
        n = n * (1 / n.length);
        final cosHalf = n.x * n0.x + n.y * n0.y;
        final scale = cosHalf.abs() < 1e-6 ? 1.0 : 1 / cosHalf;
        out.add(pts[i] + n * (d * scale));
      }
    }
    return out;
  }
}

double normDeg(double d) {
  var r = d % 360;
  if (r < 0) r += 360;
  return r;
}

double degToRad(double d) => d * math.pi / 180;
double radToDeg(double r) => r * 180 / math.pi;

/// Advance widths and vertical proportions of Helvetica, the face every plate
/// is set in. Widths are per 1000 units of type size, as the AFM gives them.
class TextMetrics {
  const TextMetrics._();

  static const Map<int, double> helveticaWidths = <int, double>{
    32: 278, 33: 278, 34: 355, 35: 556, 36: 556, 37: 889, 38: 667, 39: 191,
    40: 333, 41: 333, 42: 389, 43: 584, 44: 278, 45: 333, 46: 278, 47: 278,
    48: 556, 49: 556, 50: 556, 51: 556, 52: 556, 53: 556, 54: 556, 55: 556,
    56: 556, 57: 556, 58: 278, 59: 278, 60: 584, 61: 584, 62: 584, 63: 556,
    64: 1015, 65: 667, 66: 667, 67: 722, 68: 722, 69: 667, 70: 611, 71: 778,
    72: 722, 73: 278, 74: 500, 75: 667, 76: 556, 77: 833, 78: 722, 79: 778,
    80: 667, 81: 778, 82: 722, 83: 667, 84: 611, 85: 722, 86: 667, 87: 944,
    88: 667, 89: 667, 90: 611, 91: 278, 92: 278, 93: 278, 94: 469, 95: 556,
    96: 333, 97: 556, 98: 556, 99: 500, 100: 556, 101: 556, 102: 278, 103: 556,
    104: 556, 105: 222, 106: 222, 107: 500, 108: 222, 109: 833, 110: 556,
    111: 556, 112: 556, 113: 556, 114: 333, 115: 500, 116: 278, 117: 556,
    118: 500, 119: 722, 120: 500, 121: 500, 122: 500, 123: 334, 124: 260,
    125: 334, 126: 584,
    176: 400, // degree
    183: 278, // middle dot
    216: 778, // Oslash
    248: 556, // oslash
  };

  /// The printed width of [text] set in [heightMm] of Helvetica.
  static double widthMm(String text, double heightMm) {
    var units = 0.0;
    for (final rune in text.runes) {
      units += helveticaWidths[rune] ?? 556;
    }
    return units / 1000 * heightMm;
  }

  static const double capHeightFactor = 0.717;
  static const double ascentFactor = 0.718;
  static const double descentFactor = 0.207;
}
