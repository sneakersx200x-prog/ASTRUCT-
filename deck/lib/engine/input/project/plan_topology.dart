// What a set of drawn lines makes: closed loops, and the places it does not
// close.
//
// The drawing is a set of segments, and a plan is a closed outline. Between the
// two there is one question the app must answer honestly: which ends meet, and
// which do not. A drawing that is guessed into a building is worse than a
// drawing that says "not closed here", because the guess looks finished.
//
// Pure Dart: no Flutter, no file.

import 'dart:math' as math;

/// A point on the plan, in metres.
class PlanPoint {
  const PlanPoint(this.x, this.y);
  final double x, y;

  double distanceTo(PlanPoint o) =>
      math.sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y));

  @override
  String toString() => '(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)})';

  @override
  bool operator ==(Object other) =>
      other is PlanPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// A segment the engineer drew, in metres.
///
/// [id] is the wall's own name. Without it a joint says "two lines meet here"
/// and nothing can say which wall carries the concentrated steel at that
/// corner - the reason the topology could not answer 6-8-3-3-3 before.
class PlanSegment {
  const PlanSegment(this.a, this.b, {this.id = ''});
  final PlanPoint a, b;
  final String id;

  double get lengthM => a.distanceTo(b);
}

/// How a segment's end meets the rest of the plan.
///
/// [loose] is an end that meets nothing - the state the plan has to say out
/// loud, because a wall that ends in mid air is not a corner. [corner] is two
/// ends meeting, [junction] three or more, [tee] an end that dies into another
/// wall's span, and [cross] two walls passing through each other.
enum PlanJointKind { loose, corner, junction, tee, cross }

/// A place on the plan where walls meet, and which walls they are.
class PlanJoint {
  const PlanJoint({
    required this.at,
    required this.kind,
    required this.segmentIds,
    required this.endsOf,
  });

  final PlanPoint at;
  final PlanJointKind kind;

  /// Every segment that meets here or passes through it.
  final List<String> segmentIds;

  /// The segments whose own end is here. Empty for a crossing: a wall that
  /// passes through another does not end there.
  final List<String> endsOf;

  /// The walls at this joint that are not [segmentId]: who this wall meets
  /// here, by name.
  List<String> others(String segmentId) => <String>[
        for (final String id in segmentIds)
          if (id != segmentId) id,
      ];
}

/// A closed outline: the points in order, the first not repeated at the end.
class PlanLoop {
  const PlanLoop(this.points);

  final List<PlanPoint> points;

  /// The area the loop encloses, in square metres, by the shoelace rule. It is
  /// the same number the plan's area is, so the drawing and the model can be
  /// compared instead of trusted.
  double get areaM2 {
    if (points.length < 3) return 0;
    var sum = 0.0;
    for (var i = 0; i < points.length; i++) {
      final p = points[i], q = points[(i + 1) % points.length];
      sum += p.x * q.y - q.x * p.y;
    }
    return sum.abs() / 2;
  }

  double get perimeterM {
    var sum = 0.0;
    for (var i = 0; i < points.length; i++) {
      sum += points[i].distanceTo(points[(i + 1) % points.length]);
    }
    return sum;
  }
}

/// An end that meets nothing: where it is, and how far the nearest other loose
/// end is. A gap of 0.30 m is a slip of the thumb; a gap of 3 m is a side he
/// has not drawn yet. The number is what tells the two apart.
class PlanGap {
  const PlanGap(this.at, this.nearestM, {this.nearest});
  final PlanPoint at;
  final double nearestM;
  final PlanPoint? nearest;

  /// The middle of the gap, which is where a marker belongs.
  PlanPoint get middle => nearest == null
      ? at
      : PlanPoint((at.x + nearest!.x) / 2, (at.y + nearest!.y) / 2);
}

/// What the drawing is: the loops it closes, the ends that meet nothing, and
/// the points where three or more segments meet.
///
/// A junction is reported, not resolved. At a point where three walls meet,
/// which two are the outline and which is a wall running into it is a question
/// about his building, and the app that answers it by preferring the straight
/// line draws a building he did not draw. An outline is only read through
/// points where exactly two segments meet; a drawing with a junction says so.
class PlanTopology {
  const PlanTopology({
    required this.loops,
    required this.looseEnds,
    required this.junctions,
    this.joints = const <PlanJoint>[],
  });

