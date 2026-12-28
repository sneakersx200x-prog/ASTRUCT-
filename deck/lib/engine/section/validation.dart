// What the engine refuses, and what it accepts with a warning.
//
// A section that cannot be integrated is refused with an exception and never
// with a number: a silently wrong area is a wrong design a year later. A
// section that can be integrated but should be read carefully - a thin neck, a
// disconnected pair of parts, principal axes that are not the drawn axes - is
// accepted and flagged, because refusing it would refuse geometry that is
// perfectly well defined.
//
// The three layers of the self-intersection check are here, in the order §7.2
// of the specification gives them:
//
//   1. an area that collapses to zero against the bounding box: a bow tie has
//      exactly zero signed area, so it is caught before any geometry;
//   2. a pairwise edge check for n <= 200, which is O(n^2) and needs no
//      excuse at that size;
//   3. for larger polygons the same check with a bounding-box sweep, which
//      skips every pair that cannot meet. It is not a refusal: a 400-vertex
//      outline is a legitimate shape, and refusing it would refuse the drawing
//      it came from.
import 'dart:math' as math;

import 'geometry.dart';

/// The reasons a section is refused. The names are the specification's.
enum SectionGeometryError {
  emptyPolygon,
  tooFewVertices,
  selfIntersecting,
  zeroArea,
  duplicateVertex,
  holeOutsideOuter,
  overlappingHoles,
  nonFiniteCoordinate,
}

/// The one exception the engine throws, carrying which rule was broken.
class SectionGeometryException implements Exception {
  SectionGeometryException(this.error, this.message, {this.where = ''});

  final SectionGeometryError error;
  final String message;
  final String where;

  @override
  String toString() => 'SectionGeometryException(${error.name}): $message'
      '${where.isEmpty ? '' : ' [$where]'}';
}

/// A section that is accepted but should be read with care.
enum SectionWarningKind {
  /// Two non-adjacent edges pass within 0.01 mm: the plastic modulus by
  /// bisection can lose precision there.
  slenderNeck,

  /// |Ixy| is large enough that the principal axes are not the drawn ones.
  principalAxesRotated,

  /// The parts do not touch: A and I are defined, c_max and the plastic
  /// modulus are not.
  disconnectedSection,

  /// A vertex lies on the straight line between its neighbours and was
  /// dropped. The area is unchanged.
  collinearVertex,

  /// The vertices arrived clockwise and were reversed.
  windingReversed,
}

class SectionWarning {
  const SectionWarning(this.kind, this.message, {this.value});

  final SectionWarningKind kind;
  final String message;

  /// The number the warning is about, when there is one: theta_p in degrees
  /// for [SectionWarningKind.principalAxesRotated], the gap in mm for
  /// [SectionWarningKind.slenderNeck].
  final double? value;

  @override
  String toString() => '${kind.name}: $message'
      '${value == null ? '' : ' (${value!.toStringAsPrecision(6)})'}';
}

/// The narrowest gap the engine tolerates without saying so, mm.
const double kSlenderNeckMm = 0.01;

/// The pairwise check is O(n^2); up to this many vertices that is cheap enough
/// to do unconditionally. Above it the sweep is used.
const int kFullPairwiseVertices = 200;

