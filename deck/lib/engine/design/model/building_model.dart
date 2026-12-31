// The project model: the one place the geometry and the loads live, so every
// screen reads the same numbers and no screen keeps its own copy.
//
// It starts from what his workbook actually carries: a grid of spans in two
// directions, and a column at each intersection. What his file does not carry
// is connectivity, so the tributary area is computed here by geometry, and the
// area his schedule states for each column is kept beside it as the check.

import 'member_keys.dart';
import 'dart:math' as math;

import 'axis_names.dart';

import '../../input/project/project.dart';
import '../../input/project/project_inputs.dart';
import '../loads/beam_loads.dart';
import '../loads/combination_engine.dart' show LoadCombinations;
import '../loads/gravity_combination.dart';
import '../../input/project/site_geometry.dart';
import '../slab/slab_load_distribution.dart';
import '../layout/layout_engine.dart';
import '../../input/loads/load_model.dart';
import '../../input/dimensions.dart';

class ColumnNode {
  const ColumnNode({
    required this.id,
    required this.i,
    required this.j,
    required this.xM,
    required this.yM,
    required this.tributaryM2,
    required this.kind,
    this.fromFloor = 1,
    this.toFloor,
  });

  final String id;
  final int i, j; // grid index in X and Y
  final double xM, yM; // position, metres
  final double tributaryM2; // computed by geometry, not read from a file
  final String kind; // corner, edge, interior

  /// The floors this column stands on, counted from the ground, and the last
  /// one, or null for every floor above [fromFloor].
  ///
  /// A column under a hole that starts at the third floor stands on the two
  /// below it and is gone above. Before the range existed the column was
  /// removed from every floor, which took its footing with it.
  final int fromFloor;
  final int? toFloor;

  bool get isCorner => kind == 'corner';
  bool get isEdge => kind == 'edge';

  bool standsOn(int floor) =>
      floor >= fromFloor && (toFloor == null || floor <= toFloor!);

  /// How many floors of a [buildingFloors]-storey building it stands on.
  int floorCount(int buildingFloors) {
    final last = toFloor == null || toFloor! > buildingFloors
        ? buildingFloors
        : toFloor!;
    return last < fromFloor ? 0 : last - fromFloor + 1;
  }
}

class PanelNode {
  const PanelNode({
    required this.id,
    required this.i,
    required this.j,
    required this.x0,
    required this.x1,
    required this.y0,
    required this.y1,
    required this.areaM2,
    required this.loadAreaM2,
    required this.loadKN,
  });
  final String id;
  final int i, j;
  final double x0, x1, y0, y1;
  final double areaM2;

  /// The part of the bay that has slab in it: the bay less the openings that
  /// fall inside it. A hole is not floor, and the load over it is not carried
  /// by anything. Equal to [areaM2] on a bay with no hole.
  final double loadAreaM2;

  /// What the panel carries, or null while the project has no design load: a
  /// panel with a load of zero would print as a panel carrying nothing.
  final double? loadKN;
}

class BeamNode {
  const BeamNode({
    required this.id,
    required this.axis,
    required this.startM,
    required this.spanM,
    required this.tributaryWidthM,
    required this.lineLoadKNm,
    this.slabMomentKNm,
    this.slabShearKNm,
    this.fromPanels = false,
    this.endIsFree = false,
  });
  final String id;
  final String axis;

  /// Where the span begins on its line, in metres from the grid origin: the
  /// position of the column it rests on at its first end.
  ///
  /// It is not always a grid line. When a column is missing the beam runs on
  /// to the next column that exists, so this is the position of a support and
  /// not a multiple of the spans.
  final double startM;
  final double spanM;
  final double tributaryWidthM;

  /// The load that reaches the frame and the columns, kN/m: his Beams!Q, the
  /// shear-equivalent share of the panels beside this span. It is the share
  /// rather than the tributary width times the areal load, because the slab is
  /// two-way and the full tributary in both directions counts the floor twice.
  ///
  /// Null while the project has no design load.
  final double? lineLoadKNm;

  /// His Beams!P on this span, the moment-equivalent share, which is what the
  /// beam's moment is designed on. Null with [lineLoadKNm].
  final double? slabMomentKNm;

  /// His Beams!Q on this span, the same number as [lineLoadKNm] where both are
  /// computed, kept so the shear side reads the rule directly.
  final double? slabShearKNm;

  /// False when no panel touches the span: the shares are then absent rather
  /// than zero, and a caller can say the line carries no slab.
  final bool fromPanels;

  /// True when this span's far end is free: the beam hangs off the column at
  /// [startM] and nothing stands under its other end.
  ///
  /// A cantilever solved as a span between two supports takes wL^2/8 at
  /// mid-span instead of wL^2/2 at the root, and the quantity measure deducts a
  /// column that is not there. The line's spans are built between the columns,
  /// so this is true only for a span the model added on purpose.
  final bool endIsFree;

  /// Where the span ends on its line, in metres from the grid origin: the
  /// position of the column at its second end.
  double get endM => startM + spanM;

  /// The moment a fully loaded simple span carries, w L² / 8, which is the
  /// number the beam design will start from. Null with the line load.
  double? get simpleMomentKNm {
    // The moment is designed on his P, not on the shear share that reaches the
    // columns: two different equivalent loads for two different jobs.
    final w = slabMomentKNm ?? lineLoadKNm;
    return w == null ? null : w * spanM * spanM / 8;
  }
}

/// A wall the project holds: a straight run in plan, the thickness it stands
/// at, and how high it goes.
///
/// The model carries no size for walls yet, so [BuildingModel.walls] is null
/// until something fills it. Nothing here invents a wall: a screen that draws
/// walls draws the ones the project has, and a model without them draws none.
class WallNode {
  const WallNode({
    required this.id,
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
    required this.thicknessM,
    required this.heightM,
    this.level = 0,
    this.qUKn,
    this.puKn,
    this.m2Knm,
    this.m1Knm,
    this.seismicWall,
  });

  final String id;

  /// The run, in plan, in metres: from (x0, y0) to (x1, y1). A wall is axis
  /// aligned, so one of the two differences is zero.
  final double x0, y0, x1, y1;
  final double thicknessM;
  final double heightM;

  /// The storey the wall stands on, 0 for the ground storey. The plan draws a
  /// wall on a level and the model kept only its place in plan: a wall on the
  /// fifth storey then took the ground storey's shear, which is a design for a
  /// building that does not exist.
  final int level;

  /// The loads the analysis puts on this wall, and whether it is part of the
  /// seismic-resisting system. Null is nobody having entered them - not a zero:
  /// a wall designed on a zero shear is a wall whose shear check passes on
  /// nothing, and a wall on a zero moment has no moment route at all.
  ///
  /// They sit on the wall and not on the project because they are per wall: two
  /// walls of one building do not carry one shear between them.
  final double? qUKn;
  final double? puKn;
  final double? m2Knm;
  final double? m1Knm;

  /// cl 6-8-1: null when nobody has said, which is not the same as false.
  final bool? seismicWall;

  /// The same wall with the loads the project holds for it. Null arguments
  /// leave the wall as it was: a field the engineer has not entered stays null,
  /// and a null is not a zero.
  WallNode withLoads({
    double? qUKn,
    double? puKn,
    double? m2Knm,
    double? m1Knm,
    bool? seismicWall,
  }) =>
      WallNode(
        id: id,
        x0: x0,
        y0: y0,
        x1: x1,
        y1: y1,
        thicknessM: thicknessM,
        heightM: heightM,
        level: level,
        qUKn: qUKn ?? this.qUKn,
        puKn: puKn ?? this.puKn,
        m2Knm: m2Knm ?? this.m2Knm,
        m1Knm: m1Knm ?? this.m1Knm,
        seismicWall: seismicWall ?? this.seismicWall,
      );
}