  final List<PlanLoop> loops;
  /// The ends that meet nothing, one entry per free end. Called `looseEnds`
  /// and not `gaps`: every free end of every wall is in this list, so a plan of
  /// six walls with a corner, a tee and a crossing reports nine of them, and a
  /// field named for gaps invites the reader to count them as openings in the
  /// outline. What the list carries is the distance to the nearest other loose
  /// end - 0.30 m is a slip of the thumb, 3 m is a side he has not drawn yet.
  final List<PlanGap> looseEnds;

  /// Every place two or more walls meet, with the walls named. This is what a
  /// wall's ends are read from: [endsOf] answers for one wall.
  final List<PlanJoint> joints;

  /// The joints at one wall's own ends, in the order the wall was drawn.
  ///
  /// A crossing is not one of them: it is a joint on the wall's length, not at
  /// its end, and cl 6-8-3-3-3 asks about the ends.
  List<PlanJoint> endsOf(String segmentId) => <PlanJoint>[
        for (final PlanJoint j in joints)
          if (j.endsOf.contains(segmentId)) j,
      ];

  /// Every joint on one wall, its own ends and the ones on its length.
  ///
  /// A loose end is not a meeting and is left out: it is in [endsOf], where a
  /// wall's own state belongs.
  ///
  /// [endsOf] answers where the wall stops; this answers what the wall meets,
  /// which is the question cl 6-8-3-3-3 (a) asks about an intersection. A wall
  /// that another wall dies into has no joint at either of its own ends, and a
  /// wall crossed by another has none either - and those are the two
  /// intersections a plan is made of.
  List<PlanJoint> meetsOf(String segmentId) => <PlanJoint>[
        for (final PlanJoint j in joints)
          if (j.kind != PlanJointKind.loose && j.segmentIds.contains(segmentId))
            j,
      ];

  /// Points where three or more segments meet. A plan's outline is a chain of
  /// two-ended points; a three-ended one is a wall that runs into another and
  /// is not part of one outline, so it is reported rather than guessed at.
  final List<PlanPoint> junctions;

  bool get isClosed => loops.isNotEmpty && looseEnds.isEmpty;
}

