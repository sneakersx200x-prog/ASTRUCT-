// What one drawn wall is made of: its own length, its storey height, its own
// openings taken out of it, and the brick that fills what is left.
//
// The building-level takeoff beside this file (`wall_quantities.dart`) measures
// the perimeter and takes the openings as a percentage of the wall, because the
// old workbook had no drawing to read them from. A wall that is drawn has its
// openings in the project, at their sizes and their places, and a percentage of
// a wall whose door is 1.40 m wide is a number about no wall at all.
//
// So the two live side by side and each row says which one it came from. A
// project with drawn walls and walls that are only a perimeter carries both, and
// the two are printed as two, never summed into one number with no source.
import 'dart:math' as math;

import '../../input/materials/material_tables.dart';

/// One wall as it is drawn: a line, a thickness, a height, and its openings.
class DrawnWall {
  const DrawnWall({
    required this.id,
    required this.lengthM,
    required this.heightM,
    required this.thicknessM,
    this.openings = const <DrawnOpening>[],
  });

  final String id;
  final double lengthM;

  /// The clear height the wall stands: the storey height, or the height the row
  /// itself states. Never a default: a wall with no height has no area.
  final double heightM;
  final double thicknessM;
  final List<DrawnOpening> openings;
}

/// An opening in a wall, measured along the wall from its first end.
class DrawnOpening {
  const DrawnOpening({
    required this.id,
    required this.fromM,
    required this.widthM,
    required this.heightM,
    this.sillM = 0,
  });

  final String id;

  /// Where the opening starts, metres along the wall from its first end.
  final double fromM;
  final double widthM;
  final double heightM;
  final double sillM;

  double get toM => fromM + widthM;
  double get areaM2 => widthM * heightM;
}

/// What an opening is wrong about, or null when it is inside its wall.
///
/// An opening that runs past the end of its wall, or starts before it, or rises
/// above the wall's height, is not a hole in that wall: it is a door hanging in
/// the air. It is named, not deducted - deducting it would take area off a wall
/// that never had it.
String? openingOutside(DrawnWall wall, DrawnOpening o) {
  if (o.widthM <= 0 || o.heightM <= 0) return 'has no size';
  if (o.fromM < -1e-9) return 'starts before the wall does';
  if (o.toM > wall.lengthM + 1e-9) return 'runs past the end of the wall';
  if (o.sillM < -1e-9) return 'starts below the wall';
  if (o.sillM + o.heightM > wall.heightM + 1e-9) return 'rises above the wall';
  return null;
}

/// One wall's takeoff, and where every number in it came from.
class WallTakeoffRow {
  const WallTakeoffRow({
    required this.wallId,
    required this.source,
    required this.lengthM,
    required this.heightM,
    required this.thicknessM,
    required this.grossAreaM2,
    required this.openingAreaM2,
    required this.netAreaM2,
    required this.volumeM3,
    required this.bricks,
    required this.mortarM3,
    required this.courses,
    required this.weightKN,
    this.notes = const <String>[],
  });

  final String wallId;

  /// `drawn` or `percentage`: the row says which measure made it, so two
  /// methods in one project are two answers that can be read apart.
  final String source;

  final double lengthM;
  final double heightM;
  final double thicknessM;
  final double grossAreaM2;
  final double openingAreaM2;
  final double netAreaM2;
  final double volumeM3;
  final double bricks;
  final double mortarM3;

  /// The number of courses up the wall: the brick and its joint, not the brick.
  final double courses;

  /// The wall's own weight, kN, from the brick's density. Null when the brick
  /// carries no density: a weight nobody stated is not a weight.
  final double? weightKN;

  /// What the screen has to say about this wall, in the order it happened.
  final List<String> notes;
}

/// The takeoff of every wall a project holds, drawn and by percentage.
class WallTakeoff {
  const WallTakeoff({
    required this.rows,
    required this.brick,
    required this.problems,
  });

  final List<WallTakeoffRow> rows;
  final BrickType brick;

  /// Openings that are not in the wall they name, by wall and opening id. Named
  /// here rather than deducted: a hole outside its wall is a mistake to fix,
  /// not a hole.
  final List<String> problems;

  Iterable<WallTakeoffRow> get drawn =>
      rows.where((WallTakeoffRow r) => r.source == 'drawn');

  Iterable<WallTakeoffRow> get byPercentage =>
      rows.where((WallTakeoffRow r) => r.source == 'percentage');

  double get netAreaM2 => rows.fold(0, (double s, WallTakeoffRow r) => s + r.netAreaM2);
  double get volumeM3 => rows.fold(0, (double s, WallTakeoffRow r) => s + r.volumeM3);
  double get bricks => rows.fold(0, (double s, WallTakeoffRow r) => s + r.bricks);
  double get mortarM3 => rows.fold(0, (double s, WallTakeoffRow r) => s + r.mortarM3);
  double? get weightKN {
    double sum = 0;
    for (final WallTakeoffRow r in rows) {
      if (r.weightKN == null) return null;
      sum += r.weightKN!;
    }
    return sum;
  }
}

