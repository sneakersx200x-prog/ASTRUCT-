// Where the drawing reads its walls from, and the only place it writes them to.
//
// The drawing is a view. The rows in the project are the building: a wall on the
// plan is the same row the walls screen prints, and an opening is the same row
// the openings screen prints. Drawing a wall writes a row; dragging its end
// writes the same row; typing a number in the rows sheet writes the same row and
// the line on the plan moves. There is no geometry kept beside the rows, because
// two copies of one wall is two walls the first time one of them is edited.
//
// The rows are read as the maps the project stores, not as a second type that
// has to be kept in step with them: a field this file does not know about
// survives a save, and a field added by another screen is read the moment it is
// written.

import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../engine/input/project/project.dart';

/// The project key the walls screen writes: `walls` / `rows`.
const String kWallModule = 'walls';
const String kWallRowsKey = 'rows';
const String kOpeningRowsKey = 'openings';

/// Where the things that are not structure live: a desk, a chair. They are rows
/// in the project like everything else on the drawing, and nothing computes
/// them: no load, no quantity, no check. A piece of furniture that reached an
/// engine would be a load nobody put there.
const String kPlanModule = 'plan';
const String kItemRowsKey = 'items';

/// The dictionary key of a piece of furniture: `wc` is not a word anybody should
/// read, and `bathtub` belongs to the drawing's own vocabulary, not to the
/// language the man is reading the plan in.
///
/// The drawing prints the word, never the row's id. `B1`, `C1`, `K1` are names a
/// table uses to point at a row, and on a plan they read as structural marks: a
/// `C1` beside a column is the column's name, and a chair labelled `C1` is a
/// chair pretending to be one.
const Map<String, String> kItemKindKeys = <String, String>{
  'desk': 'Desk',
  'chair': 'Chair',
  'bed': 'Bed',
  'sofa': 'Sofa',
  'wardrobe': 'Wardrobe',
  'table': 'Dining table',
  'counter': 'Kitchen counter',
  'sink': 'Sink',
  'wc': 'WC',
  'bathtub': 'Bathtub',
};

/// The word for a kind, as a dictionary key the screen and the canvas both
/// translate. An unknown kind is its own name rather than nothing.
String kindKey(String kind) => kItemKindKeys[kind] ?? kind;

/// A wall as the drawing needs it: where it runs, how thick, how high, and
/// whether anybody has designed it.
class PlanWall {
  const PlanWall({
    required this.id,
    required this.a,
    required this.b,
    required this.thicknessM,
    required this.heightM,
    required this.level,
    required this.designed,
  });

  final String id;
  final Offset a, b;

  /// The thickness the plan is drawn at, metres. A wall row that carries no
  /// thickness is drawn at the 250 mm the walls sheet starts from, and the row
  /// itself is not changed by being drawn.
  final double thicknessM;
  final double heightM;

  /// The storey it stands on, 0 for the ground floor.
  final int level;

  /// True when the row carries a design. A line drawn on the plan starts with no
  /// loads, and a wall with no loads has not been designed: it is a place, not a
  /// member. This is what tells the two apart on the drawing.
  final bool designed;

  double get lengthM => (b - a).distance;
  Offset get mid => (a + b) / 2;
  bool get horizontal => (b.dy - a.dy).abs() < 1e-9;
}

/// An opening as the drawing needs it: a hole in a named wall, measured from
/// that wall's own first end.
class PlanOpening {
  const PlanOpening({
    required this.id,
    required this.wallId,
    required this.fromM,
    required this.widthM,
    required this.heightM,
    required this.sillM,
    this.kind = 'opening',
  });

  final String id;
  final String wallId;
  final double fromM, widthM, heightM, sillM;

  /// `door`, `window`, or `opening` for a row that came from the openings screen
  /// before the library existed. A door and a window are the same hole in the
  /// wall and are drawn differently: a door opens, a window does not.
  final String kind;

  bool get isDoor => kind == 'door';
}

/// Why a row is not on the drawing.
enum HangKind {
  /// A coordinate that is not a number.
  notNumber,

  /// Two ends in the same place: a point is not a wall.
  noLength,

  /// An opening whose wall is gone.
  wallGone,