/// Reads a set of segments into loops and gaps.
///
/// [toleranceM] is how far apart two ends may be and still be the same point:
/// 0.05 m is a finger's slip at a plan scale, and anything under it is the same
/// corner drawn twice.
/// [jointToleranceM] is how far an end may sit off another wall's centre line
/// and still be that wall's joint: half a wall's thickness, because a wall that
/// dies into another lands within its own half thickness of the other's line.
/// It is not [toleranceM]: 0.05 m is one corner drawn twice, and a wall meeting
/// another is a different question with a different number.
PlanTopology analysePlan(
  List<PlanSegment> segments, {
  double toleranceM = 0.05,
  double jointToleranceM = 0.10,
}) {
  final points = <PlanPoint>[];
  final edges = <List<int>>[];

  int indexOf(PlanPoint p) {
    for (var i = 0; i < points.length; i++) {
      if (points[i].distanceTo(p) <= toleranceM) return i;
    }
    points.add(p);
    return points.length - 1;
  }

  for (final s in segments) {
    if (s.lengthM <= toleranceM) continue; // a tap is not a side
    final i = indexOf(s.a), j = indexOf(s.b);
    if (i == j) continue;
    edges.add([i, j]);
  }

  final neighbours = <int, List<int>>{};
  for (final e in edges) {
    neighbours.putIfAbsent(e[0], () => []).add(e[1]);
    neighbours.putIfAbsent(e[1], () => []).add(e[0]);
  }

  final junctions = [
    for (final entry in neighbours.entries)
      if (entry.value.length > 2) points[entry.key],
  ];

  // A loop is a walk that comes back to where it started without reusing an
  // edge. Every point on it has exactly two neighbours; a point with one is a
  // loose end and cannot be part of a closed outline.
  final used = List<bool>.filled(edges.length, false);
  final loops = <PlanLoop>[];
  for (var start = 0; start < edges.length; start++) {
    if (used[start]) continue;
    final e = edges[start];
    if (neighbours[e[0]]!.length != 2 || neighbours[e[1]]!.length != 2) {
      continue;
    }
    final walk = <int>[e[0]];
    var previous = e[0], current = e[1];
    used[start] = true;
    var closed = false;
    while (true) {
      walk.add(current);
      final nexts = neighbours[current] ?? const <int>[];
      if (nexts.length != 2) break;
      final next = nexts[0] == previous ? nexts[1] : nexts[0];
      if (next == e[0]) {
        closed = true;
        break;
      }
      final edgeIndex = edges.indexWhere(
        (x) =>
            !used[edges.indexOf(x)] &&
            ((x[0] == current && x[1] == next) ||
                (x[1] == current && x[0] == next)),
      );
      if (edgeIndex < 0) break;
      used[edgeIndex] = true;
      previous = current;
      current = next;
    }
    if (closed && walk.length >= 3) {
      loops.add(PlanLoop([for (final i in walk) points[i]]));
    }
  }

  // Where the walls meet, read before the gaps.
  //
  // The joints come first because a gap is an end that meets NOTHING, and the
  // degree of a point in the drawing cannot tell a tee from a slip: a wall that
  // dies into another's span is one line touching another, so its end has one
  // neighbour in the graph and was counted a gap. That made every T read as a
  // hole in the outline, and a closed plan with one internal wall came out not
  // closed - the most common plan there is.
  final List<PlanJoint> joints = _joints(
    segments,
    points,
    indexOf,
    toleranceM: toleranceM,
    jointToleranceM: jointToleranceM,
  );

  // The ends that met nothing, each with the nearest other such end.
  final List<PlanPoint> loose = <PlanPoint>[
    for (final PlanJoint j in joints)
      if (j.kind == PlanJointKind.loose) j.at,
  ];
  final looseEnds = <PlanGap>[];
  for (var i = 0; i < loose.length; i++) {
    var nearest = double.infinity;
    PlanPoint? to;
    for (var j = 0; j < loose.length; j++) {
      if (i == j) continue;
      final d = loose[i].distanceTo(loose[j]);
      if (d < nearest) {
        nearest = d;
        to = loose[j];
      }
    }
    looseEnds.add(PlanGap(loose[i], nearest.isFinite ? nearest : 0, nearest: to));
  }

  return PlanTopology(
    loops: loops,
    looseEnds: looseEnds,
    junctions: junctions,
    joints: joints,
  );
}

