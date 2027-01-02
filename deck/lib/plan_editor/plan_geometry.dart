// The drawing's geometry: the snaps, and nothing else.
//
// A plan is drawn in metres with Y up, the way a drawing is read, and the screen
// flips it. Everything here is in model space, so a snap is a fact about the
// drawing and not about the phone that shows it. The only screen-space number is
// the tolerance: a finger is worth about fourteen pixels, so the tolerance is
// given in pixels and converted here at the current zoom.
//
// Nothing here invents a structural value. It answers one question: given where
// the finger is, where does the drawing want the point to be, and what did it
// land on. The answer is a point and a kind together, so a test can ask for both
// and a status line can say which one caught it - a snap that only returns a
// point cannot be told from a point that happened to be close.

import 'dart:math' as math;
import 'dart:ui' show Offset;

/// What the point landed on.
///
/// The order of this list is the priority: closing the shape beats an endpoint,
/// an endpoint beats a midpoint, a midpoint beats a right angle onto a wall, and
/// all of them beat the grid. A corner is never lost to the grid it sits on.
enum SnapKind {
  free,
  grid,
  /// Forty-five degrees: a diagonal, taken only when the finger is clearly
  /// nearer 45 than square. Square outranks it - a plan is built on right
  /// angles, and a diagonal that fought the square would make every square
  /// wall a guess.
  diagonal,
  ortho,
  onWall,
  perpendicular,
  midpoint,
  endpoint,
  close,
  equalRun,
}

/// The word the status line shows for a kind. A key, not a sentence: the screen
/// translates it, and the drawing does not know what language it is read in.
String snapWord(SnapKind k) => switch (k) {
  SnapKind.free => 'FREE',
  SnapKind.grid => 'GRID',
  SnapKind.diagonal => '45 DEGREES',
  SnapKind.ortho => 'SQUARE',
  SnapKind.onWall => 'ON WALL',
  SnapKind.perpendicular => 'PERPENDICULAR',
  SnapKind.midpoint => 'MIDPOINT',
  SnapKind.endpoint => 'ENDPOINT',
  SnapKind.close => 'CLOSE',
  SnapKind.equalRun => 'SAME LENGTH',
};

/// Which snaps are armed.
///
/// Grid and square are the two that make a plan look like a plan; the others are
/// the ones a draughtsman expects to be on by default.
class SnapSettings {
  const SnapSettings({
    this.grid = true,
    this.endpoint = true,
    this.midpoint = true,
    this.perpendicular = true,
    this.ortho = true,
    this.diagonal = true,
    this.close = true,
    this.equalRun = true,
    this.gridStepM = 0.25,
    this.tolerancePx = 14,
  });

  /// Snaps a point to the drawing grid.
  final bool grid;

  /// Snaps to the end of a wall.
  final bool endpoint;

  /// Snaps to the middle of a wall.
  final bool midpoint;

  /// Snaps to the foot of a perpendicular dropped from the point being drawn,
  /// and to the nearest point on a wall. Both are "get onto that wall exactly",
  /// which is one job and one switch.
  final bool perpendicular;

  /// Keeps a new wall square to the one it starts from: horizontal or vertical,
  /// whichever the finger is closer to.
  final bool ortho;

  /// Takes a new wall to forty-five degrees when the finger is clearly nearer
  /// that than square. It never wins a tie: square is the angle a plan is drawn
  /// on, and a diagonal that took a square wall would be worse than no diagonal
  /// at all.
  final bool diagonal;

  /// Catches the first point of the run being drawn, so a shape closes on
  /// itself instead of ending a thumb's width away from where it started.
  final bool close;

  /// Catches the length of a wall already drawn, so the wall opposite it comes
  /// out the same length instead of nearly the same length.
  final bool equalRun;

  /// The grid, in metres. 0.25 m is a quarter of a metre: every dimension a
  /// drawing carries can be typed on it.
  final double gridStepM;

  /// How close, in screen pixels, counts as close enough.
  final double tolerancePx;

  SnapSettings copyWith({
    bool? grid,
    bool? endpoint,
    bool? midpoint,
    bool? perpendicular,
    bool? ortho,
    bool? diagonal,
    bool? close,
    bool? equalRun,
    double? gridStepM,
    double? tolerancePx,
  }) => SnapSettings(
    grid: grid ?? this.grid,
    endpoint: endpoint ?? this.endpoint,
    midpoint: midpoint ?? this.midpoint,
    perpendicular: perpendicular ?? this.perpendicular,
    ortho: ortho ?? this.ortho,
    diagonal: diagonal ?? this.diagonal,
    close: close ?? this.close,
    equalRun: equalRun ?? this.equalRun,
    gridStepM: gridStepM ?? this.gridStepM,
    tolerancePx: tolerancePx ?? this.tolerancePx,
  );
}