/// The walls a project has drawn, in the takeoff's own shape.
///
/// The plan already holds each wall's ends, its height, its thickness and its
/// openings with the distance along the wall - the takeoff's input is the same
/// drawing, so nothing here measures anything twice. The brick's own width wins
/// over the row's thickness when a brick is given, because a wall built of a
/// 200 mm block is 200 mm thick whatever the row was drawn at.
List<DrawnWall> drawnWallsOf(
  Iterable<({String id, double lengthM, double heightM, double thicknessM})> walls,
  Iterable<({String id, String wallId, double fromM, double widthM, double heightM, double sillM})> openings, {
  BrickType? brick,
}) => <DrawnWall>[
  for (final w in walls)
    DrawnWall(
      id: w.id,
      lengthM: w.lengthM,
      heightM: w.heightM,
      thicknessM: brick != null ? brick.widthMm / 1000 : w.thicknessM,
      openings: <DrawnOpening>[
        for (final o in openings)
          if (o.wallId == w.id)
            DrawnOpening(
              id: o.id,
              fromM: o.fromM,
              widthM: o.widthM,
              heightM: o.heightM,
              sillM: o.sillM,
            ),
      ],
    ),
];

/// The takeoff of the walls that are drawn, in the brick the project states.
///
/// [brick] carries the size and the type: the thickness of the wall is the
/// brick's own width, so a project that changes from a 25x12x6 red brick to a
/// 20x10x6 cement block changes the wall's thickness and its weight, and no
/// screen has to be told twice.
WallTakeoff wallTakeoffOf({
  required List<DrawnWall> walls,
  required BrickType brick,
  double wastePercent = 0,
}) {
  final List<WallTakeoffRow> rows = <WallTakeoffRow>[];
  final List<String> problems = <String>[];

  for (final DrawnWall w in walls) {
    final List<String> notes = <String>[];
    double openingArea = 0;
    for (final DrawnOpening o in w.openings) {
      final String? why = openingOutside(w, o);
      if (why != null) {
        problems.add('${w.id}/${o.id} $why');
        continue;
      }
      openingArea += o.areaM2;
    }

    final double thicknessM = brick.widthMm / 1000;
    final double gross = w.lengthM * w.heightM;
    final double net = math.max(gross - openingArea, 0);
    final double volume = net * thicknessM;
    final double moduleM3 = brick.moduleMm3 / 1e9;
    final double bricks = moduleM3 > 0 ? volume / moduleM3 * (1 + wastePercent / 100) : 0;
    final double mortar = volume * (1 - brick.solidFraction);
    final double courseHeightM = (brick.heightMm + brick.jointMm) / 1000;
    final double courses = courseHeightM > 0 ? w.heightM / courseHeightM : 0;

    if (w.thicknessM > 0 && (w.thicknessM - thicknessM).abs() > 0.005) {
      notes.add(
        'the wall is drawn ${(w.thicknessM * 1000).round()} mm and the brick is '
        '${brick.widthMm.round()} mm: the takeoff is on the brick',
      );
    }
    if (openingArea > gross + 1e-9) {
      notes.add('the openings are larger than the wall');
    }

    rows.add(
      WallTakeoffRow(
        wallId: w.id,
        source: 'drawn',
        lengthM: w.lengthM,
        heightM: w.heightM,
        thicknessM: thicknessM,
        grossAreaM2: gross,
        openingAreaM2: openingArea,
        netAreaM2: net,
        volumeM3: volume,
        bricks: bricks,
        mortarM3: mortar,
        courses: courses,
        weightKN: brick.densityKnM3 > 0 ? volume * brick.densityKnM3 : null,
        notes: notes,
      ),
    );
  }

  return WallTakeoff(rows: rows, brick: brick, problems: problems);
}

/// The walls that are not drawn: the building's perimeter at a stated height,
/// with the openings at the rate the sheet states. Its row says `percentage`,
/// so it is never read as a drawing.
WallTakeoffRow percentageWallRow({
  required String id,
  required double perimeterM,
  required double heightM,
  required double thicknessM,
  required double openingsPercent,
  required BrickType brick,
  double wastePercent = 0,
}) {
  final double gross = perimeterM * heightM;
  final double openingArea = gross * openingsPercent / 100;
  final double net = math.max(gross - openingArea, 0);
  final double volume = net * thicknessM;
  final double moduleM3 = brick.moduleMm3 / 1e9;
  return WallTakeoffRow(
    wallId: id,
    source: 'percentage',
    lengthM: perimeterM,
    heightM: heightM,
    thicknessM: thicknessM,
    grossAreaM2: gross,
    openingAreaM2: openingArea,
    netAreaM2: net,
    volumeM3: volume,
    bricks: moduleM3 > 0 ? volume / moduleM3 * (1 + wastePercent / 100) : 0,
    mortarM3: volume * (1 - brick.solidFraction),
    courses: brick.heightMm + brick.jointMm > 0
        ? heightM / ((brick.heightMm + brick.jointMm) / 1000)
        : 0,
    weightKN: brick.densityKnM3 > 0 ? volume * brick.densityKnM3 : null,
    notes: const <String>['not drawn: the openings are a percentage of the wall'],
  );
}