/// A footing the project holds: where it sits in plan, and the footprint and
/// depth it was designed to.
///
/// As with walls, this is null on a model that has no footings rather than a
/// made-up default, so a drawing can say what it does not know.
class FootingNode {
  const FootingNode({
    required this.id,
    required this.xM,
    required this.yM,
    required this.widthM,
    required this.lengthM,
    required this.depthM,
    this.columnId,
    this.columnBMm,
    this.columnHMm,
  });

  final String id;

  /// The column this footing resolves to, or null when its own code names a
  /// column the model does not have. The field exists so that anything
  /// downstream can tell "no column" from "wrong place" without re-parsing a
  /// code string, and a pad with no column is not drawn at all.
  final String? columnId;

  /// The centre of the footing, in plan, in metres.
  final double xM, yM;
  final double widthM, lengthM, depthM;

  /// The section of the column it stands under, in mm, or null when the design
  /// did not state one. A foundation plan draws the column inside the pad: a
  /// pad with no column on it does not say where the column goes, and the man
  /// setting out has a rectangle and a grid line and nothing to put between
  /// them.
  final double? columnBMm;
  final double? columnHMm;

  double get x0 => xM - widthM / 2;
  double get x1 => xM + widthM / 2;
  double get y0 => yM - lengthM / 2;
  double get y1 => yM + lengthM / 2;
}

/// A hole in the floors: a light well, a stair shaft, a riser shaft.
///
/// It belongs to the building and not to the site: the ground has no hole in
/// it, the floors do. The polygon is in the site's own coordinates, the floors
/// it opens through are counted from the ground, and its [id] is the key an
/// edit holds on to - matching a hole by its corners breaks the first time a
/// corner moves.
class BuildingOpening {
  const BuildingOpening({
    required this.id,
    required this.points,
    required this.fromFloor,
    this.toFloor,
    this.kind = OpeningKind.lightwell,
  });

  final String id;

  /// The hole in plan, in the site's metres, counter-clockwise.
  final List<(double, double)> points;
  final int fromFloor;

  /// The last floor it opens through, or null for every floor above
  /// [fromFloor]. Null rather than a sentinel like 999: a floor count is his.
  final int? toFloor;
  final OpeningKind kind;

  bool covers(int floor) =>
      floor >= fromFloor && (toFloor == null || floor <= toFloor!);

  /// The last floor it opens through in a [buildingFloors]-storey building.
  int lastFloor(int buildingFloors) =>
      toFloor == null || toFloor! > buildingFloors ? buildingFloors : toFloor!;

  /// The hole as geometry: the polygon the area and the column tests read. The
  /// stored points are pairs so the project file carries no class of ours.
  List<SitePoint> get polygon => [
        for (final p in points) SitePoint(p.$1, p.$2),
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'points': [
          for (final p in points) [p.$1, p.$2],
        ],
        'fromFloor': fromFloor,
        'toFloor': toFloor,
        'kind': kind.name,
      };