  /// An opening that runs past the end of its wall. This is what a wall looks
  /// like after it is shortened on the drawing, and it is the reason the opening
  /// row is kept rather than removed.
  outsideWall,
}

/// A row the drawing cannot place, and why. The row is still in the project: the
/// app does not delete what he typed because it cannot draw it.
class PlanHanging {
  const PlanHanging(this.id, this.kind, [this.detail = '']);
  final String id;
  final HangKind kind;

  /// The wall that is gone, or the wall's length in metres, depending on [kind].
  final String detail;
}

/// A thing on the drawing that is not structure: a desk, a chair.
class PlanItem {
  const PlanItem({
    required this.id,
    required this.kind,
    required this.at,
    required this.angleDeg,
    required this.wM,
    required this.dM,
  });

  final String id;

  /// What it is: `desk`, `chair`.
  final String kind;

  /// Its centre, in metres.
  final Offset at;

  /// How far it is turned, in degrees anticlockwise. A desk is not always along
  /// the wall it is drawn beside.
  final double angleDeg;

  /// Its two sides, metres: the one across the front and the one along it.
  final double wM, dM;
}

/// What the plan draws, and what it cannot.
class PlanSource {
  const PlanSource({
    required this.walls,
    required this.openings,
    required this.hanging,
    this.items = const <PlanItem>[],
  });

  final List<PlanWall> walls;
  final List<PlanOpening> openings;
  final List<PlanHanging> hanging;

  /// Desks and chairs: drawn, and nothing else. Empty when the project has none.
  final List<PlanItem> items;

  bool get isEmpty => walls.isEmpty;

  static const PlanSource none = PlanSource(
    walls: <PlanWall>[],
    openings: <PlanOpening>[],
    hanging: <PlanHanging>[],
  );
}

double _num(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? double.nan;
  return double.nan;
}

/// The walls the project holds, in the order the rows are in.
///
/// A row without both ends is not drawn: a wall in an invented place is worse
/// than a wall missing, and the walls screen is where a row that has no place
/// says so. A row with no length is a point and is not drawn either.
List<Map<String, dynamic>> wallRows(Project? p) {
  final Object? raw = p?.modules[kWallModule]?[kWallRowsKey];
  if (raw is! List) return <Map<String, dynamic>>[];
  return <Map<String, dynamic>>[
    for (final Object? r in raw)
      if (r is Map) Map<String, dynamic>.from(r),
  ];
}

List<Map<String, dynamic>> openingRows(Project? p) {
  final Object? raw = p?.modules[kWallModule]?[kOpeningRowsKey];
  if (raw is! List) return <Map<String, dynamic>>[];
  return <Map<String, dynamic>>[
    for (final Object? r in raw)
      if (r is Map) Map<String, dynamic>.from(r),
  ];
}

/// Read the project into what the drawing shows.
/// The furniture rows the project holds.
List<Map<String, dynamic>> itemRows(Project? p) {
  final Object? raw = p?.modules[kPlanModule]?[kItemRowsKey];
  if (raw is! List) return <Map<String, dynamic>>[];
  return <Map<String, dynamic>>[
    for (final Object? r in raw)
      if (r is Map) Map<String, dynamic>.from(r),
  ];
}

/// The distance measurements he put on the sheet.
///
/// A measurement used to be a reading that died with the tool: two taps and a
/// number, and the sheet forgot it the moment the tool went away. He asked for
/// the distance between two points to stay on the drawing, so it is a row now,
/// in the project like a wall or a chair.
const String kMeasureRowsKey = 'measures';

List<Map<String, dynamic>> measureRows(Project? p) {
  final Object? raw = p?.modules[kPlanModule]?[kMeasureRowsKey];
  if (raw is! List) return <Map<String, dynamic>>[];
  return <Map<String, dynamic>>[
    for (final Object? r in raw)
      if (r is Map) Map<String, dynamic>.from(r),
  ];
}

/// One saved measurement: the two points in metres, which is what the painter
/// draws and what the number on the sheet says.
class PlanMeasure {
  const PlanMeasure(this.a, this.b);

  final Offset a;
  final Offset b;

  double get lengthM => (b - a).distance;