/// Where the drawing put the point, and what it landed on.
class SnapHit {
  const SnapHit(this.point, this.kind, {this.lengthM, this.targetId});

  final Offset point;
  final SnapKind kind;

  /// The length the snap decided, when the snap was about a length: the wall it
  /// matched for [SnapKind.equalRun].
  final double? lengthM;

  /// The name of the wall that supplied the length, for [SnapKind.equalRun].
  final String? targetId;

  bool get isSnap => kind != SnapKind.free;

  @override
  String toString() => '${snapWord(kind)} $point';
}

/// A wall already on the drawing, as the snaps need it: a name and two ends.
class PlanRunM {
  const PlanRunM(this.id, this.a, this.b);
  final String id;
  final Offset a, b;
  double get lengthM => (b - a).distance;
  Offset get mid => (a + b) / 2;
}

double segmentLength(Offset a, Offset b) => (b - a).distance;

/// The angle of a→b in degrees, measured anticlockwise from east, the way a
/// drawing states it.
double segmentAngleDeg(Offset a, Offset b) {
  final Offset d = b - a;
  var deg = math.atan2(d.dy, d.dx) * 180 / math.pi;
  if (deg < 0) deg += 360;
  // A wall drawn leftwards reads as 180.00, not 179.99999; one drawn downwards
  // reads as 270, not 269.99998, because the pointer never lands exactly.
  final double rounded = double.parse(deg.toStringAsFixed(4));
  return rounded >= 360 ? 0 : rounded;
}

/// The foot of the perpendicular from [p] onto the segment a→b, or null when
/// that foot falls outside the segment. Outside is not "close enough": a
/// perpendicular to a wall that is not there is a wrong point.
Offset? footOfPerpendicular(Offset p, Offset a, Offset b) {
  final Offset ab = b - a;
  final double len2 = ab.distanceSquared;
  if (len2 < 1e-12) return null;
  final Offset ap = p - a;
  final double t = (ap.dx * ab.dx + ap.dy * ab.dy) / len2;
  if (t < 0 || t > 1) return null;
  return a + ab * t;
}

/// The nearest point on the segment a→b, clamped to its ends.
Offset nearestOnSegment(Offset p, Offset a, Offset b) {
  final Offset ab = b - a;
  final double len2 = ab.distanceSquared;
  if (len2 < 1e-12) return a;
  final Offset ap = p - a;
  var t = (ap.dx * ab.dx + ap.dy * ab.dy) / len2;
  t = t.clamp(0.0, 1.0);
  return a + ab * t;
}

/// How far [deg] is from the nearest multiple of [base] degrees, 0 to base/2.
double angleToMultiple(double deg, double base) {
  final double m = deg % base;
  return math.min(m, base - m);
}

/// How close to forty-five the finger has to be before the drawing takes it.
const double kDiagonalWindowDeg = 8;

/// How much nearer forty-five it has to be than square before it is taken:
/// a diagonal that ties with the square is not a diagonal he asked for.
const double kDiagonalMarginDeg = 4;

double snapToStep(double v, double step) =>
    step <= 0 ? v : (v / step).roundToDouble() * step;

/// Round a model point onto the grid.
Offset snapToGrid(Offset p, double step) =>
    Offset(snapToStep(p.dx, step), snapToStep(p.dy, step));

/// Whether two directions are the same line, to the precision a snapped point
/// is drawn at. A wall drawn on the grid is exactly axis aligned; one imported
/// from anywhere else is not, and a length match that needs an exact angle is a
/// match that never happens.
bool _parallel(Offset d1, Offset d2) {
  final double n1 = d1.distance, n2 = d2.distance;
  if (n1 < 1e-9 || n2 < 1e-9) return false;
  final double cross = (d1.dx / n1) * (d2.dy / n2) - (d1.dy / n1) * (d2.dx / n2);
  return cross.abs() < 1e-6;
}