/// Checks a polygon and returns it normalised: finite, no duplicates, no
/// collinear vertices, wound anticlockwise.
///
/// Throws [SectionGeometryException] on the refusals of §7.6 and collects the
/// warnings it finds on the way.
List<Point2> normalisePolygon(
  List<Point2> points, {
  required String where,
  required List<SectionWarning> warnings,
}) {
  if (points.isEmpty) {
    throw SectionGeometryException(
      SectionGeometryError.emptyPolygon,
      'no vertices at all',
      where: where,
    );
  }
  if (points.length < 3) {
    throw SectionGeometryException(
      SectionGeometryError.tooFewVertices,
      '${points.length} vertices; three are the fewest that enclose an area',
      where: where,
    );
  }
  for (final p in points) {
    if (!p.xMm.isFinite || !p.yMm.isFinite) {
      throw SectionGeometryException(
        SectionGeometryError.nonFiniteCoordinate,
        '(${p.xMm}, ${p.yMm}) is not a finite point',
        where: where,
      );
    }
  }
  final seen = <String>{};
  for (final p in points) {
    final key = '${p.xMm.toStringAsPrecision(17)},'
        '${p.yMm.toStringAsPrecision(17)}';
    if (!seen.add(key)) {
      throw SectionGeometryException(
        SectionGeometryError.duplicateVertex,
        'the vertex ($p) appears twice; a zero-length edge has no direction '
        'and the product of inertia comes out wrong',
        where: where,
      );
    }
  }

  // A vertex on the line between its neighbours adds nothing and can give the
  // width-at-a-line rule an odd crossing count. It is dropped, and said so.
  final kept = <Point2>[];
  for (var i = 0; i < points.length; i++) {
    final prev = points[(i - 1 + points.length) % points.length];
    final here = points[i];
    final next = points[(i + 1) % points.length];
    final cross = (here.xMm - prev.xMm) * (next.yMm - prev.yMm) -
        (here.yMm - prev.yMm) * (next.xMm - prev.xMm);
    final scale = math.max(
      1.0,
      math.max(
        (next.xMm - prev.xMm).abs() + (next.yMm - prev.yMm).abs(),
        (here.xMm - prev.xMm).abs() + (here.yMm - prev.yMm).abs(),
      ),
    );
    if (cross.abs() <= 1e-12 * scale) {
      warnings.add(
        const SectionWarning(
          SectionWarningKind.collinearVertex,
          'a vertex on the straight line between its neighbours was dropped; '
          'the area is unchanged',
        ),
      );
      continue;
    }
    kept.add(here);
  }
  if (kept.length < 3) {
    throw SectionGeometryException(
      SectionGeometryError.zeroArea,
      'every vertex lies on one line',
      where: where,
    );
  }

  final area = signedAreaMm2(kept);
  final box = boundsOfPolygon(kept);
  final boxArea = (box.maxXMm - box.minXMm) * (box.maxYMm - box.minYMm);
  if (area.abs() < 1e-9 * boxArea || boxArea == 0) {
    // The bow tie: its two lobes have opposite signs and cancel exactly, so a
    // check that only asks "is the area small" catches it here, before any
    // edge is looked at.
    throw SectionGeometryException(
      SectionGeometryError.selfIntersecting,
      'the signed area is ${area.toStringAsExponential(3)} mm2 against a '
      'bounding box of ${boxArea.toStringAsExponential(3)} mm2: the outline '
      'crosses itself and its lobes cancel',
      where: where,
    );
  }

  if (selfIntersects(kept)) {
    throw SectionGeometryException(
      SectionGeometryError.selfIntersecting,
      'two edges of the outline cross each other',
      where: where,
    );
  }

  if (area < 0) {
    warnings.add(
      const SectionWarning(
        SectionWarningKind.windingReversed,
        'the vertices arrived clockwise and were reversed',
      ),
    );
    return kept.reversed.toList(growable: false);
  }
  return List<Point2>.unmodifiable(kept);
}