  /// The rows read back as points. A row without both ends is skipped: a
  /// measurement in an invented place is worse than one that is missing.
  static List<PlanMeasure> of(Project? p) {
    final List<PlanMeasure> out = <PlanMeasure>[];
    for (final Map<String, dynamic> r in measureRows(p)) {
      final double ax = _num(r['ax']), ay = _num(r['ay']);
      final double bx = _num(r['bx']), by = _num(r['by']);
      if (ax.isNaN || ay.isNaN || bx.isNaN || by.isNaN) continue;
      out.add(PlanMeasure(Offset(ax, ay), Offset(bx, by)));
    }
    return out;
  }

  @override
  bool operator ==(Object other) =>
      other is PlanMeasure && other.a == a && other.b == b;

  @override
  int get hashCode => Object.hash(a, b);
}

PlanSource planSourceOf(Project? p) {
  final List<Map<String, dynamic>> rows = wallRows(p);
  final List<PlanWall> walls = <PlanWall>[];
  final List<PlanHanging> hanging = <PlanHanging>[];

  for (final Map<String, dynamic> r in rows) {
    final String id = '${r['id'] ?? ''}';
    final double x0 = _num(r['x0']), y0 = _num(r['y0']);
    final double x1 = _num(r['x1']), y1 = _num(r['y1']);
    if (id.isEmpty) continue;
    if (x0.isNaN || y0.isNaN || x1.isNaN || y1.isNaN) {
      hanging.add(PlanHanging(id, HangKind.notNumber));
      continue;
    }
    final Offset a = Offset(x0, y0), b = Offset(x1, y1);
    if ((b - a).distance < 1e-9) {
      hanging.add(PlanHanging(id, HangKind.noLength));
      continue;
    }
    final double t = _num(r['t']), h = _num(r['h']);
    final double level = _num(r['level']);
    walls.add(
      PlanWall(
        id: id,
        a: a,
        b: b,
        thicknessM: t.isNaN || t <= 0 ? 0.25 : t / 1000.0,
        heightM: h.isNaN || h <= 0 ? 3.0 : h / 1000.0,
        level: level.isNaN ? 0 : level.round(),
        designed: _num(r['pu']).isFinite ||
            _num(r['m2']).isFinite ||
            _num(r['m1']).isFinite,
      ),
    );
  }

  final Map<String, PlanWall> byId = <String, PlanWall>{
    for (final PlanWall w in walls) w.id: w,
  };

  final List<PlanOpening> openings = <PlanOpening>[];
  for (final Map<String, dynamic> r in openingRows(p)) {
    final String id = '${r['id'] ?? 'O'}';
    final String wallId = '${r['wallId'] ?? ''}';
    final double from = _num(r['from']);
    final double w = _num(r['width']);
    final double h = _num(r['height']);
    final double sill = _num(r['sill']);
    if (from.isNaN || w.isNaN || h.isNaN || sill.isNaN) {
      hanging.add(PlanHanging(id, HangKind.notNumber));
      continue;
    }
    final PlanWall? wall = byId[wallId];
    if (wall == null) {
      hanging.add(PlanHanging(id, HangKind.wallGone, wallId));
      continue;
    }
    // An opening that runs past the end of its wall is not drawn and is not
    // removed. It is the same rule the openings screen applies, in the same
    // words, and it is what happens when a wall is shortened on the drawing.
    if (from < -1e-9 || from + w > wall.lengthM + 1e-9) {
      hanging.add(PlanHanging(id, HangKind.outsideWall, wall.lengthM.toStringAsFixed(2)));
      continue;
    }
    openings.add(
      PlanOpening(
        id: id,
        wallId: wallId,
        fromM: from,
        widthM: w,
        heightM: h,
        sillM: sill,
        kind: '${r['kind'] ?? 'opening'}',
      ),
    );
  }

  final List<PlanItem> items = <PlanItem>[];
  for (final Map<String, dynamic> r in itemRows(p)) {
    final String id = '${r['id'] ?? ''}';
    final double x = _num(r['x']), y = _num(r['y']);
    final double w = _num(r['w']), d = _num(r['d']);
    final double a = _num(r['angle']);
    if (id.isEmpty || x.isNaN || y.isNaN) continue;
    items.add(
      PlanItem(
        id: id,
        kind: '${r['kind'] ?? 'item'}',
        at: Offset(x, y),
        angleDeg: a.isNaN ? 0 : a,
        wM: w.isNaN || w <= 0 ? 0.6 : w,
        dM: d.isNaN || d <= 0 ? 0.6 : d,
      ),
    );
  }

  return PlanSource(walls: walls, openings: openings, hanging: hanging, items: items);
}