  static BuildingOpening fromJson(Map<String, dynamic> j) => BuildingOpening(
        id: j['id'] as String,
        points: [
          for (final p in (j['points'] as List))
            (((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()),
        ],
        fromFloor: (j['fromFloor'] as num).toInt(),
        toFloor: (j['toFloor'] as num?)?.toInt(),
        kind: switch (j['kind']) {
          'stair' => OpeningKind.stair,
          'shaft' => OpeningKind.shaft,
          _ => OpeningKind.lightwell,
        },
      );
}

/// A member the plan drew: the run it makes between two columns.
///
/// The grid's beams are generated from the spans, one per bay per line. This is
/// the other kind: a member whose ends are where he put them, which is what a
/// column off the grid needs to be reachable at all.
class DrawnBeam {
  const DrawnBeam({
    required this.id,
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
  });

  final String id;
  final double x0, y0, x1, y1;
}

/// A column the plan placed by hand: where it stands and the ground it carries.
///
/// It is a column of the building - the drawing places it, the 3D draws it and
/// the footing schedule sees it - but it is not in [BuildingModel.columns],
/// because that list is the grid and every entry in it has a frame. A column
/// off the grid has no frame, and the column engine reads one from the grid
/// indices; giving it the nearest frame would be the app choosing which frame
/// carries his column.
class DrawnColumn {
  const DrawnColumn({
    required this.id,
    required this.xM,
    required this.yM,
    required this.cellM2,
    required this.kind,
  });

  final String id;
  final double xM, yM;

  /// The area of its cell: the plot closer to this column than to any other.
  final double cellM2;

  /// corner, edge or interior, read from where it stands on the plot.
  final String kind;
}

enum OpeningKind { lightwell, stair, shaft }

class BuildingModel {
  /// A building for a test: the reference building's loads, the app's opening
  /// geometry, by name.
  ///
  /// The production constructor refuses a model handed no loads, because a
  /// building designed on another building's loads is a wrong number that reads
  /// as a real one. A test that wants a known building to measure something
  /// else says so here, and `no_for_tests_in_lib_test` holds this name to
  /// `test/`: a call in `lib` would put the same fallback back into the app
  /// under a name that sounds like it belongs to tests.
  factory BuildingModel.forTests({
    List<double>? xSpans,
    List<double>? ySpans,
    double? designLoadKnm2,
    double? roofTanSlope,
    LoadModel? loads,
    int? floors,
    double storeyHeightM = 3.1,
    List<double>? storeyHeights,
    double columnSideM = kColumnSideM,
    double beamWidthM = kBeamWidthM,
    double? slabThicknessM,
    int? stairI,
    int? stairJ,
    List<WallNode>? walls,
    Map<String, (double, double)> columnSectionsMm = const <String, (double, double)>{},
    Map<String, double> beamOverhangsM = const <String, double>{},
    List<FootingNode>? footings,
    SiteModel? site,
    List<BuildingOpening> openings = const <BuildingOpening>[],
    List<ColumnNode>? explicitColumns,
    List<DrawnColumn>? drawnColumns,
    List<DrawnBeam>? drawnBeams,
    ProjectInputs? inputs,
  }) => BuildingModel(
    xSpans: xSpans,
    ySpans: ySpans,
    designLoadKnm2: designLoadKnm2,
    roofTanSlope: roofTanSlope,
    loads: loads ?? LoadModel.reference(),
    floors: floors,
    storeyHeightM: storeyHeightM,
    storeyHeights: storeyHeights,
    columnSideM: columnSideM,
    beamWidthM: beamWidthM,
    slabThicknessM: slabThicknessM,
    stairI: stairI,
    stairJ: stairJ,
    walls: walls,
    columnSectionsMm: columnSectionsMm,
    beamOverhangsM: beamOverhangsM,
    footings: footings,
    site: site,
    openings: openings,
    explicitColumns: explicitColumns,
    drawnColumns: drawnColumns,
    drawnBeams: drawnBeams,
    // The bracing, stated. A fixture that does not say whether its building is
    // braced leaves the column engine with `BraceState.unknown`, and unknown is
    // not a licence to design: every column refuses, and the footing set that
    // stands on those columns comes back empty. That is right for a project
    // nobody answered for and wrong for a fixture, which is a building this
    // app is meant to design. Unbraced is the answer that needs no claim about
    // walls: a frame with nothing stated to brace it is a moment frame.
    inputs: inputs ?? ProjectInputs(project: _fixtureProject()),
  );

  BuildingModel({
    List<double>? xSpans,
    List<double>? ySpans,
    // Deprecated in practice, and kept only until BuildingModel is next opened
    // for its own sake: the model's loads are the one source of the design
    // load, and a number handed in here is checked against them rather than
    // used. A recipe that passes one that disagrees is refused by name - and a
    // refusal that reads as an empty sweep is how a cycle guard looked dead for
    // a day: every model built with `designLoadKnm2: 35` refused, passes 0,
    // cycles empty, and the loop was fine all along. Pass a LoadModel.
    double? designLoadKnm2,

    /// The roof's slope as tan(alpha), from the project's geometry. One stored
    /// value; [roofSlopeDegrees] is the one place it is turned into degrees, so
    /// no engine converts it again.
    this.roofTanSlope,
    LoadModel? loads,
    int? floors,
    this.storeyHeightM = 3.1,
    this.storeyHeights,
    this.columnSideM = kColumnSideM,
    this.beamWidthM = kBeamWidthM,
    double? slabThicknessM,
    this.stairI,
    this.stairJ,
    this.walls,
    this.columnSectionsMm = const {},
    this.beamOverhangsM = const {},
    this.footings,
    this.site,
    this.openings = const [],
    this.explicitColumns,
    this.columnCrossings,
    this.beamGaps,
    this.drawnColumns,
    this.drawnBeams,
    this.inputs = const ProjectInputs.empty(),
  })  : xSpans = xSpans ?? const [5, 5, 5],
        ySpans = ySpans ?? const [6, 6],
        _floors = floors,
        // The slab thickness has one owner: the loads. A thickness handed in
        // beside them is folded into them here, so the design, the dead load,
        // the quantities and the drawing cannot read two numbers for one slab.
        //
        // A model handed no loads gets NONE, not the reference building. The
        // reference building is a real building with a real factored load
        // (12.853 kN/m2, his sheet's own figure), and a model that falls back to
        // it designs every element of a project on another building's loads
        // without saying so. `app_state` stopped substituting it; this line was
        // the substitution, one layer under the one that was fixed. A building
        // with no loads now refuses by name, which is what an engine can act on.
        loads = slabThicknessM == null
            ? (loads ?? LoadModel.none(slabThicknessM: kSlabThicknessM))
            : (loads ?? LoadModel.none(slabThicknessM: slabThicknessM)).copyWith(
                slabThicknessM: slabThicknessM,
              ),
        // A design load handed in beside the loads is checked against them, not
        // stored beside them. A model that holds a number and a set of loads
        // that disagree is two answers to one question, and the element
        // designed from it inherits whichever one its author happened to read.
        designLoadConflict = designLoadKnm2 != null &&
                (loads ?? LoadModel.reference()).factoredKnm2 != null &&
                (designLoadKnm2 -
                            (loads ?? LoadModel.reference()).factoredKnm2!)
                        .abs() >
                    1e-6
            ? 'it was given ${designLoadKnm2.toStringAsFixed(3)} kN/m2 and its '
                'loads give '
                '${(loads ?? LoadModel.reference()).factoredKnm2!.toStringAsFixed(3)}'
            : null;

  /// A copy of this building with the named fields replaced.
  ///
  /// Added so a test can hold one building and change one input - the slab
  /// thickness - and see what the chain does with it. It changes no existing
  /// behaviour: nothing calls it, and the constructor's own checks still run,
  /// including the one that refuses a design load its loads do not produce.
  BuildingModel copyWith({
    LoadModel? loads,
    double? slabThicknessM,
    Map<String, (double, double)>? columnSectionsMm,
  }) =>
      BuildingModel(
        xSpans: xSpans,
        ySpans: ySpans,
        loads: loads ?? this.loads,
        floors: floors,
        storeyHeightM: storeyHeightM,
        storeyHeights: storeyHeights,
        columnSideM: columnSideM,
        beamWidthM: beamWidthM,
        slabThicknessM: slabThicknessM ?? this.slabThicknessM,
        stairI: stairI,
        stairJ: stairJ,
        walls: walls,
        columnSectionsMm: columnSectionsMm ?? this.columnSectionsMm,
        beamOverhangsM: beamOverhangsM,
        footings: footings,
        site: site,
        openings: openings,
        explicitColumns: explicitColumns,
        drawnColumns: drawnColumns,
        drawnBeams: drawnBeams,
        inputs: inputs,
      );

  /// The project's one load model. A typed areal figure does not stand on its
  /// own any more: the design load is this model's own factored result.
  final LoadModel loads;

  /// The roof's slope as tan(alpha), or null when the project does not hold it.
  ///
  /// Stored as the ratio because the code's own break is `tan a = 0.60` and
  /// because the live-load table's roof row is stated in the same terms. Null is
  /// not a flat roof: the slope changes the row, and the wind coefficient, in
  /// both directions.
  final double? roofTanSlope;

  /// The same slope in degrees, or null.
  ///
  /// The one conversion. A second `atan` in an engine, or a `* pi / 180` written
  /// beside it, is how a degrees/radians mix-up starts: the stored value and its
  /// derived form each exist once, and readers take the derived one.
  double? get roofSlopeDegrees =>
      roofTanSlope == null ? null : math.atan(roofTanSlope!) * 180 / math.pi;

  /// Set when a design load was handed in that its loads do not produce. The
  /// design refuses on it, with this sentence, rather than choosing between the
  /// two numbers.
  final String? designLoadConflict;

  /// The clear spans between grid lines, in metres, in each direction.
  final List<double> xSpans;
  final List<double> ySpans;

  /// The design areal load the columns carry: the loads' own factored result,
  /// never a stored number. Null while a load is missing, or while the model
  /// was given a design load its loads do not produce.
  /// Computed once per model. The combination table is built inside
  /// [governingGravityCombination], and this getter is read per beam line and
  /// per slab panel: computing it on every read put a table allocation in the
  /// inner loop and made the columns screen seven times slower than it was.
  /// The model is immutable, so the first answer is the answer.
  double? _designLoadCache;
  bool _designLoadCached = false;

  double? get designLoadKnm2 {
    if (_designLoadCached) return _designLoadCache;
    _designLoadCached = true;
    return _designLoadCache = _designLoad();
  }

  double? _designLoad() {
    if (designLoadConflict != null) return null;
    final double? dead = loads.totalDeadKnm2;
    final double? live = loads.liveKnm2;
    if (dead == null || live == null) return null;
    // The table's governing gravity combination, asked of the engine that holds
    // the equations - not a number flattened here.
    //
    // The history this line carries: (3-2) entered once (3f64707fb) with a
    // citation that a page of the printed code does not carry - p.3-2 is table
    // 2-1-20, durability, and 1.50 (D + L) while L <= 0.75 D is BS 8110's
    // combination - so it was taken back out and this line went back to
    // 1.40 D + 1.60 L. That left the app on two answers: the beam quantities
    // in panelled_beams.dart had already been writing 1.50 (D + L) by hand, so
    // the design was on the smaller equation while the bill beside it was on
    // the larger one. The number is now the engine's on both sides, and where
    // the equation stands in the code is printed as not established by
    // [designLoadSource] until somebody reads it.
    return loads.factoredKnm2;
  }

  /// The design load with its equation and where that equation stands: the row
  /// that prints the number, so a number never appears without the combination
  /// that produced it.
  ///
  /// The clause is not established. LoadCombinations.page is empty on purpose -
  /// the page it used to name holds table 2-1-20, durability - and this string
  /// says so rather than leaving the reader to assume it was checked.
  String? get designLoadSource {
    final GravityCombination? g = loads.gravity;
    if (g == null) return null;
    final String clause = LoadCombinations.page.isEmpty
        ? 'the clause is not established'
        : 'p.${LoadCombinations.page}';
    return '(${g.id}) ${g.equation} = ${g.knm2.toStringAsFixed(3)} kN/m2 - '
        '$clause';
  }

  /// Why there is no design load, in one sentence, or null when there is one.
  String? get designLoadMissing {
    if (designLoadConflict != null) {
      return 'the design load and the loads disagree: $designLoadConflict';
    }
    if (!loads.complete) {
      return 'the project is missing ${loads.missing.join(" and ")}';
    }
    return null;
  }

  /// The section each column is designed to, when a design has run: one entry
  /// per column per storey, because a column that steps down with height is two
  /// sections and not one. The drawing reads this; the single [columnSideM] is
  /// only what the screen opens on, and a picture drawn on it is a picture of a
  /// building that was never designed.
  final Map<String, (double, double)> columnSectionsMm;

  /// Whether the project holds a section for any column.
  ///
  /// False is a project that has never had a column design run on it, and the
  /// frame then solves every column on [columnSideM]. That is what the app did
  /// before it had anywhere to keep the sections, and it is still what it does
  /// for an old project - so it is a state that has to be **said**, not a
  /// default that reads like a design: a building solved on one section for
  /// every column is not a building solved on the sections its table shows.
  bool get columnSectionsRecorded => columnSectionsMm.isNotEmpty;

  /// The sentence a page prints when it is not, or null when it is.
  String? get columnSectionsMissing => columnSectionsRecorded
      ? null
      : 'the column sections are not recorded: the frame is solved on one '
          'section, ${columnSideM.toStringAsFixed(2)} m, for every column, and '
          'the sections the table shows are not the ones this solve used';

  /// The width a beam line is measured at, in millimetres: the project's own
  /// beam width, [beamWidthM].
  ///
  /// There used to be a `beamWidthMmPerLine` map here for the designed width of
  /// each line. Nothing in the app ever wrote it: three readers each carried
  /// their own fallback to this number, and the one reader that required the
  /// map instead of falling back dropped every beam from the bill while the
  /// part above it went on measuring them. One width, one place to read it; the
  /// map comes back the day a design produces a width per line.
  double get beamWidthMm => beamWidthM * 1000;

  /// The overhang each line carries past its last column, in metres, by plain
  /// line name ('X2', 'Y1'). Empty when every line stops at a column, which is
  /// every model whose grid reaches its site boundary.
  ///
  /// It is a field and not a reading of the slab panels: the panel rule says
  /// where the slab ends, not where a beam was carried past its last support,
  /// and a line that grew an overhang by itself would change a design that
  /// nobody asked it to change.
  final Map<String, double> beamOverhangsM;

  /// The walls and the footings the project holds, when it holds any. Null, not
  /// empty, when the project has none: a screen draws what is here and says so
  /// when it is not.
  final List<WallNode>? walls;
  final List<FootingNode>? footings;

  /// The plot the building stands on, as the project stores it: the outline,
  /// the setbacks and the datum. Null means the rectangle the spans make, which
  /// is what every project had before the site existed.
  final SiteModel? site;

  /// The site as geometry: his polygon when he drew one, the rectangle from his
  /// spans when he did not, with every setback pushed in. Everything that places
  /// or clips a column reads this, so a column outside the buildable polygon is
  /// not in the model at all.
  SiteGeometry? get siteGeometry => _siteGeometry ??= site != null
      ? SiteGeometry.of(site!)
      : SiteGeometry.of(SiteModel.rectangle(widthM: widthM, depthM: depthM));
  SiteGeometry? _siteGeometry;

  /// Openings in the slab (a light well, a shaft), each with the floors it
  /// pierces. A column inside one is not a column on those floors: it is
  /// removed from them, and only from them.
  final List<BuildingOpening> openings;

  /// The holes in plan, without their floors: what the geometry reads. A hole
  /// is a shape here, and which floors it takes out is [openings]' own answer.
  List<List<SitePoint>> get openingPolygons => [
        for (final o in openings) o.polygon,
      ];

  /// The columns the plan placed by hand, with their cells. Null when the
  /// drawing placed none, and then the grid's own columns are the whole list.
  /// The 3D draws these where he put them, and the screens say the source: a
  /// model that silently switched from the grid to the drawing would be a
  /// building nobody can name.
  final List<DrawnColumn>? drawnColumns;

  /// The members the plan drew. Null when it drew none, and then every member
  /// in the building is a grid beam generated from the spans.
  final List<DrawnBeam>? drawnBeams;

  /// The columns the site layout put down, when a grid was taken from it. A grid
  /// the engine placed on a plot that is not a rectangle cannot be written as
  /// two lists of spans, so the columns themselves are what the model keeps.
  final List<ColumnNode>? explicitColumns;

  /// The crossings the project says carry a column, as (x index, y index).
  ///
  /// Null is every crossing the site allows, which is the model's own rule. A
  /// list - including an empty one - is the project's word: a crossing that is
  /// not in it has no column, and a floor above a hole is not the only way a
  /// column is missing. The list filters the model's own build rather than
  /// replacing it, so the column that stays keeps its tributary cell, its kind
  /// and its floor range.
  final List<(int, int)>? columnCrossings;

  /// The columns a removed beam left standing on their own: a crossing with
  /// fewer beams reaching it than the grid gives it, by `col:i,j`.
  ///
  /// Taking a span out of a line leaves the two columns at its ends still
  /// standing, and nothing on the drawing said so - a man had to count the
  /// beams to find out that this column now carries in one direction where it
  /// carried in two. The drawing marks them, and this is the rule it marks
  /// them by: the spans that still have a beam are read off [beamLines], so a
  /// gap and a column removed are the same answer here as everywhere else.
  ///
  /// A column at the edge of the grid has two spans reaching it, a corner one;
  /// counting the spans it *could* have is what makes an edge column with one
  /// beam missing visible instead of normal.
  Set<String> get columnsMissingBeam {
    final List<double> xs = xLines, ys = yLines;
    if (xs.length < 2 || ys.length < 2) return const <String>{};
    final Set<String> covered = <String>{};
    for (final BeamLine l in beamLines) {
      final List<double> at = l.alongX ? xs : ys;
      for (final BeamNode b in l.beams) {
        for (var k = 0; k + 1 < at.length; k++) {
          if (b.startM <= at[k] + 1e-6 && b.endM >= at[k + 1] - 1e-6) {
            covered.add('${l.alongX ? 'x' : 'y'}:${l.gridIndex}:$k');
          }
        }
      }
    }
    final Set<String> standing = <String>{
      for (final ColumnNode c in columns) columnKeyOf(c.i, c.j),
    };
    final Set<String> out = <String>{};
    for (var j = 0; j < ys.length; j++) {
      for (var i = 0; i < xs.length; i++) {
        final String key = columnKeyOf(i, j);
        if (!standing.contains(key)) continue;
        var possible = 0, present = 0;
        if (i > 0) {
          possible++;
          if (covered.contains('x:$j:${i - 1}')) present++;
        }
        if (i + 1 < xs.length) {
          possible++;
          if (covered.contains('x:$j:$i')) present++;
        }
        if (j > 0) {
          possible++;
          if (covered.contains('y:$i:${j - 1}')) present++;
        }
        if (j + 1 < ys.length) {
          possible++;
          if (covered.contains('y:$i:$j')) present++;
        }
        if (present < possible) out.add(key);
      }
    }
    return out;
  }

  /// The spans the project says carry no beam, as (along X, line index, span
  /// index in the line's own supports). A line with one of its spans taken out
  /// is not one member with a hole in it: it is two runs, each designed on its
  /// own supports, and a member that spans across the hole is a beam nobody
  /// asked for carrying a bay that is not under it.
  final List<(bool, int, int)>? beamGaps;

  /// The wall line load on an exterior beam line, kN/m. His Loads C43 gives
  /// 11.024, and his Beams sheet adds it, factored, to every exterior line.
  ///
  /// It is not a constant here any more: it is the wall's weight per square
  /// metre times the height it stands in, the same product the load chain uses.
  /// A wall weighed twice, differently, in two modules is a number nobody can
  /// trust.
  double get wallLoadKNm => loads.wallKnm;

  /// The dead-load factor of the combination that governs, from the load model
  /// and nowhere else.
  double get deadFactor => loads.deadFactor;

  /// The sections the drawing uses, and his to set. They open on the numbers
  /// from his own workbook - his column schedule gives 500 x 500 for the lower
  /// group, his 3D summary block gives 250 mm beam width and a 140 mm slab - and
  /// they are inputs, not constants: a dimension on the drawing that he did not
  /// enter is a design decision the app made for him.
  /// What the model reads from the project: the values its designs are given.
  /// It is handed in when the model is built and carried with it, so a getter
  /// that designs a line can pass it on without reaching for anything global.
  final ProjectInputs inputs;

  MaterialsReadiness? _grades;

  /// The project's grades, read once for this model.
  ///
  /// They are a property of the model's inputs and of nothing else, and the
  /// engine asked for them per beam line: on his building that was a thousand
  /// and a half reads of the same four numbers while one page drew.
  MaterialsReadiness get grades => _grades ??= materialsReadiness(inputs);

  final double columnSideM;
  final double beamWidthM;

  /// The beam depth the engine designs for the heaviest line in this model, in
  /// metres. It is computed from the model's own spans and loads, so changing a
  /// span or a floor changes the depth everywhere it is drawn, with no rebuild.
  /// The provisional 700 mm from his workbook is used only if no line can be
  /// sized, and the screens say when that happened.
  double get beamDepthM {
    final depths = beamDepthPerLine;
    final deepest = depths.values.fold(0.0, (a, b) => b > a ? b : a);
    return deepest > 0 ? deepest / 1000 : 0.70;
  }

  /// The depth each line was designed to, in mm, by line name. A line that
  /// could not be sized is absent rather than zero, so nothing reads it as a
  /// section.
  Map<String, double>? _beamDepths;

  Map<String, double> get beamDepthPerLine => _beamDepths ??= _designBeamDepths();

  /// Designs every line once for this model.
  ///
  /// The depth of a line is a property of the model, not of the caller: the
  /// model is immutable once built, so a second call cannot get a different
  /// answer, and it was being asked for from a dozen places - the column
  /// config asked twice in one expression, and every one of those calls
  /// designed every line again. On his building that was two thousand
  /// readiness lookups and a beam design per line, on every build of the
  /// columns page.
  Map<String, double> _designBeamDepths() {
    final out = <String, double>{};
    for (final line in beamLines) {
      final line_ = designBeamLineWithLoads(this, line);
      if (line_ == null) continue;
      final d = line_.design;
      if (d.depthMm > 0) out[line.name] = d.depthMm;
    }
    return out;
  }

  /// True only when no line could be sized and the provisional 700 mm is what
  /// is being drawn, so a screen can say which it is showing.
  bool get beamDepthIsProvisional => beamDepthPerLine.isEmpty;

  /// The slab thickness, his to set. It opens on the 140 mm his 3D summary
  /// block states.
  ///
  /// Read through the loads, because that is where it is stored. It used to be
  /// a field here beside `loads.slabThicknessM`, and the two drifted: a slab
  /// designed at 140 mm while the dead load carried the weight of the 180 mm a
  /// screen had set - one slab with two thicknesses, and the deflection row
  /// built on both. A number two objects both claim is two numbers, so the
  /// constructor folds what it is given into the loads and this getter is the
  /// only way to read it.
  double get slabThicknessM => loads.slabThicknessM;

  /// The bay he marked for the stair, by its two grid indices. Null when he has
  /// marked none: a drawing shows what is here and says so when it is not.
  ///
  /// The stair is his. The app places none, and the drawing shows the opening
  /// where he put it - not a stair the app designed.
  final int? stairI;
  final int? stairJ;

  /// True when the mark names a bay this grid actually has.
  bool get hasStair =>
      stairI != null &&
      stairJ != null &&
      stairI! >= 0 &&
      stairJ! >= 0 &&
      stairI! < xSpans.length &&
      stairJ! < ySpans.length;

  /// The marked bay in plan, in metres: (x0, y0, x1, y1). Null when he marked
  /// no bay, or marked one this grid does not have.
  (double, double, double, double)? get stairBayM {
    if (!hasStair) return null;
    final xs = xLines, ys = yLines;
    final i = stairI!, j = stairJ!;
    return (xs[i], ys[j], xs[i + 1], ys[j + 1]);
  }

  /// How many floors the building has, and how tall each one is. His file
  /// states five floors and 15.5 m overall.
  ///
  /// [storeyHeightM] is the single height a project starts with, and it stays
  /// the value every screen reads while the heights are equal. [storeyHeights]
  /// is the per-storey list: one height per storey, top of storey n at the sum
  /// of the first n. A project saved before the list existed opens on the
  /// single height repeated, which is the same building it was.
  final int? _floors;

  /// The storeys: the number handed in, or the project's own, or the app's
  /// five when there is no project at all.
  ///
  /// It was a field that fell on 5 in silence. `app_state` reads it from
  /// `model/floors` and never left it to the default, but every other builder -
  /// a test, a preview, a screen that makes a model to ask one question - got a
  /// five-storey building for a project that might have two, and nothing said
  /// so. The model is the source every engine reads; a silent number here has
  /// no layer under it to correct it.
  int get floors =>
      _floors ?? (inputs.project?.value<num>('model', 'floors')?.round() ?? 5);

  final double storeyHeightM;
  final List<double>? storeyHeights;

  /// One height per storey, whatever the project holds.
  List<double> get heightsM {
    final list = storeyHeights;
    if (list == null || list.isEmpty) {
      return List<double>.filled(floors, storeyHeightM);
    }
    if (list.length == floors) return List<double>.unmodifiable(list);
    // A list that disagrees with the floor count is not a height list; the
    // single height is what the building was drawn and designed on.
    return List<double>.filled(floors, storeyHeightM);
  }

  /// True when the storeys are not all the same height, so a screen can say
  /// which building it is showing.
  bool get storeysDiffer => heightsM.toSet().length > 1;

  /// The storeys of the building cut into the ranges where the set of columns
  /// is the same: every floor where an opening starts, and the floor after one
  /// stops.
  ///
  /// No openings is one band, the whole building, and nothing about today's
  /// numbers moves. One opening on floors 3 to 5 is two, 1-2 and 3-5. It is
  /// the finest partition the openings themselves define, not a
  /// simplification: a frame solved per floor would repeat the same answer for
  /// floors that are identical, which is the same design at more cost.
  List<(int, int)> get bands {
    if (floors < 1) return const [];
    final cuts = <int>{1, floors + 1};
    for (final o in openings) {
      if (o.fromFloor > 1 && o.fromFloor <= floors) cuts.add(o.fromFloor);
      final above = o.lastFloor(floors) + 1;
      if (above > 1 && above <= floors) cuts.add(above);
    }
    final sorted = cuts.toList()..sort();
    return [
      for (var k = 0; k + 1 < sorted.length; k++)
        if (sorted[k + 1] - 1 >= sorted[k]) (sorted[k], sorted[k + 1] - 1),
    ];
  }

  /// The level of the top of storey [storey], 1-based. Storey 0 is the ground.
  double levelOf(int storey) {
    if (storey <= 0) return 0;
    final h = heightsM;
    final n = storey > h.length ? h.length : storey;
    var z = 0.0;
    for (var i = 0; i < n; i++) {
      z += h[i];
    }
    return z;
  }

  /// The top of the highest storey.
  double get heightM => levelOf(floors);

  double get widthM => xSpans.fold(0.0, (a, b) => a + b);
  double get depthM => ySpans.fold(0.0, (a, b) => a + b);

  /// The floor the columns carry on [floor]: the buildable area of the site,
  /// less the floor the holes that pierce that floor take out.
  double planAreaOn(int floor) {
    final g = siteGeometry;
    var a = g?.buildableAreaM2 ?? (widthM * depthM);
    for (final o in openings) {
      if (!o.covers(floor) || floor > floors) continue;
      a -= polygonArea(o.polygon);
    }
    return a;
  }

  /// The ground floor's area: the plan the footings and the ground slab sit on.
  /// A hole that starts at the third floor does not take anything out of it.
  double get planAreaM2 => planAreaOn(1);

  List<double> get xLines {
    final out = <double>[0];
    for (final s in xSpans) {
      out.add(out.last + s);
    }
    return out;
  }

  List<double> get yLines {
    final out = <double>[0];
    for (final s in ySpans) {
      out.add(out.last + s);
    }
    return out;
  }

  /// A column at every intersection of the grid lines, less the ones the site
  /// or an opening removes.
  ///
  /// The skip rule is the site's and the openings': an intersection outside
  /// the buildable polygon or inside a hole is not a column, and everything
  /// that depends on the columns is read from the list this returns. A beam
  /// rests on one of these and on nothing else.
  ///
  /// The area each column carries is its own cell: the part of the plot closer
  /// to it than to any other column that exists, less the openings that fall
  /// in it. That is [tributaryAreas], the same rule the layout uses for the
  /// columns it places and for one added or removed by hand, so the model and
  /// the plan cannot disagree about what a column carries. On a full grid it
  /// is the half-span rectangle his schedule prints (7.5, 15 and 30 m2 on his
  /// plan); with a column missing it is not, and it must not be, because the
  /// floor that column stood under is still there and still has to reach a
  /// support. The cells add up to the buildable area less the openings,
  /// whatever was removed, and a sum that is short is load arriving nowhere.
  List<ColumnNode> get columns {
    final cached = _columns;
    if (cached != null) return cached;
    final explicit = explicitColumns;
    if (explicit != null) return _columns = explicit;
    final xs = xLines, ys = yLines;
    final g = siteGeometry;
    // Which intersections are columns at all, and on which floors. The site's
    // rule is the same on every floor - the ground does not move - and the
    // openings' rule is the one that carries a floor range: a hole that starts
    // at the third floor takes the column above the second, not the column
    // under it.
    final keptAll = <(int, int)>[];
    final froms = <int>[];
    final tos = <int>[];
    for (var i = 0; i < xs.length; i++) {
      for (var j = 0; j < ys.length; j++) {
        final at = SitePoint(xs[i], ys[j]);
        if (g != null && !g.contains(at.x, at.y)) continue;
        final range = _floorsOfColumnAt(at);
        if (range == null) continue;
        keptAll.add((i, j));
        froms.add(range.$1);
        tos.add(range.$2);
      }
    }
    // The project's own word on which crossings carry a column. It filters what
    // the site allows, so a column that stays keeps its cell, its kind and its
    // floors; a crossing the project leaves out is a floor with nothing under
    // it, and the load it carried has to reach another column.
    final List<(int, int)>? stated = columnCrossings;
    final List<(int, int)> kept = <(int, int)>[];
    final List<int> keptFroms = <int>[];
    final List<int> keptTos = <int>[];
    for (var k = 0; k < keptAll.length; k++) {
      if (stated != null && !stated.contains(keptAll[k])) continue;
      kept.add(keptAll[k]);
      keptFroms.add(froms[k]);
      keptTos.add(tos[k]);
    }
    // The area each column carries, on the lowest floor it stands on: its own
    // cell of that floor, less the holes that pierce it. One band at a time,
    // because the set of columns and the holes together are what a band is.
    final cellOf = <String, double>{};
    for (final b in bands) {
      final onBand = <int>[
        for (var k = 0; k < kept.length; k++)
          if (keptFroms[k] == b.$1) k,
      ];
      if (onBand.isEmpty) continue;
      final areas = tributaryAreas(
        boundary: _boundaryOf(g),
        points: [
          for (final k in onBand) SitePoint(xs[kept[k].$1], ys[kept[k].$2]),
        ],
        openings: _openingsOn(b.$1),
      );
      for (var n = 0; n < onBand.length; n++) {
        cellOf['C${onBand[n] + 1}'] = n < areas.length ? areas[n] : 0.0;
      }
    }
    final out = <ColumnNode>[];
    for (var k = 0; k < kept.length; k++) {
      final (i, j) = kept[k];
      // The kind is where the column stands on the grid, not what its
      // neighbours happen to be: a column at the perimeter is an edge column
      // whether or not the column beside it was cut out.
      final onEdgeX = i == 0 || i == xs.length - 1;
      final onEdgeY = j == 0 || j == ys.length - 1;
      final kind = onEdgeX && onEdgeY
          ? 'corner'
          : (onEdgeX || onEdgeY ? 'edge' : 'interior');
      final id = 'C${k + 1}';
      out.add(
        ColumnNode(
          id: id,
          i: i,
          j: j,
          xM: xs[i],
          yM: ys[j],
          tributaryM2: cellOf[id] ?? 0.0,
          kind: kind,
          fromFloor: keptFroms[k],
          toFloor: keptTos[k] >= floors ? null : keptTos[k],
        ),
      );
    }
    return _columns = out;
  }

  /// What the plan calls the X axis at [i]: 1, 2, 3.
  String xLabel(int i) => xAxisName(i);

  /// What the plan calls the Y axis at [j]: A, B, C.
  String yLabel(int j) => yAxisName(j);

  /// The crossing a member stands on, written the way the sheet writes it:
  /// `B-2`. The card, the sheet and the 3D all take it from here.
  String crossingAt(int xIndex, int yIndex) => axisCrossing(xIndex, yIndex);

  List<ColumnNode>? _columns;

  /// The columns that stand on [floor]. A beam on that floor rests on one of
  /// these and on nothing else, which is what a support list is.
  List<ColumnNode> columnsOn(int floor) => [
        for (final c in columns)
          if (c.standsOn(floor)) c,
      ];

  /// The columns that stand on the ground: the ones with a footing under them.
  List<ColumnNode> get columnsOnBase => columnsOn(1);

  /// The floors a column at [at] stands on, as (first, last), or null when a
  /// hole takes it on every floor.
  ///
  /// A hole that starts at the third floor leaves the column standing on the
  /// two below it, and that is the range. A building whose holes leave a
  /// column standing, gone, then standing again is read as the lowest run: a
  /// member with a gap in it is two members, and inventing the upper one here
  /// would put a column where the drawing has a hole.
  (int, int)? _floorsOfColumnAt(SitePoint at) {
    final cut = <(int, int)>[];
    for (final o in openings) {
      if (!pointInPolygon(o.polygon, at)) continue;
      final first = o.fromFloor < 1 ? 1 : o.fromFloor;
      final last = o.lastFloor(floors);
      if (last < first || last < 1 || first > floors) continue;
      cut.add((first, last));
    }
    if (cut.isEmpty) return (1, floors);
    cut.sort((a, b) => a.$1.compareTo(b.$1));
    if (cut.first.$1 > 1) return (1, cut.first.$1 - 1);
    var end = cut.first.$2;
    for (final c in cut.skip(1)) {
      if (c.$1 > end + 1) break;
      if (c.$2 > end) end = c.$2;
    }
    if (end >= floors) return null;
    return (end + 1, floors);
  }

  /// The holes that pierce [floor], as plan polygons.
  List<List<SitePoint>> _openingsOn(int floor) => [
        for (final o in openings)
          if (o.covers(floor) && floor <= floors) o.polygon,
      ];

  List<SitePoint> _boundaryOf(SiteGeometry? g) =>
      g?.buildable ??
      [
        SitePoint(0, 0),
        SitePoint(widthM, 0),
        SitePoint(widthM, depthM),
        SitePoint(0, depthM),
      ];

  /// What one column carries at one floor, or null while there is no design
  /// load: a column designed on nothing is a column nobody sized.
  double? loadPerFloorOn(ColumnNode c) {
    final w = designLoadKnm2;
    return w == null ? null : c.tributaryM2 * w;
  }

  /// What the column at the base carries: every floor it stands on. This is
  /// the accumulation he asked for, and it is arithmetic on the same model
  /// rather than a second set of numbers.
  ///
  /// A column under a hole that starts at the third floor carries two floors,
  /// not five: it is not there above the second, so nothing above it reaches
  /// it.
  double? loadAtBaseOn(ColumnNode c) {
    final per = loadPerFloorOn(c);
    return per == null ? null : per * c.floorCount(floors);
  }

  /// A slab panel: one bay of the grid, with the load it carries.
  ///
  /// The load is the bay's area less whatever part of an opening falls inside
  /// it: the slab over a hole is not there, so the beam beside it does not
  /// carry it and no column receives it. [PanelNode.areaM2] stays the bay's own
  /// area, because that is what the bay is; the load reads the other number.
  List<PanelNode> get panels => panelsOn(1);

  /// The panels of [floor]: one bay of the grid, with the load it carries.
  ///
  /// The load is the bay's area less whatever part of a hole that pierces
  /// this floor falls inside it: the slab over a hole is not there, so the
  /// beam beside it does not carry it and no column receives it.
  /// [PanelNode.areaM2] stays the bay's own area, because that is what the bay
  /// is; the load reads the other number.
  List<PanelNode> panelsOn(int floor) {
    final xs = xLines, ys = yLines;
    final holes = _openingsOn(floor);
    final out = <PanelNode>[];
    var k = 1;
    for (var i = 0; i < xSpans.length; i++) {
      for (var j = 0; j < ySpans.length; j++) {
        final area = xSpans[i] * ySpans[j];
        var hole = 0.0;
        for (final o in holes) {
          hole += polygonAreaInRect(o, xs[i], ys[j], xs[i + 1], ys[j + 1]);
        }
        final net = math.max(0.0, area - hole);
        out.add(
          PanelNode(
            id: 'S$k',
            i: i,
            j: j,
            x0: xs[i],
            x1: xs[i + 1],
            y0: ys[j],
            y1: ys[j + 1],
            areaM2: area,
            loadAreaM2: net,
            loadKN: designLoadKnm2 == null ? null : net * designLoadKnm2!,
          ),
        );
        k++;
      }
    }
    return out;
  }

  /// The panels as plain geometry, so the one distribution rule can be asked
  /// about them without going back through the model. A panel with a hole in
  /// it hands the rule the fraction of its bay that still has slab, so its
  /// edge shares carry the panel's own load and not a load over the hole.
  List<SlabPanelGeometry> get slabPanels => slabPanelsOn(1);

  /// The panels of [floor] as plain geometry, so the one distribution rule can
  /// be asked about them without going back through the model. A panel with a
  /// hole in it hands the rule the fraction of its bay that still has slab, so
  /// its edge shares carry the panel's own load and not a load over the hole.
  List<SlabPanelGeometry> slabPanelsOn(int floor) => [
        for (final p in panelsOn(floor))
          SlabPanelGeometry(
            x0: p.x0,
            x1: p.x1,
            y0: p.y0,
            y1: p.y1,
            loadFraction:
                p.areaM2 <= 0 ? 1.0 : (p.loadAreaM2 / p.areaM2).clamp(0.0, 1.0),
          ),
      ];

  /// The beams of the building, one entry per set of spans that is built.
  ///
  /// A line's supports are the columns that exist on the floors it runs over.
  /// Where every band of the building gives the same supports the line keeps
  /// its own name, `X2`, and one entry covers the whole height; where the
  /// bands differ the line is one entry per band, keyed `X2@1-2` and `X2@3-5`,
  /// because the bill, the schedule and the 3D have to count the same members
  /// the drawing draws. A line that counted one entry while the drawing drew
  /// two is wrong on both.
  List<BeamLine> get beamLines {
    final cached = _beamLines;
    if (cached != null) return cached;
    final ranges = bands;
    if (ranges.length <= 1) {
      final only = ranges.isEmpty ? 1 : ranges.first.$1;
      return _beamLines = _linesOn(only);
    }
    final perBand = <List<BeamLine>>[
      for (final b in ranges) _linesOn(b.$1),
    ];
    final out = <BeamLine>[];
    for (var k = 0; k < perBand.first.length; k++) {
      final signatures = <String>{
        for (final lines in perBand)
          lines[k].supports.map((c) => c.id).join(','),
      };
      if (signatures.length == 1) {
        out.add(
          perBand.first[k].copyWith(
            fromFloor: ranges.first.$1,
            toFloor: ranges.last.$2,
          ),
        );
        continue;
      }
      for (var b = 0; b < ranges.length; b++) {
        final l = perBand[b][k];
        out.add(
          l.copyWith(
            name: '${l.plainName}@${ranges[b].$1}-${ranges[b].$2}',
            fromFloor: ranges[b].$1,
            toFloor: ranges[b].$2,
          ),
        );
      }
    }
    return _beamLines = out;
  }

  List<BeamLine>? _beamLines;

  /// The lines as they stand on [floor], with their own names: the set a
  /// drawing of that floor reads. Each entry is stated as that floor's own, so
  /// a caller that asks how many floors an entry covers is told one.
  List<BeamLine> beamLinesOn(int floor) => [
        for (final l in _linesOn(floor))
          l.copyWith(fromFloor: floor, toFloor: floor),
      ];

  /// The line as it is built on [floor]: the entry whose band covers it. Null
  /// when the model has no such line, which a caller reports rather than
  /// reading another line's spans.
  BeamLine? beamLineOn(String lineName, int floor) {
    for (final l in beamLines) {
      if (l.plainName != lineName) continue;
      final last = l.toFloor ?? floors;
      if (floor >= l.fromFloor && floor <= last) return l;
    }
    return null;
  }

  /// Every entry for one line: one for a line whose spans are the same on every
  /// floor, one per band for a line whose spans are not.
  List<BeamLine> beamLinesNamed(String lineName) => [
        for (final l in beamLines)
          if (l.plainName == lineName) l,
      ];

  /// The runs of one line: the supports split where the project took a span
  /// out. No gap, one run - the line it always was.
  List<List<ColumnNode>> _runsOf(List<ColumnNode> supports, bool alongX, int gridIndex) {
    final List<(bool, int, int)>? gaps = beamGaps;
    if (gaps == null || gaps.isEmpty) return <List<ColumnNode>>[supports];
    final List<List<ColumnNode>> runs = <List<ColumnNode>>[];
    List<ColumnNode> run = <ColumnNode>[supports.first];
    for (var s = 0; s + 1 < supports.length; s++) {
      final bool cut = gaps.contains((alongX, gridIndex, s));
      if (cut) {
        if (run.length > 1) runs.add(run);
        run = <ColumnNode>[supports[s + 1]];
      } else {
        run.add(supports[s + 1]);
      }
    }
    if (run.length > 1) runs.add(run);
    return runs;
  }

  List<BeamLine> _linesOn(int floor) {
    final cols = columnsOn(floor);
    final floorPanels = slabPanelsOn(floor);
    final out = <BeamLine>[];
    var k = 1;
    // Beams running in X, one line per grid line in Y, standing on the columns
    // of that line in increasing x.
    for (var j = 0; j < yLines.length; j++) {
      final supports = [
        for (final c in cols)
          if (c.j == j) c,
      ]..sort((a, b) => a.xM.compareTo(b.xM));
      final down = j == 0 ? 0.0 : ySpans[j - 1] / 2;
      final up = j == yLines.length - 1 ? 0.0 : ySpans[j] / 2;
      // A line the project took a span out of is two runs, and each run is its
      // own member: the run keeps the line's name for everything that asks the
      // grid a question, and carries its own for the schedule.
      final List<List<ColumnNode>> runsX = _runsOf(supports, true, j);
      for (var r = 0; r < runsX.length; r++) {
        final bool last = r == runsX.length - 1;
        out.add(
          _beamLine(
            name: runsX.length == 1
                ? 'X${j + 1}'
                : 'X${j + 1}${String.fromCharCode(97 + r)}',
            lineName: 'X${j + 1}',
            axis: 'along X, on grid line ${yLines[j].toStringAsFixed(1)} m',
            alongX: true,
            gridIndex: j,
            supports: runsX[r],
            tributaryWidthM: down + up,
            firstId: k,
            floorPanels: floorPanels,
            overhangM: last ? (beamOverhangsM['X${j + 1}'] ?? 0) : 0,
          ),
        );
        k += out.last.beams.length;
      }
    }
    // Beams running in Y, one line per grid line in X.
    for (var i = 0; i < xLines.length; i++) {
      final supports = [
        for (final c in cols)
          if (c.i == i) c,
      ]..sort((a, b) => a.yM.compareTo(b.yM));
      final left = i == 0 ? 0.0 : xSpans[i - 1] / 2;
      final right = i == xLines.length - 1 ? 0.0 : xSpans[i] / 2;
      final List<List<ColumnNode>> runsY = _runsOf(supports, false, i);
      for (var r = 0; r < runsY.length; r++) {
        final bool last = r == runsY.length - 1;
        out.add(
          _beamLine(
            name: runsY.length == 1
                ? 'Y${i + 1}'
                : 'Y${i + 1}${String.fromCharCode(97 + r)}',
            lineName: 'Y${i + 1}',
            axis: 'along Y, on grid line ${xLines[i].toStringAsFixed(1)} m',
            alongX: false,
            gridIndex: i,
            supports: runsY[r],
            tributaryWidthM: left + right,
            firstId: k,
            floorPanels: floorPanels,
            overhangM: last ? (beamOverhangsM['Y${i + 1}'] ?? 0) : 0,
          ),
        );
        k += out.last.beams.length;
      }
    }
    return out;
  }

  /// One line's spans, from the columns standing on it.
  BeamLine _beamLine({
    required String name,
    String? lineName,
    double overhangM = 0,
    required String axis,
    required bool alongX,
    required int gridIndex,
    required List<ColumnNode> supports,
    required double tributaryWidthM,
    required int firstId,
    required List<SlabPanelGeometry> floorPanels,
  }) {
    final spans = <(double, double)>[
      for (var s = 0; s + 1 < supports.length; s++)
        alongX
            ? (supports[s].xM, supports[s + 1].xM)
            : (supports[s].yM, supports[s + 1].yM),
    ];
    // A free end: the line runs on past its last column by [overhangM] and
    // nothing stands under it. Added here rather than inferred from a panel
    // edge, because a beam carried past a column is a decision and a bay is
    // not: a model with no overhang on its line keeps the spans it had.
    final freeEnd = overhangM > 0.05 && supports.isNotEmpty;
    if (freeEnd) {
      final last = alongX ? supports.last.xM : supports.last.yM;
      spans.add((last, last + overhangM));
    }
    final shares = beamLineShares(
      xLines: xLines,
      yLines: yLines,
      alongX: alongX,
      gridIndex: gridIndex,
      panels: floorPanels,
      wuKnm2: designLoadKnm2,
      spans: spans,
    );
    final beams = <BeamNode>[
      for (var s = 0; s < spans.length; s++)
        BeamNode(
          id: 'B${firstId + s}',
          axis: alongX ? 'X' : 'Y',
          startM: spans[s].$1,
          spanM: spans[s].$2 - spans[s].$1,
          tributaryWidthM: tributaryWidthM,
          lineLoadKNm: s < shares.length ? shares[s].shearKnm : null,
          slabMomentKNm: s < shares.length ? shares[s].momentKnm : null,
          slabShearKNm: s < shares.length ? shares[s].shearKnm : null,
          fromPanels: s < shares.length && shares[s].fromPanels,
          endIsFree: freeEnd && s == spans.length - 1,
        ),
    ];
    return BeamLine(
      name: name,
      lineName: lineName ?? name,
      axis: axis,
      beams: beams,
      supports: supports,
      alongX: alongX,
      gridIndex: gridIndex,
    );
  }

  /// The beams as one list, line by line: the shape the screens that walk
  /// every member read.
  List<BeamNode> get beams => [
        for (final line in beamLines) ...line.beams,
      ];

  /// The line with this name, or null when the model has no such line. A
  /// caller that reads a line by name gets nothing rather than another line's
  /// spans, which is what a list index would have given it.
  BeamLine? beamLineNamed(String name) {
    for (final line in beamLines) {
      if (line.name == name) return line;
    }
    return null;
  }

  /// The area his workbook's own column schedule states, for the columns it
  /// names. It is the yardstick for the geometry above.
  static const Map<String, double> scheduleAreaM2 = {
    'C1': 7.5,
    'C2': 15,
    'C3': 7.5,
    'C4': 15,
    'C5': 30,
    'C6': 15,
  };

  /// The load his Columns sheet states for the same columns, where it states one.
  static const Map<String, double> schedulePuKN = {};
}

/// One grid line's worth of beams: the spans of a single continuous member,
/// taken in order along the line. This is what the beam engine solves and what
/// a tap on a beam opens.
///
/// [supports] are the columns the line stands on, in order: one more than the
/// spans, and the reason the spans are what they are. A line whose columns
/// were cut back has fewer, longer spans, and the load of the bays it runs
/// past goes to the supports that remain.
class BeamLine {
  BeamLine({
    required this.name,
    required this.axis,
    required this.beams,
    this.supports = const [],
    this.alongX = true,
    this.gridIndex = 0,
    this.lineName,
    this.fromFloor = 1,
    this.toFloor,
  });
  final String name;
  final String axis;
  final List<BeamNode> beams;

  /// The line's own name without the band: `X2` for `X2@3-5`. Everything that
  /// asks the grid a question - which line, which axis, which tributary - reads
  /// this; everything that keys a section, a bar list or a frame member reads
  /// [name], because two bands of one line are two members.
  final String? lineName;
  String get plainName => lineName ?? name;

  /// The floors this entry is built over. A line whose spans are the same on
  /// every floor covers the building, [toFloor] null; a banded entry covers
  /// its own band and nothing else.
  final int fromFloor;
  final int? toFloor;

  /// How many floors of a [buildingFloors]-storey building it stands over.
  int floorsOf(int buildingFloors) {
    final last = toFloor == null || toFloor! > buildingFloors
        ? buildingFloors
        : toFloor!;
    return last < fromFloor ? 0 : last - fromFloor + 1;
  }

  BeamLine copyWith({String? name, int? fromFloor, int? toFloor}) => BeamLine(
        name: name ?? this.name,
        lineName: lineName ?? this.name,
        axis: axis,
        beams: beams,
        supports: supports,
        alongX: alongX,
        gridIndex: gridIndex,
        fromFloor: fromFloor ?? this.fromFloor,
        toFloor: toFloor ?? this.toFloor,
      );

  /// The columns under this line, in increasing distance along it.
  final List<ColumnNode> supports;

  /// True for a line running in X, false for one running in Y: the axis the
  /// spans are measured along.
  final bool alongX;

  /// The grid line the beam sits on: an index into the other direction's
  /// lines, so the line's own position is `yLines[gridIndex]` for an X line
  /// and `xLines[gridIndex]` for a Y line.
  final int gridIndex;

  double get totalSpanM => beams.fold(0.0, (a, b) => a + b.spanM);

  /// The line's first span's line load, or null while the project has no
  /// design load, or while the line has no span to carry one.
  double? get lineLoadKNm => beams.isEmpty ? null : beams.first.lineLoadKNm;
  bool get continuous => beams.length > 1;

  /// Where this column's support sits on the line, or null when the line does
  /// not stand on it. A support index is not the column's grid index: with a
  /// column missing, the supports are renumbered and the two stop agreeing.
  int? supportIndexOf(ColumnNode column) {
    for (var s = 0; s < supports.length; s++) {
      if (supports[s].id == column.id) return s;
    }
    return null;
  }
}

/// The entry of [lines] that is built on [floor], or null when none is.
///
/// One line can be several members: where the supports differ by band the model
/// keeps one entry per band, and a caller that wants "this line on this floor"
/// reads the one whose band covers it rather than the first that matches.
BeamLine? bandLineOn(List<BeamLine> lines, int floor) {
  for (final l in lines) {
    if (floor < l.fromFloor) continue;
    if (l.toFloor != null && floor > l.toFloor!) continue;
    return l;
  }
  return null;
}

/// The smallest project a fixture can carry and still be designable: the
/// bracing, in both directions, unbraced.
///
/// Nothing else is filled in. A fixture that needs grades, a cover or loads
/// states them itself - the point here is that the one input the column engine
/// refuses without is answered rather than left absent.
Project _fixtureProject() {
  final Project p = Project(name: 'fixture');
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  return p;
}