/// Resolve where a finger at [raw] wants the drawing to put the point.
///
/// [anchor] is the point a wall is being drawn from, when there is one: the
/// square snap, the perpendicular snap and the length match all need it.
/// [runs] are the walls already drawn, [points] their ends. [chainStart] is the
/// first point of the run being drawn, and [chainCanClose] says whether closing
/// on it is a shape rather than a tap that has not moved yet.
SnapHit resolveSnap({
  required Offset raw,
  Offset? anchor,
  List<PlanRunM> runs = const <PlanRunM>[],
  List<Offset> points = const <Offset>[],
  SnapSettings settings = const SnapSettings(),
  required double pxPerM,
  Offset? chainStart,
  bool chainCanClose = false,
}) {
  final double tolM = settings.tolerancePx / (pxPerM <= 0 ? 1 : pxPerM);

  Offset? nearestOf(Iterable<Offset> candidates, double tol) {
    Offset? best;
    var bestD = tol;
    for (final Offset c in candidates) {
      final double d = (c - raw).distance;
      if (d <= bestD) {
        bestD = d;
        best = c;
      }
    }
    return best;
  }

  // 1. Closing the shape. The first point of the run is exact by construction,
  //    so nothing may outrank it: a loop that closes 20 mm short is a loop that
  //    is not closed.
  if (settings.close && chainCanClose && chainStart != null) {
    if ((raw - chainStart).distance <= tolM) {
      return SnapHit(chainStart, SnapKind.close);
    }
  }

  // 2. The end of a wall that is already drawn.
  if (settings.endpoint) {
    final Offset? p = nearestOf(<Offset>[
      ...points,
      for (final PlanRunM r in runs) ...<Offset>[r.a, r.b],
    ], tolM);
    if (p != null) return SnapHit(p, SnapKind.endpoint);
  }

  // 3. The middle of a wall.
  if (settings.midpoint) {
    final Offset? p = nearestOf(<Offset>[for (final PlanRunM r in runs) r.mid], tolM);
    if (p != null) return SnapHit(p, SnapKind.midpoint);
  }

  // 4. A right angle onto a wall, then standing on a wall without asking for
  //    one. Both are the same "exactly on that wall", in that order.
  if (settings.perpendicular) {
    if (anchor != null) {
      final List<Offset> feet = <Offset>[];
      for (final PlanRunM r in runs) {
        final Offset? f = footOfPerpendicular(anchor, r.a, r.b);
        if (f != null) feet.add(f);
      }
      final Offset? p = nearestOf(feet, tolM);
      if (p != null) return SnapHit(p, SnapKind.perpendicular);
    }
    Offset? onWall;
    var bestD = tolM;
    for (final PlanRunM r in runs) {
      final Offset q = nearestOnSegment(raw, r.a, r.b);
      final double d = (q - raw).distance;
      if (d <= bestD) {
        bestD = d;
        onWall = q;
      }
    }
    if (onWall != null) return SnapHit(onWall, SnapKind.onWall);
  }

  // 5. Forty-five degrees, when it is clearly the angle he means. Square still
  //    wins: the diagonal has to be nearer by [kDiagonalMarginDeg] degrees, so
  //    a wall a hair off square stays square and the drawing does not fight
  //    him on the angle a plan is built from.
  if (settings.diagonal && anchor != null) {
    final Offset d = raw - anchor;
    if (d.distance > 1e-9) {
      final double deg = segmentAngleDeg(anchor, raw);
      final double toDiagonal = angleToMultiple(deg - 45, 90);
      final double toSquare = angleToMultiple(deg, 90);
      if (toDiagonal <= kDiagonalWindowDeg && toDiagonal + kDiagonalMarginDeg < toSquare) {
        final double target = 45 + 90 * ((deg - 45) / 90).roundToDouble();
        final double rad = target * math.pi / 180;
        final Offset u = Offset(math.cos(rad), math.sin(rad));
        final double len = d.dx * u.dx + d.dy * u.dy;
        if (len > 1e-9) return SnapHit(anchor + u * len, SnapKind.diagonal);
      }
    }
  }

  // 6. Square to the wall being drawn from.
  var p = raw;
  var squared = false;
  if (settings.ortho && anchor != null) {
    final Offset d = raw - anchor;
    if (d.distance > 1e-9) {
      squared = true;
      p = d.dx.abs() >= d.dy.abs()
          ? Offset(raw.dx, anchor.dy)
          : Offset(anchor.dx, raw.dy);
    }
  }

  // 6. The length of a wall already drawn. This is what makes the wall opposite
  //    come out equal instead of nearly equal, and it is decided before the grid
  //    because the grid would round the length to the nearest 0.25 m and lose
  //    the match it was asked for.
  if (settings.equalRun && anchor != null) {
    final Offset d = p - anchor;
    final double len = d.distance;
    if (len > 1e-9) {
      final Offset unit = d / len;
      PlanRunM? best;
      var bestGap = tolM;
      for (final PlanRunM r in runs) {
        if (!_parallel(r.b - r.a, unit)) continue;
        final double gap = (r.lengthM - len).abs();
        if (gap <= bestGap) {
          bestGap = gap;
          best = r;
        }
      }
      if (best != null) {
        return SnapHit(
          anchor + unit * best.lengthM,
          SnapKind.equalRun,
          lengthM: best.lengthM,
          targetId: best.id,
        );
      }
    }
  }

  // 7. The grid, on the coordinate that is still free.
  //
  // A point that is square and also on the grid reports the square. Both were
  // applied, but only one of them is the thing he asked the drawing to keep: the
  // angle. "Grid" said the free coordinate had landed on 0.25 m, which is a fact
  // about the paper, and left the one fact he needs - that the wall is at 0/90 -
  // unsaid. The length on the chip already carries the grid's rounding.
  if (settings.grid) {
    if (squared && anchor != null) {
      final Offset d = raw - anchor;
      p = d.dx.abs() >= d.dy.abs()
          ? Offset(snapToStep(raw.dx, settings.gridStepM), anchor.dy)
          : Offset(anchor.dx, snapToStep(raw.dy, settings.gridStepM));
      return SnapHit(p, SnapKind.ortho);
    }
    return SnapHit(snapToGrid(raw, settings.gridStepM), SnapKind.grid);
  }

  return SnapHit(p, squared ? SnapKind.ortho : SnapKind.free);
}