/// How deep a piece of furniture goes into a wall's body, in metres. Zero when
/// it does not touch the wall at all.
///
/// Touching is not the same as going into: a bed pushed against a wall is a bed
/// against a wall, and a bed with its side inside the wall is a bed in a wall.
/// The difference is this number, and the drawing says which one it is instead
/// of colouring both.
double itemWallPenetration(PlanItem it, PlanWall w) {
  final double a = it.angleDeg * math.pi / 180;
  final Offset u = Offset(math.cos(a), math.sin(a));
  final Offset v = Offset(-math.sin(a), math.cos(a));
  final List<Offset> corners = <Offset>[
    it.at + u * (it.wM / 2) + v * (it.dM / 2),
    it.at + u * (it.wM / 2) - v * (it.dM / 2),
    it.at - u * (it.wM / 2) + v * (it.dM / 2),
    it.at - u * (it.wM / 2) - v * (it.dM / 2),
  ];

  final Offset ab = w.b - w.a;
  final double len = ab.distance;
  if (len < 1e-9) return 0;
  final Offset dir = ab / len;
  final Offset nrm = Offset(-dir.dy, dir.dx);
  final double half = w.thicknessM / 2;

  double deepest = 0;
  for (final Offset c in corners) {
    final Offset d = c - w.a;
    final double along = d.dx * dir.dx + d.dy * dir.dy;
    final double across = d.dx * nrm.dx + d.dy * nrm.dy;
    if (along < 0 || along > len) continue;
    final double into = half - across.abs();
    if (into > deepest && into > 1e-6) deepest = into;
  }
  // A piece long enough to cross the wall without any corner of it inside: the
  // two outlines cross, and the depth is the wall's own half thickness - the
  // piece is through it.
  for (var i = 0; i < 4; i++) {
    final Offset p1 = corners[i], p2 = corners[(i + 1) % 4];
    final Offset q1 = w.a + nrm * half, q2 = w.b + nrm * half;
    final Offset q3 = w.b - nrm * half, q4 = w.a - nrm * half;
    for (final (Offset, Offset) edge in <(Offset, Offset)>[(q1, q2), (q2, q3), (q3, q4), (q4, q1)]) {
      if (_crosses(p1, p2, edge.$1, edge.$2)) {
        if (half > deepest) deepest = half;
      }
    }
  }

  // A wall short enough to lie wholly on the piece: the wall's own corners are
  // the ones that are inside, and the penetration is the whole half thickness.
  for (final Offset c in <Offset>[w.a + nrm * half, w.a - nrm * half, w.b + nrm * half, w.b - nrm * half]) {
    final Offset d = c - it.at;
    final double x = d.dx * u.dx + d.dy * u.dy;
    final double y = d.dx * v.dx + d.dy * v.dy;
    if (x.abs() < it.wM / 2 - 1e-6 && y.abs() < it.dM / 2 - 1e-6) {
      if (half > deepest) deepest = half;
    }
  }
  return deepest;
}

/// True when the piece stands against a wall without going into it: it does not
/// penetrate, and it is within [tolM] of the wall's face. A bed against a wall
/// is a room; the same bed 50 mm inside the wall is a mistake.
bool itemAgainstWall(PlanItem it, PlanWall w, {double tolM = 0.03}) {
  if (itemWallPenetration(it, w) > 0) return false;
  final double a = it.angleDeg * math.pi / 180;
  final Offset u = Offset(math.cos(a), math.sin(a));
  final Offset v = Offset(-math.sin(a), math.cos(a));
  final double len = w.lengthM;
  if (len < 1e-9) return false;
  final Offset dir = (w.b - w.a) / len;
  final Offset nrm = Offset(-dir.dy, dir.dx);
  final double half = w.thicknessM / 2;
  for (final (double su, double sv) in <(double, double)>[(1, 1), (1, -1), (-1, 1), (-1, -1)]) {
    final Offset c = it.at + u * (su * it.wM / 2) + v * (sv * it.dM / 2);
    final Offset d = c - w.a;
    final double along = (d.dx * dir.dx + d.dy * dir.dy).clamp(0.0, len);
    final double across = (d.dx * nrm.dx + d.dy * nrm.dy).abs();
    final Offset onBand = w.a + dir * along + nrm * (across <= half ? across : half);
    if ((c - onBand).distance <= tolM) return true;
  }
  return false;
}