/// Whether a simple-looking polygon has two non-adjacent edges that meet.
///
/// Every pair is compared up to [kFullPairwiseVertices] vertices; above that
/// only the pairs whose bounding boxes overlap are compared, which is a sweep
/// in the cheap direction: edges are sorted by their lower x and each is only
/// tested against those still open.
bool selfIntersects(List<Point2> points) {
  final n = points.length;
  if (n < 4) return false;

  bool adjacent(int i, int j) => (i - j).abs() == 1 || (i - j).abs() == n - 1;

  if (n <= kFullPairwiseVertices) {
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        if (adjacent(i, j)) continue;
        if (segmentsIntersect(
          points[i],
          points[(i + 1) % n],
          points[j],
          points[(j + 1) % n],
        )) {
          return true;
        }
      }
    }
    return false;
  }

  final edges = List<int>.generate(n, (i) => i)
    ..sort(
      (a, b) => math
          .min(points[a].xMm, points[(a + 1) % n].xMm)
          .compareTo(math.min(points[b].xMm, points[(b + 1) % n].xMm)),
    );
  final open = <int>[];
  for (final i in edges) {
    final minX = math.min(points[i].xMm, points[(i + 1) % n].xMm);
    open.removeWhere(
      (j) => math.max(points[j].xMm, points[(j + 1) % n].xMm) < minX,
    );
    for (final j in open) {
      if (adjacent(i, j)) continue;
      final aMinY = math.min(points[i].yMm, points[(i + 1) % n].yMm);
      final aMaxY = math.max(points[i].yMm, points[(i + 1) % n].yMm);
      final bMinY = math.min(points[j].yMm, points[(j + 1) % n].yMm);
      final bMaxY = math.max(points[j].yMm, points[(j + 1) % n].yMm);
      if (aMaxY < bMinY || bMaxY < aMinY) continue;
      if (segmentsIntersect(
        points[i],
        points[(i + 1) % n],
        points[j],
        points[(j + 1) % n],
      )) {
        return true;
      }
    }
    open.add(i);
  }
  return false;
}

/// The slender-neck warning of §7.1: any two non-adjacent edges closer than
/// [kSlenderNeckMm]. The pairwise distance is O(n^2) and is only run at sizes
/// where that is honest.
void checkSlenderNeck(
  List<Point2> points, {
  required String where,
  required List<SectionWarning> warnings,
}) {
  final n = points.length;
  if (n < 6 || n > kFullPairwiseVertices) return;
  var closest = double.infinity;
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final adjacent = (i - j).abs() == 1 || (i - j).abs() == n - 1;
      if (adjacent) continue;
      final d = segmentDistance(
        points[i],
        points[(i + 1) % n],
        points[j],
        points[(j + 1) % n],
      );
      if (d < closest) closest = d;
    }
  }
  if (closest < kSlenderNeckMm) {
    warnings.add(
      SectionWarning(
        SectionWarningKind.slenderNeck,
        'two edges pass within ${closest.toStringAsFixed(4)} mm; the plastic '
        'modulus by bisection is less precise on a neck that thin',
        value: closest,
      ),
    );
  }
}

/// Checks that a hole lies wholly inside the outer outline and touches no other
/// hole.
void checkHole(
  List<Point2> hole,
  List<Point2> outer, {
  required int index,
  required List<SectionWarning> warnings,
}) {
  final where = 'hole $index';
  for (final p in hole) {
    if (!pointInPolygon(outer, p)) {
      throw SectionGeometryException(
        SectionGeometryError.holeOutsideOuter,
        'the vertex ($p) is outside the outer outline',
        where: where,
      );
    }
  }
  for (var i = 0; i < hole.length; i++) {
    for (var j = 0; j < outer.length; j++) {
      if (segmentsIntersect(
        hole[i],
        hole[(i + 1) % hole.length],
        outer[j],
        outer[(j + 1) % outer.length],
      )) {
        throw SectionGeometryException(
          SectionGeometryError.holeOutsideOuter,
          'the hole meets the outer outline; a void has to be inside the '
          'material, not on its edge',
          where: where,
        );
      }
    }
  }
}

/// Checks that two holes do not meet or overlap.
void checkHolesDoNotOverlap(List<List<Point2>> holes) {
  for (var a = 0; a < holes.length; a++) {
    for (var b = a + 1; b < holes.length; b++) {
      for (var i = 0; i < holes[a].length; i++) {
        for (var j = 0; j < holes[b].length; j++) {
          if (segmentsIntersect(
            holes[a][i],
            holes[a][(i + 1) % holes[a].length],
            holes[b][j],
            holes[b][(j + 1) % holes[b].length],
          )) {
            throw SectionGeometryException(
              SectionGeometryError.overlappingHoles,
              'hole $a and hole $b meet',
            );
          }
        }
      }
      if (pointInPolygon(holes[b], holes[a].first) ||
          pointInPolygon(holes[a], holes[b].first)) {
        throw SectionGeometryException(
          SectionGeometryError.overlappingHoles,
          'hole $a and hole $b overlap',
        );
      }
    }
  }
}