/// Whether a wall is actually being drawn, which is the only time there is
/// anything for the readout to say.
///
/// The chip under the finger states what the snap caught, the length and the
/// angle. With no length there is nothing caught and nothing drawn, and a chip
/// that reads 0.00 m / 0 deg / GRID while he stands still is a state that does
/// not exist: the snap it names is not running, because nothing is being drawn.
bool pendingIsDrawn(Offset? anchor, Offset? cursor, {double minM = 0.01}) {
  if (anchor == null || cursor == null) return false;
  return (cursor - anchor).distance >= minM;
}

/// Whether an angle is one a plan is built on: 0, 90, 180 or 270.
///
/// A plan is a grid of right angles; the wall that is not on it is the one that
/// has to be told, and the drawing leaves the square ones unlabelled so the one
/// that is not stands out.
bool squareAngle(double deg) {
  final double m = deg % 90;
  return m < 0.5 || m > 89.5;
}

/// A wall being drawn that came close to the length of a wall already drawn,
/// without landing on it.
///
/// [resolveSnap] catches the match inside a finger's width and makes it exact.
/// This answers the other question: the wall he is drawing is 4.90 m and the one
/// opposite it is 5.00 m, so the room is not the square he thinks it is. Nothing
/// is changed here - the wall keeps the length he gave it and the drawing says
/// how far out it is. A drawing that quietly stretched the wall to 5.00 would be
/// the app correcting a number he never asked it to correct.
class NearRunMatch {
  const NearRunMatch({required this.run, required this.gapM, required this.lengthM});

  /// The wall that supplies the length.
  final PlanRunM run;

  /// How far the wall being drawn is from that length, in metres.
  final double gapM;

  /// That wall's length, in metres.
  final double lengthM;
}

NearRunMatch? nearEqualRun({
  required Offset anchor,
  required Offset to,
  List<PlanRunM> runs = const <PlanRunM>[],
  double withinFraction = 0.05,
}) {
  final Offset d = to - anchor;
  final double len = d.distance;
  if (len < 1e-9) return null;
  final Offset unit = d / len;
  NearRunMatch? best;
  for (final PlanRunM r in runs) {
    if (!_parallel(r.b - r.a, unit)) continue;
    final double gap = (r.lengthM - len).abs();
    // Exactly equal is the snap's answer, not a warning: it is already exact and
    // the chip already says so.
    if (gap <= 1e-6) continue;
    if (gap > r.lengthM * withinFraction) continue;
    if (best == null || gap < best.gapM) {
      best = NearRunMatch(run: r, gapM: gap, lengthM: r.lengthM);
    }
  }
  return best;
}

/// A length as a drawing writes it: two decimals, always, because a dimension
/// states its precision.
String lengthText(double metres) => metres.toStringAsFixed(2);

/// The angle as a drawing writes it, without a trailing ".0".
String angleText(double degrees) {
  final double d = degrees.roundToDouble();
  return (degrees - d).abs() < 0.05 ? d.toStringAsFixed(0) : degrees.toStringAsFixed(1);
}