/// True when the piece is inside the wall rather than against it: a side of it
/// is in the wall's body by more than [tolM].
bool itemInsideWall(PlanItem it, PlanWall w, {double tolM = 0.02}) =>
    itemWallPenetration(it, w) > tolM;

/// Whether a door's swing runs into a piece of furniture.
///
/// A door opens: the quarter circle it sweeps is space nobody may put a bed in,
/// and a plan that draws a door opening through a bathtub is a plan in which the
/// door does not open. The swing is taken on the side the door is drawn on, and
/// the piece is measured against it in the piece's own frame.
bool itemInDoorSwing(PlanItem it, PlanWall w, PlanOpening o) {
  if (!o.isDoor) return false;
  final double len = w.lengthM;
  if (len < 1e-9) return false;
  final Offset dir = (w.b - w.a) / len;
  final Offset nrm = Offset(-dir.dy, dir.dx);
  final Offset hinge = w.a + dir * o.fromM;
  final double radius = o.widthM;
  final double a = it.angleDeg * math.pi / 180;
  final Offset u = Offset(math.cos(a), math.sin(a));
  final Offset v = Offset(-math.sin(a), math.cos(a));
  final Offset d = hinge - it.at;
  final double cx = d.dx * u.dx + d.dy * u.dy;
  final double cy = d.dx * v.dx + d.dy * v.dy;
  // The point of the piece nearest the hinge, back in the drawing's own frame.
  final double px = cx.clamp(-it.wM / 2, it.wM / 2);
  final double py = cy.clamp(-it.dM / 2, it.dM / 2);
  final Offset nearest = it.at + u * px + v * py;
  final Offset e = nearest - hinge;
  final double along = e.dx * dir.dx + e.dy * dir.dy;
  final double across = e.dx * nrm.dx + e.dy * nrm.dy;
  // The leaf sweeps the quarter between the wall it is hung on and the side it
  // opens into. A piece behind the hinge, or on the other side of the wall, is
  // not in the way of a door that does not go there.
  if (along < -0.02 || across < -0.02) return false;
  return e.distance <= radius;
}

/// One piece of a dimension chain: where it starts and ends along the wall, in
/// metres from the wall's own first end.
class DimSpan {
  const DimSpan(this.fromM, this.toM);
  final double fromM, toM;
  double get lengthM => toM - fromM;
}

/// The dimension chain of a wall: every point on it a dimension can be taken
/// from, in order, and the spans between them.
///
/// A plan without dimensions is not a drawing. The chain runs the wall's own
/// length and breaks it where something actually is: the two jambs of every
/// opening cut in it. The spans add up to the wall, and the wall's length is
/// taken from its own two ends - so a chain that does not add up is a chain that
/// is wrong, and it can be checked.
List<DimSpan> dimensionChain(PlanWall w, List<PlanOpening> openings) {
  final double len = w.lengthM;
  final List<double> cuts = <double>[0, len];
  for (final PlanOpening o in openings) {
    if (o.wallId != w.id) continue;
    final double a = o.fromM, b = o.fromM + o.widthM;
    if (a > 1e-9 && a < len - 1e-9) cuts.add(a);
    if (b > 1e-9 && b < len - 1e-9) cuts.add(b);
  }
  cuts.sort();
  final List<double> unique = <double>[];
  for (final double c in cuts) {
    if (unique.isEmpty || (c - unique.last).abs() > 1e-6) unique.add(c);
  }
  // A piece shorter than 5 mm is not a piece: nothing in a building is 3 mm
  // long, and a sliver between a door and the end of its wall is an artefact of
  // where the door was typed, not a length anybody builds or checks. The chain
  // divides at another point instead - the sliver joins the piece beside it, and
  // every number on the chain is a real one that adds up to the wall.
  const double minPiece = 0.005;
  final List<double> edges = <double>[unique.first];
  for (var i = 1; i < unique.length; i++) {
    // Exactly 5 mm is a piece: the comparison carries a sliver of slack so that
    // 8.000 - 7.995 is not read as 4.9999 mm and thrown away.
    if (unique[i] - edges.last + 1e-9 < minPiece) continue;
    edges.add(unique[i]);
  }
  // The last edge is always the far end of the wall: a sliver at that end joins
  // the piece before it rather than leaving the wall a few millimetres short.
  if ((edges.last - len).abs() > 1e-9) {
    if (edges.length == 1) {
      edges.add(len);
    } else if (len - edges.last < minPiece) {
      edges[edges.length - 1] = len;
    } else {
      edges.add(len);
    }
  }
  return <DimSpan>[
    for (var i = 1; i < edges.length; i++) DimSpan(edges[i - 1], edges[i]),
  ];
}