/// Every joint on the plan, each wall's ends included.
///
/// Three passes, in the order a reader would look: the ends that meet other
/// ends, the ends that die into another wall's span, and the walls that cross
/// each other. Whatever is left is a loose end, and it is reported as one - the
/// state the plan has to say out loud rather than a corner it guessed.
List<PlanJoint> _joints(
  List<PlanSegment> segments,
  List<PlanPoint> points,
  int Function(PlanPoint) indexOf, {
  required double toleranceM,
  required double jointToleranceM,
}) {
  final List<PlanSegment> drawn = <PlanSegment>[
    for (final PlanSegment s in segments)
      if (s.lengthM > toleranceM) s,
  ];
  final List<PlanJoint> out = <PlanJoint>[];
  final Set<String> seen = <String>{};

  String key(PlanPoint p, PlanJointKind k) =>
      '${(p.x / toleranceM).round()}:${(p.y / toleranceM).round()}:${k.name}';

  void add(
      PlanPoint at, PlanJointKind kind, List<String> ids, List<String> ends) {
    if (!seen.add(key(at, kind))) return;
    out.add(PlanJoint(at: at, kind: kind, segmentIds: ids, endsOf: ends));
  }

  // 1. Ends that meet other ends: a corner when two, a junction when more.
  final Map<int, List<int>> endsAt = <int, List<int>>{};
  for (int i = 0; i < drawn.length; i++) {
    for (final PlanPoint p in <PlanPoint>[drawn[i].a, drawn[i].b]) {
      endsAt.putIfAbsent(indexOf(p), () => <int>[]).add(i);
    }
  }
  for (final MapEntry<int, List<int>> e in endsAt.entries) {
    if (e.value.length < 2) continue;
    final List<String> ids = <String>[
      for (final int i in e.value)
        if (drawn[i].id.isNotEmpty) drawn[i].id,
    ];
    add(
      points[e.key],
      e.value.length == 2 ? PlanJointKind.corner : PlanJointKind.junction,
      ids,
      ids,
    );
  }

  // 2. An end that dies into another wall's span, and 3. two walls crossing.
  for (int i = 0; i < drawn.length; i++) {
    for (final PlanPoint p in <PlanPoint>[drawn[i].a, drawn[i].b]) {
      for (int j = 0; j < drawn.length; j++) {
        if (i == j) continue;
        if (_onSpan(p, drawn[j], jointToleranceM)) {
          final List<String> ids = <String>[
            if (drawn[i].id.isNotEmpty) drawn[i].id,
            if (drawn[j].id.isNotEmpty) drawn[j].id,
          ];
          add(
            p,
            PlanJointKind.tee,
            ids,
            <String>[if (drawn[i].id.isNotEmpty) drawn[i].id],
          );
        }
      }
    }
  }
  for (int i = 0; i < drawn.length; i++) {
    for (int j = i + 1; j < drawn.length; j++) {
      final PlanPoint? x = _crossing(drawn[i], drawn[j], toleranceM);
      if (x == null) continue;
      add(x, PlanJointKind.cross, <String>[
        if (drawn[i].id.isNotEmpty) drawn[i].id,
        if (drawn[j].id.isNotEmpty) drawn[j].id,
      ], const <String>[]);
    }
  }

  // 4. What met nothing is loose, and says so.
  for (final PlanSegment s in drawn) {
    for (final PlanPoint p in <PlanPoint>[s.a, s.b]) {
      final bool met = out.any(
        (PlanJoint j) =>
            j.at.distanceTo(p) <= toleranceM && j.endsOf.contains(s.id),
      );
      if (!met) {
        add(p, PlanJointKind.loose, <String>[
          if (s.id.isNotEmpty) s.id,
        ], <String>[
          if (s.id.isNotEmpty) s.id
        ]);
      }
    }
  }
  return out;
}

/// Whether [p] sits on [s]'s span and not at one of its ends: the difference
/// between a wall dying into another and two walls meeting corner to corner.
bool _onSpan(PlanPoint p, PlanSegment s, double toleranceM) {
  final double dx = s.b.x - s.a.x, dy = s.b.y - s.a.y;
  final double len2 = dx * dx + dy * dy;
  if (len2 == 0) return false;
  final double t = ((p.x - s.a.x) * dx + (p.y - s.a.y) * dy) / len2;
  if (t <= 0 || t >= 1) return false;
  final PlanPoint foot = PlanPoint(s.a.x + t * dx, s.a.y + t * dy);
  return foot.distanceTo(p) <= toleranceM;
}

/// Where two walls cross, each at its own interior: a shared end is a corner,
/// not a crossing.
PlanPoint? _crossing(PlanSegment a, PlanSegment b, double toleranceM) {
  final double ax = a.b.x - a.a.x, ay = a.b.y - a.a.y;
  final double bx = b.b.x - b.a.x, by = b.b.y - b.a.y;
  final double den = ax * by - ay * bx;
  if (den.abs() < 1e-12) return null;
  final double t = ((b.a.x - a.a.x) * by - (b.a.y - a.a.y) * bx) / den;
  final double u = ((b.a.x - a.a.x) * ay - (b.a.y - a.a.y) * ax) / den;
  final double tSlack = toleranceM / a.lengthM;
  final double uSlack = toleranceM / b.lengthM;
  if (t <= tSlack || t >= 1 - tSlack) return null;
  if (u <= uSlack || u >= 1 - uSlack) return null;
  return PlanPoint(a.a.x + t * ax, a.a.y + t * ay);
}