/// Where two runs cross, as a parameter along the first: [t] in 0..1, and
/// [u] along the second. Null when they are parallel or cross only outside one
/// of them - a wall that has to be extended to meet another is not a crossing.
({double t, double u, Offset at})? crossingOf(Offset a, Offset b, Offset ca, Offset cb) {
  final ({double t, double u, Offset at})? x = crossingOfLines(a, b, ca, cb);
  if (x == null) return null;
  if (x.t < -1e-9 || x.t > 1 + 1e-9 || x.u < -1e-9 || x.u > 1 + 1e-9) return null;
  return x;
}

/// Where two runs would meet if their lines went on: [t] along the first run
/// (outside 0..1 when it has to be extended to get there) and [u] along the
/// second. Null when the lines are parallel.
({double t, double u, Offset at})? crossingOfLines(Offset a, Offset b, Offset ca, Offset cb) {
  final Offset d1 = b - a, d2 = cb - ca;
  final double den = d1.dx * d2.dy - d1.dy * d2.dx;
  if (den.abs() < 1e-12) return null;
  final Offset w = ca - a;
  final double t = (w.dx * d2.dy - w.dy * d2.dx) / den;
  final double u = (w.dx * d1.dy - w.dy * d1.dx) / den;
  return (t: t, u: u, at: a + d1 * t);
}

/// The run [a]-[b] grown until it reaches the boundary [ca]-[cb], at the end
/// nearest [tap].
///
/// The growth is a change to the row, so the length in the project is the length
/// on the drawing. It only ever grows the end he tapped: a wall that got longer
/// at the other end would be a wall he did not touch getting a new length, and a
/// length nobody asked for is a length nobody checked.
///
/// Refused, with nothing written: the two lines are parallel, the meeting point
/// is off the end of the boundary wall (the wall would grow past the wall it is
/// growing to), or the wall already reaches it - that is a trim, not an extend.
({Offset a, Offset b})? extendRunToBoundary({
  required Offset a,
  required Offset b,
  required Offset ca,
  required Offset cb,
  required Offset tap,
}) {
  final ({double t, double u, Offset at})? x = crossingOfLines(a, b, ca, cb);
  if (x == null) return null;
  // The meeting has to be on the boundary wall itself, not on the line it lies
  // on: extending past the wall it grows to is not a join.
  if (x.u < -1e-9 || x.u > 1 + 1e-9) return null;
  final bool atStart = (tap - a).distance <= (tap - b).distance;
  if (atStart) {
    // The first end goes out to the meeting point, which has to be behind it.
    if (x.t > -1e-9) return null;
    if ((x.at - a).distance < 0.05) return null;
    return (a: x.at, b: b);
  }
  if (x.t < 1 + 1e-9) return null;
  if ((x.at - b).distance < 0.05) return null;
  return (a: a, b: x.at);
}

/// The run [a]-[b] cut back to the boundary [ca]-[cb], with the part on the
/// side of [tap] taken away.
///
/// The cut is the crossing point itself, so the wall's row ends where the two
/// walls meet: the part that goes is gone from the project, not hidden on the
/// screen. A wall trimmed in the view and whole in the data would be counted
/// whole in the quantities, drawn whole on the sheet and exported whole to the
/// DXF - three answers where there is one wall.
///
/// Null when there is nothing to cut: the two do not cross inside both of them,
/// the crossing is already the end he tapped from, or what is left is too short
/// to be a wall.
({Offset a, Offset b})? trimRunToBoundary({
  required Offset a,
  required Offset b,
  required Offset ca,
  required Offset cb,
  required Offset tap,
}) {
  final ({double t, double u, Offset at})? x = crossingOf(a, b, ca, cb);
  if (x == null) return null;
  final Offset d = b - a;
  final double l2 = d.distanceSquared;
  if (l2 < 1e-12) return null;
  // Which side of the crossing the finger is on decides which piece goes.
  final double tTap = ((tap - a).dx * d.dx + (tap - a).dy * d.dy) / l2;
  final Offset cut = x.at;
  if (tTap < x.t) {
    // He tapped the first piece: the wall now starts at the crossing.
    if ((cut - a).distance < 0.05) return null;
    if ((b - cut).distance < 0.05) return null;
    return (a: cut, b: b);
  }
  if ((b - cut).distance < 0.05) return null;
  if ((cut - a).distance < 0.05) return null;
  return (a: a, b: cut);
}

/// A run moved sideways by [distanceM], on the side of the wall's own left
/// (looking from its first end to its second) when [left] is true.
///
/// The offset is a new wall, not a moved one: it keeps the original's length and
/// direction, and it carries none of its openings - an opening is measured along
/// the wall it was cut in, and a wall that did not exist when the door was drawn
/// has no door in it.
(Offset, Offset) offsetRun(Offset a, Offset b, double distanceM, {bool left = true}) {
  final Offset ab = b - a;
  final double len = ab.distance;
  if (len < 1e-9) return (a, b);
  final Offset dir = ab / len;
  // The plan is drawn with y up the page, the way a drawing is, so a wall
  // running to the right has its left side at +y: the normal turned a quarter
  // turn anticlockwise. This is the wall's own left, the side his left hand is
  // on walking from its first end to its second - not the left of the screen.
  final Offset nrm = left ? Offset(-dir.dy, dir.dx) : Offset(dir.dy, -dir.dx);
  return (a + nrm * distanceM, b + nrm * distanceM);
}

/// The next furniture name: D1, D2 ... for desks, C1, C2 ... for chairs.
String nextItemId(List<Map<String, dynamic>> rows, String prefix) {
  var n = 1;
  final Set<String> taken = <String>{for (final Map<String, dynamic> r in rows) '${r['id']}'};
  while (taken.contains('$prefix$n')) {
    n++;
  }
  return '$prefix$n';
}

/// One furniture row. `angle` is degrees anticlockwise; nothing computes it.
Map<String, dynamic> itemRow({
  required String id,
  required String kind,
  required Offset at,
  double angleDeg = 0,
  double wM = 0.6,
  double dM = 0.6,
}) => <String, dynamic>{
  'id': id,
  'kind': kind,
  'x': at.dx,
  'y': at.dy,
  'angle': angleDeg,
  'w': wM,
  'd': dM,
};

/// The rows with [row] written in place of the row of the same name, or added.
List<Map<String, dynamic>> withItemRow(
  List<Map<String, dynamic>> rows,
  Map<String, dynamic> row,
) {
  final List<Map<String, dynamic>> out = <Map<String, dynamic>>[
    for (final Map<String, dynamic> r in rows) if ('${r['id']}' == '${row['id']}') row else r,
  ];
  if (!out.any((Map<String, dynamic> r) => '${r['id']}' == '${row['id']}')) out.add(row);
  return out;
}

List<Map<String, dynamic>> withoutItemRow(List<Map<String, dynamic>> rows, String id) =>
    <Map<String, dynamic>>[
      for (final Map<String, dynamic> r in rows) if ('${r['id']}' != id) r,
    ];

/// The next wall name the project has not used: W1, W2, ... The name is the
/// project's, not the drawing's, so a wall drawn here is the wall the walls
/// screen prints.
String nextWallId(List<Map<String, dynamic>> rows) {
  var n = 1;
  final Set<String> taken = <String>{for (final Map<String, dynamic> r in rows) '${r['id']}'};
  while (taken.contains('W$n')) {
    n++;
  }
  return 'W$n';
}

/// A copy of a wall, placed with its middle on [at].
///
/// The copy keeps the source's length, angle, thickness, height and storey -
/// a copy that changed the thickness would be a different wall, and the point
/// of the tool is the same wall somewhere else. The name is new, and the row
/// it produces is the source's own row with new ends, so a wall whose row never
/// carried a thickness has a copy whose row never carries one either: the copy
/// must not turn the app's 250 mm into the engineer's.
Map<String, dynamic>? wallCopyRow(
  List<Map<String, dynamic>> rows,
  String sourceId,
  Offset at,
) {
  final int i = rows.indexWhere((Map<String, dynamic> r) => '${r['id']}' == sourceId);
  if (i < 0) return null;
  final Map<String, dynamic> r = rows[i];
  final double x0 = _num(r['x0']), y0 = _num(r['y0']);
  final double x1 = _num(r['x1']), y1 = _num(r['y1']);
  if (!x0.isFinite || !y0.isFinite || !x1.isFinite || !y1.isFinite) return null;
  final Offset a = Offset(x0, y0), b = Offset(x1, y1);
  if ((b - a).distance < 1e-9) return null;
  final Offset shift = at - (a + b) / 2;
  final Offset na = a + shift, nb = b + shift;
  final Map<String, dynamic> row = Map<String, dynamic>.from(r);
  row['id'] = nextWallId(rows);
  row['x0'] = na.dx;
  row['y0'] = na.dy;
  row['x1'] = nb.dx;
  row['y1'] = nb.dy;
  return row;
}

/// One wall row, as the project stores it. Numbers in metres on the plan and in
/// millimetres on the row, which is the sheet's own unit.
Map<String, dynamic> wallRow({
  required String id,
  required Offset a,
  required Offset b,
  double thicknessMm = 250,
  double heightMm = 3000,
  int level = 0,
}) => <String, dynamic>{
  'id': id,
  'x0': a.dx,
  'y0': a.dy,
  'x1': b.dx,
  'y1': b.dy,
  't': thicknessMm,
  'h': heightMm,
  'level': level,
};

/// The rows with [row] written in place of the row of the same name, or added.
///
/// A wall keeps its name when it moves: the openings cut into it name it, the
/// schedule prints it, and a move that renamed the wall would leave every
/// opening pointing at a wall that no longer exists.
List<Map<String, dynamic>> withWallRow(
  List<Map<String, dynamic>> rows,
  Map<String, dynamic> row,
) {
  final List<Map<String, dynamic>> out = <Map<String, dynamic>>[
    for (final Map<String, dynamic> r in rows) if ('${r['id']}' == '${row['id']}') row else r,
  ];
  if (!out.any((Map<String, dynamic> r) => '${r['id']}' == '${row['id']}')) {
    out.add(row);
  }
  return out;
}

/// The rows without the wall named [id]. Its openings are left where they are:
/// they become hanging rows that say which wall went, and the building stops
/// carrying them. Removing them here would be the app deleting what he typed.
List<Map<String, dynamic>> withoutWallRow(List<Map<String, dynamic>> rows, String id) =>
    <Map<String, dynamic>>[
      for (final Map<String, dynamic> r in rows) if ('${r['id']}' != id) r,
    ];

/// Whether the segment a→b crosses the segment c→d.
bool _crosses(Offset a, Offset b, Offset c, Offset d) {
  double cross(Offset o, Offset p, Offset q) =>
      (p.dx - o.dx) * (q.dy - o.dy) - (p.dy - o.dy) * (q.dx - o.dx);
  final double d1 = cross(c, d, a), d2 = cross(c, d, b);
  final double d3 = cross(a, b, c), d4 = cross(a, b, d);
  // A point exactly on the line is touching, not crossing: a piece pushed up
  // against a wall shares an edge with it, and a shared edge is not a hole.
  return d1 * d2 < 0 && d3 * d4 < 0;
}
