// Column design, reproducing the Columns sheet of build311.
//
// The chain is the workbook's, step for step: a factored reaction per column
// location, sized on an equivalent axial load, steel taken from the minimum
// reinforcement, then checked on a bilinear interaction with a biaxial beta.
// Every number here has a basis, and the screen is required to show it. The
// sheet itself says the module is not code-verified; this file does not change
// that, it only makes the same chain run outside Excel.
//
// A sentence this file hands to a screen is written in English here and in
// Arabic in lib/l10n.dart under the same characters - a constant in this file,
// its translation keyed by that constant's exact text. Not the Arabic in the
// engine: an engine that carries the Arabic itself is one the English UI
// cannot read, and the guard in test/engine_language_guard_test.dart counts
// those. kSeismicCaseRefusal below is the pattern; copy it rather than write
// the next refusal another way.

import 'dart:math' as math;

import '../../input/tools/outcome.dart';
import '../loads/beam_loads.dart';
import '../beam/continuous_beam.dart';
import '../model/building_model.dart';
import '../misc/frame3_for_model.dart';
import 'column_combinations.dart';
import 'joint_beam_depth.dart';
import '../misc/line_frame.dart';
import '../../input/tools/stirrup_detail.dart';
import 'effective_length.dart';
import 'joint_stiffness.dart';
import '../../input/project/seismic_inputs.dart';
import '../../input/project/seismic_project.dart';

enum ColumnType {
  none(0, '-'),
  interior(1, 'داخلي | interior'),
  edge(2, 'طرفي | edge'),
  corner(3, 'ركني | corner');

  const ColumnType(this.code, this.label);
  final int code;
  final String label;

  static ColumnType of(int code) => switch (code) {
    1 => ColumnType.interior,
    2 => ColumnType.edge,
    3 => ColumnType.corner,
    _ => ColumnType.none,
  };
}

/// Inputs and constants, all read from the workbook. Defaults are the current
/// state of build311, so the app opens on the same numbers as the sheet.
/// cl 6-31-a/b, printed p.6-42: the sway measure of a braced building,
/// alpha = H_o sqrt(N / sum(E_c I_g)), where H_o is the height above the
/// foundations, N the total service load on the vertical elements at that
/// level, and the sum is over the concrete walls that take part in the bracing
/// in the direction considered.
///
/// It is a measure, not the verdict: the four conditions of cl 6-4-2 and the
/// concrete walls come first, and alpha is read beside them.
class AlphaSway {
  const AlphaSway({
    required this.value,
    required this.limit,
    required this.note,
  });
  final double value;
  final double limit;
  final String? note;

  bool get within => value <= limit;
}

AlphaSway alphaSway({
  required double hoMm,
  required double totalLoadKn,
  required double sumEcIgNmm2,
  required int storeys,
}) {
  if (hoMm <= 0 || totalLoadKn <= 0 || sumEcIgNmm2 <= 0) {
    return const AlphaSway(
      value: 0,
      limit: 0,
      note:
          'not computed: the height, the load or the wall stiffness is '
          'missing',
    );
  }
  final value = hoMm * math.sqrt(totalLoadKn * 1000 / sumEcIgNmm2);
  // 6-31-a carries the printed note "for a building of fewer than four
  // storeys"; 6-31-b carries no such note, so "four or more" is read by
  // exclusion. It is said here rather than hidden.
  final limit = storeys < 4 ? 0.6 : 0.2 + 0.1 * storeys;
  final note = limit > 1
      ? 'the 6-31-b limit is ${limit.toStringAsFixed(2)}, over 1, so the '
            'condition cannot bind at this storey count'
      : null;
  return AlphaSway(value: value, limit: limit, note: note);
}

/// cl 6-4-2, printed p.6-41: a building is braced when it has concrete walls,
/// continuous through the height, tied to the foundations, carrying every
/// horizontal force, and four further conditions hold. Anything short of that
/// is unknown, and unknown is not a licence to use the braced limits.
enum BraceState { braced, unbraced, unknown }

/// One line of the cl 6-4-2 checklist: the clause reference, the clause's own
/// wording, and whether the user confirmed it. Nothing here is inferred by the
/// code - a condition the code cannot check is the user's to confirm.
class BraceCondition {
  const BraceCondition({
    required this.code,
    required this.clause,
    required this.confirmed,
  });
  final String code;
  final String clause;
  final bool confirmed;
}

/// The sentence a seismic project with no seismic case is refused with.
///
/// The key the screen translates. It lives here as a constant so the engine and
/// the dictionary cannot drift: `lib/l10n.dart` carries this exact string as
/// its key, and a test fails if the two stop matching.
const String kSeismicCaseRefusal =
    'The project is seismic and the seismic case has not been computed for the '
    'frame, so the column is not designed on gravity alone: the seismic moment '
    'is what a column in a swaying building is designed for.';

class ColumnsConfig {
  const ColumnsConfig({
    // No defaults. As ∝ 1/fy and the section's capacity with sqrt(fcu), so a
    // column designed on the engine's own 30/400 is a column for another
    // building - and the screen used to fall back to exactly that when the
    // project had no grade.
    this.fcu,
    this.fy,
    this.coverMm = 25,
    this.barDiaMm = 16,
    this.stirrupDiaMm = 8,
    this.nFloors = 5,
    this.floorsPerGroup = 3,
    this.hGroundM = 3.5,
    this.hTypicalM = 3.0,
    this.beamMaxDepthMm = 700,
    this.brace = BraceState.unknown,
    this.braceWallsConcrete = false,
    this.braceSymmetric = false,
    this.braceNoLargeOpenings = false,
    this.braceNoSuddenStiffness = false,
    this.braceUniformLoads = false,
    this.braced = false,
    this.lambdaBraced = 15,
    this.lambdaUnbraced = 10,
    this.muMin = 0.008,
    this.muActive = 0.006,
    this.muMax = 0.04,
    this.minDimMm = 250,
    this.maxDimMm = 1000,
    this.k1 = 0.35,
    this.k2 = 0.67,
    // A trial ratio for sizing a first section, not a minimum from a clause.
    // It is close to the 1.2 per cent spiral-core floor of cl 6-4-7 on p.6-55
    // by coincidence: nothing in the code ties the two together, and changing
    // the clause would not change this number.
    this.rhoTrial = 0.012,
    this.areaRatio = 1.0,
    this.deadFactor = 1.4,
    this.concreteDensity = 25,
    // The end condition at the top and at the bottom, from the project: table
    // 6-1 and table 6-2 on p.6-45 read H0/H from that pair and from nothing
    // else. There is no default. 1.2 used to stand here, and 1.2 is not one of
    // the ratios table 6-1 prints for a braced building - it is table 6-2's
    // (1,1), the loosest cell of the table a braced building is not in. A
    // column whose ends nobody stated is refused rather than designed on the
    // loosest cell of the wrong table.
    this.topEndCase,
    this.bottomEndCase,
    // The sheet's own route, `Inputs!C106` with `Inputs!C140` saying where it
    // came from. Stated, it wins over the tables: the engineer's factor is his,
    // and a factor under the table is designed on and marked rather than
    // refused. Null leaves the pair of end cases to decide.
    this.keManual,
    this.stirrupFactor = 15,
    this.stirrupMaxMm = 200,
    this.stirrupEndMm = 100,
    // The ordinary floor on the critical region. A column stated as seismic
    // takes the clause's own 500 mm instead - cl 6-8-1-3, p.6-80 - so this
    // number is the sheet's 450 for a column the clause does not govern.
    this.confineMinMm = 450,
    // cl 6-8-2-2-3 needs to know whether the column is in a seismic frame, and
    // null is nobody having said - which is not the same as false.
    this.seismic,
    this.seismicCaseComputed,
    this.minBars = 4,
    this.momentInterior = 1.10,
    this.momentEdge = 1.25,
    this.momentCorner = 1.40,
    this.firstStoreyFactor = 0.90,
    this.floorFactor = 1.00,
    this.fireHours = 2,
    // How many times the sizing loop may grow a section before it has to stop.
    // Six is enough for every building this app has designed, and it is an
    // argument rather than a constant so the stop can be tested from outside:
    // a cap nobody can reach is a guard nobody has seen work.
    this.settlePassCap = 6,
    this.alphaTop,
    this.alphaBottom,
  });

  /// The two grades, from the project. Null when the project has not entered
  /// them, and then no column is designed.
  final double? fcu;
  final double? fy;

  /// The joint stiffness ratio at each end, Eq [6-35] p.6-44, for a column whose
  /// end condition has no cell in either table - a case-4 end. Null is nobody
  /// having stated it: a default of 1.0 is a column designed on a joint nobody
  /// measured, and a case-1 end takes omega = 10 by the clause's own statement
  /// rather than from here.
  final double? alphaTop;
  final double? alphaBottom;

  /// The most passes the sizing loop may take. See [settlePassCap] above.
  final int settlePassCap;

  /// What this config is missing, named one at a time.
  List<String> get missing => [
    if (fcu == null) 'the concrete grade f_cu',
    if (fy == null) 'the steel grade f_y',
  ];

  /// The sentence a seismic project with no seismic case is refused with, or
  /// null when the question does not arise.
  ///
  /// It is not in [missing] on purpose: the workbook sheet carries a seismic
  /// flag for its tie spacing and has no frame behind it at all, so demanding a
  /// case there would refuse a sheet for a building that was never analysed.
  /// The rule belongs to the design that takes a frame, and [modelColumnDesign]
  /// applies it there.
  String? get seismicCaseRefusal {
    if (seismic != true || seismicCaseComputed == true) return null;
    // English in the engine, Arabic in the dictionary: a sentence an engine
    // hands to a screen has to exist in the screen's language, and an engine
    // that carries the Arabic itself is one the English UI cannot read.
    return kSeismicCaseRefusal;
  }

  final double coverMm;
  final double barDiaMm;
  final double stirrupDiaMm;
  final int nFloors;
  final int floorsPerGroup;
  final double hGroundM;
  final double hTypicalM;
  final double beamMaxDepthMm;

  /// cl 6-4-2: whether the building is braced. Three states, not two: a
  /// building whose concrete walls and four conditions have not been confirmed
  /// is not "unbraced", it is unknown - and unknown takes the tighter limit,
  /// because the tighter limit is the safe direction and the other one is not.
  final BraceState brace;

  /// The five things cl 6-4-2 asks for before a building counts as braced: the
  /// concrete walls that carry every horizontal force, continuous through the
  /// height and tied to the foundations, and the four conditions - a roughly
  /// symmetric layout, no large openings that disturb the shear deformation, no
  /// sudden change of stiffness up the height, and loads even over the full
  /// height. Each is the user's confirmation, one at a time, and each carries
  /// the clause's own words on the screen so nobody ticks a label they do not
  /// understand.
  final bool braceWallsConcrete;
  final bool braceSymmetric;
  final bool braceNoLargeOpenings;
  final bool braceNoSuddenStiffness;
  final bool braceUniformLoads;

  bool get braceAllConfirmed =>
      braceWallsConcrete &&
      braceSymmetric &&
      braceNoLargeOpenings &&
      braceNoSuddenStiffness &&
      braceUniformLoads;

  /// cl 6-4-2 as the user sees it: one row per condition, the clause's own
  /// wording in the row, and the confirmation the user gave. The wording is
  /// taken from the clause text and not renamed - a label like "symmetric"
  /// gets ticked by someone who does not know what it means.
  List<BraceCondition> get braceChecklist => [
    BraceCondition(
      code: '6-4-2 · و',
      clause:
          'حوائط خرسانية مستمرة بكامل ارتفاع المبنى ومتصلة بالأساسات وتنقل كل '
          'القوى الأفقية',
      confirmed: braceWallsConcrete,
    ),
    BraceCondition(
      code: '6-4-2 · ١',
      clause: 'توزيع متماثل تقريبا في المسقط',
      confirmed: braceSymmetric,
    ),
    BraceCondition(
      code: '6-4-2 · ٢',
      clause: 'لا فتحات كبيرة تؤثر على تشكلات القص',
      confirmed: braceNoLargeOpenings,
    ),
    BraceCondition(
      code: '6-4-2 · ٣',
      clause: 'لا تغير فجائي في الجساءة على الارتفاع',
      confirmed: braceNoSuddenStiffness,
    ),
    BraceCondition(
      code: '6-4-2 · ٤',
      clause: 'انتظام الأحمال على كامل الارتفاع',
      confirmed: braceUniformLoads,
    ),
  ];

  /// The conditions the user has not confirmed yet, in clause order.
  List<BraceCondition> get braceUnconfirmed =>
      braceChecklist.where((c) => !c.confirmed).toList();

  /// The state the limits are taken from: what the caller declared, or braced
  /// only when every condition is confirmed. Anything else stays unknown.
  BraceState get braceResolved => brace != BraceState.unknown
      ? brace
      : (braceAllConfirmed ? BraceState.braced : BraceState.unknown);

  /// The old two-state flag, kept so the wall screen and the tests that set it
  /// keep working. [brace] decides; this only fills it when the caller sets it.
  final bool braced;
  final double lambdaBraced;
  final double lambdaUnbraced;
  final double muMin;
  final double muActive;
  final double muMax;
  final double minDimMm;
  final double maxDimMm;
  final double k1;
  final double k2;
  final double rhoTrial;
  final double areaRatio;
  final double deadFactor;
  final double concreteDensity;
  final ColumnEndCase? topEndCase;
  final ColumnEndCase? bottomEndCase;

  /// H0/H stated by hand, `Inputs!C106`. Null when the tables decide it.
  final double? keManual;
  final double stirrupFactor;
  final double stirrupMaxMm;
  final double stirrupEndMm;
  final double confineMinMm;

  /// Whether the column is part of a seismic frame, from the project's own
  /// answer. Null is nobody having said: the ordinary stirrup rules apply and
  /// the card says the seismic spacing was not applied.
  final bool? seismic;

  /// Whether a seismic case has actually been computed for this building's
  /// frame. Three states, like [seismic]: null is "nobody said", and a seismic
  /// project with null here is refused rather than designed on gravity - a
  /// case that was never run and a case that was run and gave zero are not the
  /// same fact, and only one of them is a design.
  final bool? seismicCaseComputed;
  final int minBars;
  final double momentInterior;
  final double momentEdge;
  final double momentCorner;
  final double firstStoreyFactor;
  final double floorFactor;
  final int fireHours;

  /// Loads!C5 and Loads!C6: 0.67 fcu / 1.5 and fy / 1.15.
  double get fcd => 0.67 * fcu! / 1.5;
  double get fyd => fy! / 1.15;

  /// Loads!C14, the balanced depth ratio the sheet uses for its bilinear point.
  ///
  /// Derived rather than frozen: with epsilon_cu = 0.003 and Es = 200000, the
  /// balanced ratio is 0.003*Es / (0.003*Es + fy/gamma_s). At fy 400 that is
  /// 0.6330275229357798, which is his C14 to the digits he prints; at 280 it is
  /// 0.7163 and at 500 it is 0.5673, so a column at another grade was being
  /// given the fy 400 point.
  double get balancedRatio => 0.003 * 200000 / (0.003 * 200000 + fy! / 1.15);

  /// Loads!C13, the block depth factor.
  double get blockFactor => 0.8;

  /// ECP 203, cl. 6-4-7-b, p.6-55: the ceiling on longitudinal steel is set by
  /// the column's position, not one number for the whole building. 4% interior,
  /// 5% edge, 6% corner of the concrete section; never more than 8% at a lap
  /// splice.
  ///
  /// [muMax] above stays as the interior value, because it is what the sheet
  /// carries and what every row read until now; this is what a row is actually
  /// held to.
  double muMaxFor(ColumnType t) => switch (t) {
    ColumnType.interior => muMax,
    ColumnType.edge => 0.05,
    ColumnType.corner => 0.06,
    ColumnType.none => muMax,
  };

  /// Tables!C49 / C50 by bracing state.
  /// Braced only when the caller says so: an unknown building is limited as
  /// unbraced.
  bool get isBraced =>
      braceResolved == BraceState.braced ||
      (braceResolved == BraceState.unknown && braced);

  /// The sentence a card shows when the bracing was not established.
  String? get braceNote => braceResolved == BraceState.unknown
      ? 'assumed unbraced: the four conditions of cl 6-4-2 and the concrete '
            'walls that carry every horizontal force were not confirmed, so the '
            'tighter slenderness limit is used. A braced building limited as '
            'unbraced is designed heavier, never lighter'
      : null;

  double get lambdaLimit => isBraced ? lambdaBraced : lambdaUnbraced;

  /// H0/H: the factor the engineer stated, or else the pair of end cases read
  /// by the table the building is in.
  ///
  /// A stated factor (`Inputs!C106`) is the design. It is the engineer's number
  /// for this building, and the table is the default it replaces. What the table
  /// says is not hidden: [keMark] puts it on the same row, by name, whenever the
  /// table is the more conservative of the two - "the table gives 1.20 and you
  /// entered 1.00". A design that follows the stated number while the row says
  /// nothing about the table is a design the reader cannot check.
  EffectiveLength get effectiveLength {
    final double? ke = keManual;
    if (ke != null) {
      return effectiveLengthManual(
        ke: ke,
        braced: isBraced,
        top: topEndCase,
        bottom: bottomEndCase,
      );
    }
    // An unstated bracing state does not read the unbraced table and walk on:
    // H0 multiplies every slenderness number in the building, and 'assumed
    // unbraced' is a design for a building nobody described. The row names the
    // input that is missing instead.
    if (braceResolved == BraceState.unknown) {
      return const EffectiveLength(refusalKey: kEffectiveLengthBraceUnstated);
    }
    return effectiveLengthRatio(
      braced: isBraced,
      top: topEndCase,
      bottom: bottomEndCase,
      alphaTop: alphaTop,
      alphaBottom: alphaBottom,
    );
  }

  /// What the table or the equation says for these ends, beside the design when
  /// the engineer stated a factor of his own. Null when nothing is stated,
  /// because then the design already is this number.
  EffectiveLength? get keComparison {
    if (keManual == null) return null;
    return effectiveLengthRatio(
      braced: isBraced,
      top: topEndCase,
      bottom: bottomEndCase,
      alphaTop: alphaTop,
      alphaBottom: alphaBottom,
    );
  }

  /// The same effective length with the joint stiffness stated: the general
  /// route of p.6-44 instead of the tables. A stated ke does not enter here
  /// either - it is a comparison on the row, not the design.
  EffectiveLength effectiveLengthWith({
    required double? alphaTop,
    required double? alphaBottom,
  }) {
    final double? ke = keManual;
    if (ke != null) {
      return effectiveLengthManual(
        ke: ke,
        braced: isBraced,
        top: topEndCase,
        bottom: bottomEndCase,
      );
    }
    return effectiveLengthRatio(
        braced: isBraced,
        top: topEndCase,
        bottom: bottomEndCase,
        alphaTop: alphaTop,
        alphaBottom: alphaBottom,
      );
  }

  /// The sentence a row carries when the stated factor sits below the table
  /// this building's bracing state reads, or null when it does not.
  ///
  /// A mark, not a refusal: the design runs on the stated factor, and the row
  /// says what that factor is being compared with.
  String? get keMark {
    final EffectiveLength e = effectiveLength;
    final double? ke = e.ratio;
    if (!e.belowTable || ke == null) return null;
    final bool bracedNow = isBraced;
    return kEffectiveLengthBelowTable
        .replaceFirst('{0}', ke.toStringAsFixed(2))
        .replaceFirst(
          '{1}',
          bracedNow ? kEffectiveLengthTableBraced : kEffectiveLengthTableUnbraced,
        )
        .replaceFirst(
          '{2}',
          effectiveLengthLowest(braced: bracedNow).toStringAsFixed(2),
        );
  }

  /// Groups actually built, NG on the sheet: MIN(8, ROUNDUP(floors / per group)).
  int get groupCount => math.min(8, (nFloors / floorsPerGroup).ceil());

  double get sizingDenominator => k1 * fcu! + rhoTrial * (k2 * fy! - k1 * fcu!);

  double momentFactor(ColumnType t) => switch (t) {
    ColumnType.interior => momentInterior,
    ColumnType.edge => momentEdge,
    ColumnType.corner => momentCorner,
    ColumnType.none => 0,
  };

  /// Table 2-28, page 2-41, by fire rating in hours.
  double get fireCoverRequired => switch (fireHours) {
    0 => 20,
    1 => 25,
    2 => 40,
    3 => 45,
    _ => 50,
  };

  /// The same config, with the three numbers that belong to the building taken
  /// from the building. A storey count, a ground-floor height and a typical
  /// height are not engine constants: a default of five storeys at 3.5 and 3.0
  /// designed a seven-storey model as five and nothing on any card said so.
  ColumnsConfig withBuilding({
    required int nFloors,
    required double hGroundM,
    required double hTypicalM,
  }) => ColumnsConfig(
    fcu: fcu,
    fy: fy,
    coverMm: coverMm,
    barDiaMm: barDiaMm,
    stirrupDiaMm: stirrupDiaMm,
    nFloors: nFloors,
    floorsPerGroup: floorsPerGroup,
    hGroundM: hGroundM,
    hTypicalM: hTypicalM,
    beamMaxDepthMm: beamMaxDepthMm,
    brace: brace,
    braceWallsConcrete: braceWallsConcrete,
    braceSymmetric: braceSymmetric,
    braceNoLargeOpenings: braceNoLargeOpenings,
    braceNoSuddenStiffness: braceNoSuddenStiffness,
    braceUniformLoads: braceUniformLoads,
    braced: braced,
    lambdaBraced: lambdaBraced,
    lambdaUnbraced: lambdaUnbraced,
    muMin: muMin,
    muActive: muActive,
    muMax: muMax,
    minDimMm: minDimMm,
    maxDimMm: maxDimMm,
    k1: k1,
    k2: k2,
    rhoTrial: rhoTrial,
    areaRatio: areaRatio,
    deadFactor: deadFactor,
    concreteDensity: concreteDensity,
    topEndCase: topEndCase,
    bottomEndCase: bottomEndCase,
    keManual: keManual,
    stirrupFactor: stirrupFactor,
    stirrupMaxMm: stirrupMaxMm,
    stirrupEndMm: stirrupEndMm,
    confineMinMm: confineMinMm,
    minBars: minBars,
    momentInterior: momentInterior,
    momentEdge: momentEdge,
    momentCorner: momentCorner,
    firstStoreyFactor: firstStoreyFactor,
    floorFactor: floorFactor,
    fireHours: fireHours,
  );
}

/// One column location: the reaction and moments the beam analysis gives it.
/// The reaction is O on the sheet, which the workbook reads from two hand-mapped
/// cells of the Calc sheet per location (docs/analysis/columns_load_map.csv).
class ColumnLocation {

  const ColumnLocation({
    required this.id,
    required this.type,
    required this.reactionKN,
    this.deadKN,
    required this.baseDeadKN,
    required this.mxKNm,
    required this.myKNm,
    this.mxByStoreyKNm = const [],
    this.myByStoreyKNm = const [],
    this.governingStorey,
    this.sourceCells = '',
    this.floors,
    this.fromFloor = 1,
    this.combinationAxialKN,
    this.combinationLabel,
    this.beamDepthMm,
    this.alphaTop,
    this.alphaBottom,
  });

  final int id;
  final ColumnType type;
  final double reactionKN;

  /// The dead part of [reactionKN], kN, positive downwards. The footing's
  /// sliding and overturning checks and the seismic tie need the dead load on
  /// the column, and a total that mixes live with dead is not it: a footing
  /// checked on dead plus live is checked on a load that is not always there.
  ///
  /// Same load, same split: `deadPartKNm` in beam_loads.dart is what the frame
  /// carries as dead, so this and the frame's dead are one number.
  ///
  /// Null when the source holds one reaction and no split - the workbook's
  /// cells do. Null is "not held", and a check that needs it says so; the
  /// sheet's total is not the dead load and is not passed off as one.
  /// The dead load one storey of this column carries, kN. The column's own
  /// design reads this: a column is designed storey by storey.
  final double? deadKN;

  /// The dead load the base carries, kN: the per-storey one times the storeys
  /// the column stands through. The footing stands under the whole column, not
  /// under its bottom storey, so it reads this - and the two are not the same
  /// number under two names.
  final double? baseDeadKN;
  final double mxKNm;
  final double myKNm;



  /// The floors this column stands on, or null for the building's own count.
  ///
  /// A column under a hole that starts at the third floor stands on two, and
  /// it is sized on two: the accumulation below multiplies a per-floor
  /// reaction by the storeys above the group, and a storey the column is not
  /// there for is not a storey it carries.
  final int? floors;

  /// The first floor it stands on. A column that starts above the ground is
  /// carried by the floor below it and has no footing under it.
  final int fromFloor;

  /// The joint moment at each storey, bottom first, from the plane frame. The
  /// card prints these so a column group that covers several floors shows what
  /// each floor gives instead of one number repeated.
  final List<double> mxByStoreyKNm;
  final List<double> myByStoreyKNm;

  /// Which of this column's storeys the design moment came from, 1 being the
  /// lowest it stands on.
  ///
  /// A column can be designed on a moment of zero about one axis and grow: the
  /// envelope keeps the pair of the storey whose resultant is largest, so a
  /// column governed about its other axis reads Mx = 0 and looks like a column
  /// sized on nothing. Naming the storey is what turns that number into an
  /// answer.
  final int? governingStorey;
  final String sourceCells;

  /// The factored axial the governing combination puts on this column at each
  /// storey, index 0 being the first storey above the base, from the frame.
  ///
  /// Null when no combination was built for this column, and then the design
  /// carries its reaction as it always did. When it is here it is the number
  /// the column is designed on: the reaction times a factor is the app's own
  /// arithmetic, and this is the clause's.
  final List<double>? combinationAxialKN;

  /// The equation and page that produced [combinationAxialKN], so the card can
  /// print what the column was designed on instead of a bare number.
  final String? combinationLabel;

  /// The deepest beam framing into this column, mm, from the beam designs.
  ///
  /// The clear height is the storey height less this, and the slenderness ratio
  /// is measured on the clear height - so a column with a 900 mm beam beside it
  /// is a shorter, stiffer column than the same column with a 450 mm one. Null
  /// here falls back to the config's single number, which is what the sheet
  /// does and what a design with no beam analysis has.
  final double? beamDepthMm;

  /// Eq [6-35] alpha at the two ends, computed from the members meeting the
  /// joint. Given, the effective length is the general route of p.6-44; null,
  /// the design falls back to the tables and says so.
  final double? alphaTop;
  final double? alphaBottom;

  bool get active => type != ColumnType.none;
}

/// One storey group of one column location: one row of the sheet.
/// The seismic confinement spacing of cl 6-8-2-2-3, printed p.6-84 (PDF 277).
///
/// `s0` in the critical region is the least of:
///
///   - 8 x the smallest longitudinal bar, at f_y 420 N/mm2
///   - **6 x the smallest longitudinal bar, at f_y 500 N/mm2**
///   - 24 x the stirrup diameter
///   - half the least dimension of the section
///   - 150 mm
///
/// The two bar cases are the clause's own, and the clause prints nothing for a
/// steel between them; 500 and above takes 6, everything below takes 8, and the
/// band in between is not interpolated because the code does not say to. The
/// spacing elsewhere is 2 s0 capped at 200 mm, and the first stirrup sits at
/// s0/2 from the beam-column interface.
///
/// This is the rule the engine did not have: it is not the ordinary stirrup
/// spacing (15 x bar, 200 cap, 100 at the ends), and a column designed with the
/// ordinary one under a seismic heading is a drawing claiming a check nobody
/// made.
({double s0Mm, String governedBy}) seismicConfinementSpacing({
  required double smallestBarMm,
  required double stirrupDiaMm,
  required double leastSideMm,
  required double fy,
}) {
  final barFactor = fy >= 500 ? 6.0 : 8.0;
  final candidates = <(double, String)>[
    (barFactor * smallestBarMm, '${barFactor.toStringAsFixed(0)} d_b'),
    (24 * stirrupDiaMm, '24 d_s'),
    (leastSideMm / 2, 'نصف أصغر بعد'),
    (150.0, '150 مم'),
  ];
  var best = candidates.first;
  for (final c in candidates) {
    if (c.$1 < best.$1) best = c;
  }
  return (s0Mm: best.$1, governedBy: best.$2);
}

/// How far down the column the critical region reaches.
///
/// cl 6-8-2, printed p.6-80 (PDF 271), in words: «في الأعمدة: مسافة ... من وجه
/// اتصال العمود مع الكمرة عند كل من طرفي العمود ... حيث (t) تساوي القيمة الأكبر
/// من: سُدس الارتفاع الصافي للعمود، البُعد الأكبر لقطاع العمود، ٥٠٠ مم». So the
/// region at each end is the largest of a sixth of the column's clear height,
/// its largest section dimension, and 500 mm.
double confinementRegionMm({
  required double clearHeightMm,
  required double bMm,
  required double hMm,
}) {
  final largestSide = bMm > hMm ? bMm : hMm;
  var t = clearHeightMm / 6.0;
  if (largestSide > t) t = largestSide;
  if (500 > t) t = 500;
  return t;
}

/// The rest of the column's height: 2 s0, capped at 200 mm (cl 6-8-2-2-3).
double confinementSpacingElsewhere(double s0Mm) => math.min(2 * s0Mm, 200.0);

/// ECP 203-2025, tables 6-7 and 6-8 on p.6-43 and the exception table 6-9-a
/// on the same page, for a rectangular column.
///
/// Table 6-7 prints the boundary between a short and a slender column: 15 for
/// a braced building, 10 for an unbraced one, against lambda_b. Table 6-8
/// prints the largest slenderness a slender column may have at all: 30 braced,
/// 23 unbraced. Table 6-9-a lifts that cap to 35 braced and 25 unbraced when
/// e/t is not over 0.05 and Pu,applied/Pu is not over 0.50.
///
/// The engine read neither cap: lambda was computed and compared with table
/// 6-7 only to decide whether a second-order term is added, so a column at
/// lambda 40 in a braced building was designed and printed as if the paper had
/// no ceiling for it.
///
/// The third row of table 6-9-a (30 at 0.30) is not applied. Its column-case
/// cell is printed empty, and a relaxation read off an empty cell is a number
/// the paper does not print; the tighter cap stands, and the note says so.
enum SlendernessState { short, slender, refused }

class SlendernessVerdict {
  const SlendernessVerdict({
    required this.ratio,
    required this.shortLimit,
    required this.maxLimit,
    required this.allowedLimit,
    required this.state,
    this.noteKey,
    this.noteArgs = const <String>[],
  });

  final double ratio;
  final double shortLimit;
  final double maxLimit;
  final double allowedLimit;
  final SlendernessState state;
  final String? noteKey;
  final List<String> noteArgs;

  bool get refused => state == SlendernessState.refused;
}

const String kSlendernessTable69Applied =
    'Table 6-9-a lifts the cap to {0}: e/t is {1} against 0.05 and '
    'Pu,applied/Pu is {2} against 0.50, so the column is designed as slender.';

const String kSlendernessOverTable68 =
    'The slenderness ratio {0} is over the cap of {1} in table 6-8 (p.6-43) and '
    'the column is refused: e/t is {2} against 0.05 and Pu,applied/Pu is {3} '
    'against 0.50, so the exception of table 6-9-a does not reach it.';

const String kSlendernessTable69RowNotApplied =
    'table 6-9-a prints a third row (30 at 0.30) with its column-case cell '
    'empty; it is not applied, and the tighter cap stands';

/// The verdict for one column, from lambda_b, the larger of e/t on the two
/// axes, and Pu,applied/Pu. The larger e/t governs: the clause prints one
/// ratio and a biaxial column has two, and reading it as one direction would
/// widen the exception. That is this engine's reading, not the page's words.
SlendernessVerdict slendernessVerdict({
  required double lambda,
  required bool braced,
  required double eOverT,
  required double loadRatio,
}) {
  final shortLimit = braced ? 15.0 : 10.0;
  // The cap is table 6-8 on p.6-43: 30 braced, 23 unbraced, and it is the same
  // for every load ratio. Table 6-9-b on p.6-44, whose 28 / 20 / 23 are
  // conditioned on the load ratio, is the table for CIRCULAR columns - reading
  // its numbers onto a rectangular one is reading another column's exception.
  // The relaxation that does apply here is table 6-9-a, applied below.
  final double maxLimit = braced ? 30.0 : 23.0;
  if (lambda <= shortLimit) {
    return SlendernessVerdict(
      ratio: lambda,
      shortLimit: shortLimit,
      maxLimit: maxLimit,
      allowedLimit: shortLimit,
      state: SlendernessState.short,
    );
  }
  if (lambda <= maxLimit) {
    return SlendernessVerdict(
      ratio: lambda,
      shortLimit: shortLimit,
      maxLimit: maxLimit,
      allowedLimit: maxLimit,
      state: SlendernessState.slender,
    );
  }
  final lifted = braced ? 35.0 : 25.0;
  if (eOverT <= 0.05 + 1e-9 && loadRatio <= 0.50 + 1e-9 && lambda <= lifted) {
    return SlendernessVerdict(
      ratio: lambda,
      shortLimit: shortLimit,
      maxLimit: maxLimit,
      allowedLimit: lifted,
      state: SlendernessState.slender,
      noteKey: kSlendernessTable69Applied,
      noteArgs: [
        lifted.toStringAsFixed(0),
        eOverT.toStringAsFixed(4),
        loadRatio.toStringAsFixed(3),
      ],
    );
  }
  return SlendernessVerdict(
    ratio: lambda,
    shortLimit: shortLimit,
    maxLimit: maxLimit,
    allowedLimit: maxLimit,
    state: SlendernessState.refused,
    noteKey: kSlendernessOverTable68,
    noteArgs: [
      lambda.toStringAsFixed(2),
      maxLimit.toStringAsFixed(0),
      eOverT.toStringAsFixed(4),
      loadRatio.toStringAsFixed(3),
    ],
  );
}

class ColumnGroupResult {
  /// The share of the analysis joint moment this group is designed on: 1.0 for
  /// the top group, 0.5 for every group below it. The sheet prints it beside
  /// the design moment, because a moment that is a share of another number is a
  /// number the reader has to know the share of.
  final double momentShare;

  ColumnGroupResult({
    required this.momentShare,
    required this.code,
    required this.type,
    required this.group,
    required this.active,
    required this.groupHeightM,
    required this.clearHeightM,
    required this.reactionKN,
    required this.storeyLoadKN,
    required this.settled,
    this.sizeSettled = true,
    this.sizeShortfallMm = 0,
    required this.settlePasses,
    required this.momentFactor,
    required this.mxKNm,
    required this.myKNm,
    this.sheetMxKNm = 0,
    this.sheetMyKNm = 0,
    this.alphaTop,
    this.alphaBottom,
    this.designedLengthRatio,
    this.lengthSource,
    this.mxByStoreyKNm = const [],
    this.myByStoreyKNm = const [],
    this.governingStorey,
    required this.mdXKNm,
    required this.mdYKNm,
    required this.mEqXKNm,
    required this.mEqYKNm,
    required this.puKN,
    required this.lambda,
    required this.slenderness,
    required this.requiredAreaMm2,
    required this.computedBMm,
    required this.computedHMm,
    required this.bMm,
    required this.hMm,
    required this.sizeFromRowAbove,
    required this.sizeIterated,
    required this.sizeCarriedByStep,
    required this.sizeSteps,
    required this.requiredBAtSizeMm,
    required this.requiredHAtSizeMm,
    required this.publishedCarriesDemand,
    required this.axialAsMm2,
    required this.asMinMm2,
    required this.asMinFloorMm2,
    required this.asMinStrengthMm2,
    required this.asProvidedMm2,
    required this.barCount,
    required this.barsPerFaceB,
    required this.barsPerFaceH,
    required this.steelPct,
    required this.steelMaxPct,
    required this.steelOverMax,
    required this.pCapKN,
    required this.axialUtil,
    required this.pdKN,
    required this.mCapXKNm,
    required this.mCapYKNm,
    required this.bendingUtil,
    required this.scCapXKNm,
    required this.scDeltaPct,
    required this.stirrupMidMm,
    required this.stirrupEndMm,
    required this.confineLengthMm,
    required this.stirrupCount,
    required this.stirrupLengthM,
    required this.mainSteelKg,
    required this.stirrupSteelKg,
    required this.steelKg,
    required this.concreteM3,
    required this.barDiaMm,
    required this.stirrupDiaMm,
    required this.tie,
    this.keMark,
  });

  final String code;

  /// The mark a stated effective-length factor earns when it sits below the
  /// table: the row is designed on the stated value and says so.
  final String? keMark;

  final ColumnType type;
  final int group;
  final bool active;
  final double groupHeightM;
  final double clearHeightM;
  final double reactionKN;
  final double storeyLoadKN;

  /// Whether the sizing loop stopped because nothing moved, rather than because
  /// it ran out of passes.
  final bool settled;

  /// False when the section loop ran out of passes with the demand still above
  /// the size it stopped on. The section is then smaller than what it is sized
  /// for, and the row says so instead of publishing it as a design.
  final bool sizeSettled;

  /// How far the demand was above the published section, mm, on the larger of
  /// the two sides. Zero when the section met its demand.
  final double sizeShortfallMm;

  /// How many passes it took. Six is the cap; a row that used all six and was
  /// still moving did not settle.
  final int settlePasses;

  /// The row's convergence in the sheet's own words, and the refusal when it
  /// did not settle.
  ///
  /// A row that did not settle has a section sized against the pass before its
  /// own last change, so the load on it is short and the section is small. It is
  /// refused here rather than printed: the numbers on the row are what the loop
  /// reached, not a design.
  String get convergenceCheck => !settled
      ? 'REVIEW: did not settle in $settlePasses passes - the section was still '
            'growing when the loop stopped, so the load on it is short by its '
            'own last increment of self weight and this row is not a design'
      : !sizeSettled
      ? 'REVIEW: the section did not meet its own demand in the passes it took '
            '(${sizeShortfallMm.toStringAsFixed(0)} mm short)'
      : 'OK settled in $settlePasses passes';
  final double momentFactor;
  final double mxKNm;
  final double myKNm;

  /// Eq [6-35] alpha at each end of this column, or null where the location
  /// was built without one. The report prints them so the assumption a base end
  /// carries - 10, the pinned limit of p.6-45, ب - is on the sheet rather than
  /// in the engine's head.
  final double? alphaTop;
  final double? alphaBottom;

  /// H_e/H_o this column was actually designed on: the one number the two
  /// alphas produce, through 6-33a or 6-34a. The sheet prints it beside them,
  /// because the alphas are the input and this is what entered the design.
  final double? designedLengthRatio;

  /// Where that ratio came from, in the clause's own terms: the table with its
  /// case pair, or the equation with its alphas, or the larger of the two and
  /// the reason. A number on a sheet without its source is a number the reader
  /// cannot check.
  final String? lengthSource;

  /// The design moment this row would have under the sheet's own
  /// approximation: every group except the top one at half the frame's moment.
  ///
  /// It is not a design value and nothing is sized on it. The decision of
  /// 26 December was that the frame governs - the moment in [mxKNm] is already
  /// the member's own, from a frame that distributes at the nodes, so halving
  /// it is a second distribution nobody's clause asks for and it leaves the
  /// column designed for half its moment. The sheet's number stays on the row
  /// so the engineer sees the difference instead of losing it.
  final double sheetMxKNm;
  final double sheetMyKNm;

  /// The joint moment at each storey, bottom first, from the plane frame, so a
  /// group covering several floors shows what each floor gives.
  final List<double> mxByStoreyKNm;
  final List<double> myByStoreyKNm;

  /// The storey whose moment pair this group is designed on, 1 being the lowest
  /// the column stands on; null when no envelope reached it.
  ///
  /// It is on the row because Mx can be zero here while the column grows: the
  /// governing pair is kept whole, so a column governed about its other axis
  /// prints Mx = 0 and a bigger section, which reads as a column sized on
  /// nothing until the storey is named.
  final int? governingStorey;

  /// The design moments the steel and the capacity checks are made against.
  final double mdXKNm;
  final double mdYKNm;

  /// The equivalent single-axis moments the bending check compares with the two
  /// capacities, after the biaxial beta. The strain-compatibility cross-check
  /// uses the same two.
  final double mEqXKNm;
  final double mEqYKNm;
  final double puKN;
  final double lambda;

  /// Lambda against tables 6-7, 6-8 and 6-9-a: short, slender, or refused.
  final SlendernessVerdict slenderness;
  final double requiredAreaMm2;
  final double computedBMm;
  final double computedHMm;
  final double bMm;
  final double hMm;
  final bool sizeFromRowAbove;

  /// The damped loop moved away from the size the first pass asked for, so the
  /// published size is a settled one rather than a first guess.
  final bool sizeIterated;

  /// The loop came to rest one grid step under its own demand and took that
  /// step. The published size is the size its demand asks for at that size.
  final bool sizeCarriedByStep;

  /// How many damped steps the loop took.
  final int sizeSteps;

  /// The size the demand asks for at the published size: f(b, h) evaluated at
  /// the published b and h. The published size carries its demand when this is
  /// no larger than the published size.
  final double requiredBAtSizeMm;
  final double requiredHAtSizeMm;

  /// The live check, not a label: the published size against its own demand.
  /// True when the size the demand asks for at the published size fits inside
  /// the published size, and the magnified axial at that size fits inside the
  /// capacity at that size. It can fail: a section one grid step smaller than
  /// its demand needs fails it, and so does any section he types that does not
  /// carry its load.
  final bool publishedCarriesDemand;
  final double axialAsMm2;
  final double asMinMm2;

  /// The two limbs of the minimum longitudinal steel, cl 6-4-7 (أ) - printed
  /// «٧-٤-٦» - on p.6-55: the floor on the actual section, and the strength limb on the
  /// factored load, which rises with the slenderness. The row says which of the
  /// two governed, so both are kept rather than only their maximum.
  final double asMinFloorMm2;
  final double asMinStrengthMm2;
  final double asProvidedMm2;
  final int barCount;
  final int barsPerFaceB;
  final int barsPerFaceH;
  final double steelPct;

  /// The ceiling this row's own position sets, from ECP 203 cl. 6-4-7-b.
  final double steelMaxPct;

  /// The ring is over that ceiling: a section that cannot be built, whatever
  /// its capacity says.
  final bool steelOverMax;

  final double pCapKN;

  /// The magnified axial the utilisation divides: Pu raised for slenderness and
  /// for the eccentricity the joint moments give it. The ratio on the sheet is
  /// this over the capacity, and the sheet prints this so the ratio divides.
  final double pdKN;
  final double axialUtil;
  final double mCapXKNm;
  final double mCapYKNm;
  final double bendingUtil;
  final double scCapXKNm;
  final double scDeltaPct;
  final double stirrupMidMm;
  final double stirrupEndMm;
  final double confineLengthMm;
  final int stirrupCount;
  final double stirrupLengthM;
  final double mainSteelKg;
  final double stirrupSteelKg;
  final double steelKg;
  final double concreteM3;
  final double barDiaMm;
  final double stirrupDiaMm;

  /// The tie as a detail: shape, net dimensions, cover, hook, cut length and
  /// the zones its count comes from. The quantities above are read off it, so
  /// the drawing and the schedule show the numbers the design used.
  final StirrupDetail tie;

  double get minDimMm => math.min(bMm, hMm);
  bool get axialSteelGoverns => axialAsMm2 > asMinMm2;
  String get barLayout => '$barCountΦ${barDiaMm.round()}';
}

/// The minimum longitudinal steel of a column: the clause's percentage of the
/// section resolved through the same resistance equation the design uses,
/// floored by the active minimum.
///
/// The percentage is a constant that now has a source: `muMin` defaults to
/// 0.008, which is the 0.80 per cent floor of cl 6-4-7 (أ) printed on p.6-55
/// (Eq [6-48] 0.25 + 0.015 lambda for a rectangular section, and 1.2 per cent
/// of the spiral core for a spiral column). It was written here before the page
/// was read; the page agrees with the number. The earlier text said — the only
/// percentage read is 1 to 6 per cent of (Ag - As) for a composite column,
/// 4-2-1-2-4-6 item 6, p.4-13. Recorded in specs/findings.md. It lives in one
/// constant so a change moves the tests with it.
/// ECP 203-2025, cl 6-4-3, printed p.6-42: «في جميع الأحوال يجب ألا يقل مقدار
/// اللامركزية ... عن القيمة الأكبر مما يلي: أ. 0.05 من بعد العمود في اتجاه هذا
/// البعد. ب. 20 مم.»
///
/// The two branches of the engine disagreed about it. The P e_min branch read
/// max(0.05 b, 20); the eccentricity that feeds the amplified load read 0.05 b
/// alone, so a 250 mm column was reduced by 12.5 mm on one line and 20 mm on
/// the next. One function, both branches.
double minEccentricityMm(double sideMm) => math.max(0.05 * sideMm, 20);

double columnMinSteelMm2({
  required double mu,
  required double pdKN,
  required double k1,
  required double k2,
  required double fcu,
  required double fy,
  required double muActive,
  required double areaMm2,
}) =>
    columnMinSteelLimbs(
      mu: mu,
      pdKN: pdKN,
      k1: k1,
      k2: k2,
      fcu: fcu,
      fy: fy,
      muActive: muActive,
      areaMm2: areaMm2,
    ).governingMm2;

/// The same minimum, with the two limbs it is the greater of.
///
/// cl 6-4-7 (أ) puts the minimum at a percentage of the section required by
/// calculation, and never less than 0.60 percent of the actual section. The row
/// that reports it has to say which of the two governed: a maximum printed
/// without its terms is a number the reader cannot check.
({double strengthMm2, double floorMm2, double governingMm2}) columnMinSteelLimbs({
  required double mu,
  required double pdKN,
  required double k1,
  required double k2,
  required double fcu,
  required double fy,
  required double muActive,
  required double areaMm2,
}) {
  final fromRatio = mu * pdKN * 1000 / (k1 * fcu + mu * (k2 * fy - k1 * fcu));
  final activeFloor = muActive * areaMm2;
  return (
    strengthMm2: fromRatio,
    floorMm2: activeFloor,
    governingMm2: fromRatio > activeFloor ? fromRatio : activeFloor,
  );
}

double _ceilTo(double v, double step) => (v / step).ceilToDouble() * step;
double _floorTo(double v, double step) => (v / step).floorToDouble() * step;

/// The whole design: every location, every group, plus the sheet's summary.
class ColumnsDesign {
  ColumnsDesign(
    this.config,
    this.locations, {
    this.overrides = const {},
    this.heldMm = const {},
    this.unanalysed = const [],
  }) {
    // A project that does not hold the column's grades gets no design at all,
    // not a design on a default. The refusal sentence is spoken by
    // [convergeColumns] and by the screen; here the design stays empty so a
    // caller that skips the check still cannot read a number off it.
    if (config.missing.isNotEmpty) return;
    _run();
  }

  /// Columns the frame analysis did not reach, by column code, and which are
  /// therefore not designed at all.
  ///
  /// A column with no joint moment has no biaxial design: the size it would
  /// come out at is the size of a column carrying no moment, which is a number
  /// nobody computed. It is refused here and named, never designed on a zero
  /// that stands in for a missing analysis.
  final List<String> unanalysed;

  /// True when every column in the model has an analysis result behind it.
  bool get everyColumnAnalysed => unanalysed.isEmpty;

  /// The groups whose sizing loop stopped while still moving, by code.
  ///
  /// A group here has a section the loop reached and not a section it settled
  /// on: the load on it is short by its own last increment of self weight. It is
  /// named rather than dropped, because a column missing from the table reads as
  /// a column the building does not have.
  List<ColumnGroupResult> get unsettled =>
      [for (final g in groups) if (!g.settled) g];

  /// The sentence a design with a group that did not settle is refused with, or
  /// null when every group settled.
  /// H0/H and the table it came from, or why there is none. A design whose
  /// ends were never stated has no groups, and this is the sentence that says
  /// so: the card prints it instead of an empty schedule.
  EffectiveLength get effectiveLength => config.effectiveLength;

  /// True when the column has no effective length and therefore no design.
  bool get effectiveLengthRefused => !config.effectiveLength.ok;

  /// The refusal a screen prints when a group's section did not meet its own
  /// demand: the code the outcome type already carries, with the two numbers it
  /// needs. It is a refusal and not a review sentence because the section on the
  /// row is smaller than what it was sized for, and nothing downstream of it is
  /// a design.
  Refused<ColumnGroupResult>? get sizeRefusal {
    final List<ColumnGroupResult> short =
        [for (final g in groups) if (!g.sizeSettled) g];
    if (short.isEmpty) return null;
    final ColumnGroupResult worst = short.reduce(
      (ColumnGroupResult a, ColumnGroupResult b) =>
          a.sizeShortfallMm >= b.sizeShortfallMm ? a : b,
    );
    return Refused<ColumnGroupResult>(
      code: RefusalCode.didNotSettle,
      numbers: <String, double>{
        RefusalKeys.passes: worst.sizeSteps.toDouble(),
        RefusalKeys.limit: 44,
        RefusalKeys.shortfall: worst.sizeShortfallMm,
      },
      rows: short,
      detail: 'the section loop stopped with the demand still above the size',
    );
  }

  String? get convergenceRefusal {
    final u = unsettled;
    if (u.isEmpty) return null;
    final names = u.map((g) => g.code).join(', ');
    return 'the sizing loop did not settle on ${u.length} group(s): $names - '
        'the section on each was still growing when the loop stopped, so the '
        'load it was sized on is short by its own last increment of self weight';
  }

  final ColumnsConfig config;
  final List<ColumnLocation> locations;

  /// What he typed on a column card, by 'C8-G1:b', 'C8-G1:h' and 'C8-G1:pu'.
  /// The engine sizes every row; a value here replaces the engine's own for
  /// that row, and every check is made on the value he set.
  final Map<String, double> overrides;

  /// Sections held by the convergence loop because the design alternates
  /// between two sizes on them, by 'C8-G1'. The loop holds the larger of the
  /// pair, which carries its own demand, and the row is designed and checked at
  /// the section that will be built, not at the smaller one it asks for.
  final Map<String, int> heldMm;

  final List<ColumnGroupResult> groups = [];
  final List<List<ColumnGroupResult>> byLocation = [];

  /// Why this design has no rows, when it has locations and still produced
  /// none. A design that returns an empty list and says nothing is the screen
  /// showing nothing for a reason nobody can read: the engineer sees an empty
  /// page and cannot tell a refusal from a building with no columns.
  String? get refusal {
    if (groups.isNotEmpty || locations.isEmpty) return null;
    if (!config.effectiveLength.ok) return kNoEffectiveLength;
    return null;
  }

  double get concreteM3 => groups.fold(0.0, (s, g) => s + g.concreteM3);
  double get steelT => groups.fold(0.0, (s, g) => s + g.steelKg) / 1000.0;
  double get maxDimMm => groups.isEmpty
      ? 0
      : groups.map((g) => math.max(g.bMm, g.hMm)).reduce(math.max);
  double get minDimUsedMm =>
      groups.isEmpty ? 0 : groups.map((g) => g.minDimMm).reduce(math.min);
  int get activeColumns => byLocation.where((l) => l.isNotEmpty).length;
  bool get fireCoverPass => config.coverMm >= config.fireCoverRequired;

  void _run() {
    for (final loc in locations) {
      final rows = _designLocation(loc);
      byLocation.add(rows);
      groups.addAll(rows);
    }
  }

  List<ColumnGroupResult> _designLocation(ColumnLocation loc) {
    if (!loc.active) return const [];
    final c = config;
    // No ratio, no design: an H0 taken from nowhere is a slenderness nobody
    // computed, and every number below - the section, the steel, the verdict -
    // is sized on it.
    final ho = (loc.alphaTop != null && loc.alphaBottom != null)
        ? c.effectiveLengthWith(
            alphaTop: loc.alphaTop,
            alphaBottom: loc.alphaBottom,
          )
        : c.effectiveLength;
    if (!ho.ok) return const [];
    // The column's own storeys, not the building's: a column that stops above
    // the second floor is two storeys of load and two storeys of ties.
    final columnFloors = loc.floors == null || loc.floors! < 1
        ? c.nFloors
        : loc.floors!;
    final ng = math.min(8, (columnFloors / c.floorsPerGroup).ceil());

    final height = List<double>.filled(8, 0);
    final clear = List<double>.filled(8, 0);
    final storeyLoad = List<double>.filled(8, 0);
    final above = List<double>.filled(8, 0);
    // Whether each group's section meets its own demand at the size the loop
    // stopped on, and by how much it falls short when it does not.
    final sizeSettledBy = List<bool>.filled(8, true);
    final sizeShortfallBMm = List<double>.filled(8, 0);
    final sizeShortfallHMm = List<double>.filled(8, 0);
    final selfEstimate = List<double>.filled(8, 0);
    final puBase = List<double>.filled(8, 0);

    for (var i = 0; i < ng; i++) {
      final g = i + 1;
      final j = (g - 1) * c.floorsPerGroup + 1;
      final k = math.min(g * c.floorsPerGroup, columnFloors);
      final count = k - j + 1;
      height[i] = g == 1
          ? c.hGroundM + (count - 1) * c.hTypicalM
          : count * c.hTypicalM;
      clear[i] =
          (g == 1 ? math.max(c.hGroundM, c.hTypicalM) : c.hTypicalM) -
          (loc.beamDepthMm ?? c.beamMaxDepthMm) / 1000.0;
    }

    // Top down: the weight of the columns above feeds the group below it.
    for (var i = ng - 1; i >= 0; i--) {
      final g = i + 1;
      final j = (g - 1) * c.floorsPerGroup + 1;
      // The combination's own axial at the storey the group starts on, when the
      // frame and the clause produced one. The reaction times a factor stays
      // for a column with no combination behind it.
      final List<double>? combo = loc.combinationAxialKN;
      final int storey = loc.fromFloor - 1 + j;
      storeyLoad[i] = combo != null && storey >= 1 && storey <= combo.length
          ? combo[storey - 1]
          : loc.reactionKN *
              (c.firstStoreyFactor + (columnFloors - j) * c.floorFactor);
      var q = 0.0;
      for (var k = i + 1; k < ng; k++) {
        q += selfEstimate[k];
      }
      above[i] = q;
      final requiredArea = (storeyLoad[i] + q) * 1000.0 / c.sizingDenominator;
      selfEstimate[i] =
          c.deadFactor *
          c.concreteDensity *
          math.max(requiredArea, c.minDimMm * c.minDimMm) /
          1000000.0 *
          height[i] *
          1.1;
      puBase[i] = storeyLoad[i] + q + selfEstimate[i];
    }

    final lambdaLimit = c.lambdaLimit;
    final an = List<double>.filled(8, 0);
    final ao = List<double>.filled(8, 0);
    final ap = List<double>.filled(8, 0);
    final aq = List<double>.filled(8, 0);
    final zReq = List<double>.filled(8, 0);
    final iterated = List<bool>.filled(8, false);
    final carried = List<bool>.filled(8, false);
    final steps = List<int>.filled(8, 0);
    final fromAbove = List<bool>.filled(8, false);

    double secondOrder(double lam, double divisor, double minDim) =>
        lam / minDim > lambdaLimit ? lam * lam / (2000 * divisor) : 0.0;

    (double, double) sizeFrom(
      double t,
      double factor,
      double b0,
      double h0,
      double ex,
      double ey,
      double lam,
    ) {
      final pd = math.max(
        t * factor,
        t *
            (1 +
                6 *
                    math.max(
                      0,
                      ex + secondOrder(lam, b0, math.min(b0, h0)) - minEccentricityMm(b0),
                    ) /
                    b0 +
                6 *
                    math.max(
                      0,
                      ey + secondOrder(lam, h0, math.min(b0, h0)) - minEccentricityMm(h0),
                    ) /
                    h0),
      );
      final b = math.max(
        c.minDimMm,
        _ceilTo(math.sqrt(pd * 1000 / c.sizingDenominator / c.areaRatio), 50),
      );
      final h = math.max(c.minDimMm, _ceilTo(b * c.areaRatio, 50));
      return (b, h);
    }

    for (var i = 0; i < ng; i++) {
      final factor = c.momentFactor(loc.type);
      // The design moment at the joint is a **share** of the analysis moment,
      // not the whole of it: the frame analysis distributes a joint's moment
      // over the members that meet there by their stiffness, and taking the
      // whole moment on one column counts it twice - once in the analysis and
      // again in the design. The top group takes the whole joint (there is
      // nothing above it to share with); every group below takes half, because
      // the column above and the column below carry the same joint between
      // them. ECP 2025, 6-4: the column's design moment is the one the analysis
      // gives at its end.
      const double share = 1.0;
      final double sheetShare = i + 1 == ng ? 1.0 : 0.5;
      final t = puBase[i];
      final lam = ho.ratio! * clear[i] * 1000;
      final ex = t > 0 ? share * loc.mxKNm * 1000 / t : 0.0;
      final ey = t > 0 ? share * loc.myKNm * 1000 / t : 0.0;
      final z = t * factor * 1000 / c.sizingDenominator;
      zReq[i] = z;
      final b0 = math.max(c.minDimMm, _ceilTo(math.sqrt(z / c.areaRatio), 50));
      final h0 = math.max(c.minDimMm, _ceilTo(b0 * c.areaRatio, 50));
      // The damped step: d <- (d + f(d)) / 2, rounded once per step and
      // rounded down, so a step can never round itself up into a size its own
      // demand did not ask for, and no MAX over passes can publish a number the
      // loop did not settle on. What is published is the size the loop came to
      // rest at, not whichever pass happened to be last.
      var b = b0;
      var h = h0;
      var n = 0;
      var tookCarryStep = false;
      // The loop has two ways out: it rests because the section meets its own
      // demand, or it runs out of passes with the demand still above it. The
      // second is a section smaller than what it is sized for, and it used to
      // leave no trace: the count was stored and nothing read it.
      while (n < 40) {
        final s = sizeFrom(t, factor, b, h, ex, ey, lam);
        final nb = math.max(c.minDimMm, _floorTo((b + s.$1) / 2, 50));
        final nh = math.max(c.minDimMm, _floorTo((h + s.$2) / 2, 50));
        n++;
        if (nb == b && nh == h) break;
        b = nb;
        h = nh;
      }
      // The mean of a size and the size one grid step above it floors back to
      // the same size, so the damped step can rest one step under its own
      // demand. That gap is closed here, once, by taking the size the demand
      // asks for at the size the loop rested on. It is taken, not iterated: a
      // mean step through it would put the loop back into the oscillation this
      // replaced.
      var up = sizeFrom(t, factor, b, h, ex, ey, lam);
      while ((up.$1 > b + 1e-9 || up.$2 > h + 1e-9) && n < 44) {
        b = math.max(b, up.$1);
        h = math.max(h, up.$2);
        tookCarryStep = true;
        n++;
        up = sizeFrom(t, factor, b, h, ex, ey, lam);
      }
      sizeSettledBy[i] = up.$1 <= b + 1e-9 && up.$2 <= h + 1e-9;
      sizeShortfallBMm[i] = up.$1 > b + 1e-9 ? up.$1 - b : 0.0;
      sizeShortfallHMm[i] = up.$2 > h + 1e-9 ? up.$2 - h : 0.0;
      an[i] = b;
      ao[i] = h;
      steps[i] = n;
      iterated[i] = b != b0 || h != h0;
      carried[i] = tookCarryStep;
    }

    // A column is never smaller than the group above it.
    for (var i = ng - 1; i >= 0; i--) {
      ap[i] = math.max(an[i], i + 1 < ng ? ap[i + 1] : 0.0);
      aq[i] = math.max(ao[i], i + 1 < ng ? aq[i + 1] : 0.0);
      fromAbove[i] = ap[i] > an[i] + 1e-9 || aq[i] > ao[i] + 1e-9;
    }

    // Self-weight correction: the estimate used for sizing is replaced by the
    // weight of the section actually adopted, and the difference accumulates
    // up the stack.
    // AU on the sheet is the running sum of the correction from the group down
    // to the roof, so each group carries only what is above it.
    final concrete = List<double>.filled(8, 0);
    final weight = List<double>.filled(8, 0);
    final diff = List<double>.filled(8, 0);
    final correction = List<double>.filled(8, 0);
    for (var i = 0; i < ng; i++) {
      concrete[i] = ap[i] / 1000 * aq[i] / 1000 * height[i];
      weight[i] = c.deadFactor * c.concreteDensity * concrete[i];
      diff[i] = math.max(0.0, weight[i] - selfEstimate[i]);
    }
    var running = 0.0;
    for (var i = ng - 1; i >= 0; i--) {
      running += diff[i];
      correction[i] = running;
    }
    final pu = [
      for (var i = 0; i < 8; i++) i < ng ? puBase[i] + correction[i] : 0.0,
    ];

    // The correction above can lift a group's demand past the grid step its
    // section was sized on, and a section its own corrected demand does not fit
    // inside is not a section to build, flag or no flag. So the step the demand
    // asks for is taken here on the corrected load, and the correction is
    // recomputed for the sections actually adopted, until nothing moves. It only
    // ever grows, so it settles.
    // The count and the outcome are carried out of the loop, not left inside
    // it. A pass that ends with `moved` true changed the section, which changes
    // the weight on it, which changes the load the section was sized on: a loop
    // that stops on its sixth pass while still moving publishes sections sized
    // against the previous pass's load, short by their own last increment of
    // self weight. The old app recorded `lastSettled` and `lastSettlePasses` for
    // exactly this; the port lost them, and a fixed count with no flag is a
    // silent truncation.
    var settled = false;
    var passes = 0;
    for (var pass = 0; pass < c.settlePassCap; pass++) {
      passes = pass + 1;
      var moved = false;
      for (var i = 0; i < ng; i++) {
        final t = pu[i];
        if (t <= 0) continue;
        final factor = c.momentFactor(loc.type);
        // The analysis already distributed the joint over the members meeting
        // there: what arrives here is this column's own end moment
        // (spaceColumnMoments, "the moment at the top of this column"), not
        // the joint's. Halving it again halved a number that was already a
        // share, and every group but the top was designed on half its own
        // moment - the unsafe direction.
        const double share = 1.0;
        final lam = ho.ratio! * clear[i] * 1000;
        final exi = share * loc.mxKNm * 1000 / t;
        final eyi = share * loc.myKNm * 1000 / t;
        var up = sizeFrom(t, factor, ap[i], aq[i], exi, eyi, lam);
        var guard = 0;
        while ((up.$1 > ap[i] + 1e-9 || up.$2 > aq[i] + 1e-9) && guard < 8) {
          ap[i] = math.max(ap[i], up.$1);
          aq[i] = math.max(aq[i], up.$2);
          moved = true;
          guard++;
          up = sizeFrom(t, factor, ap[i], aq[i], exi, eyi, lam);
        }
      }
      if (!moved) {
        settled = true;
        break;
      }
      // A group is never smaller than the group above it.
      for (var i = ng - 1; i >= 0; i--) {
        ap[i] = math.max(ap[i], i + 1 < ng ? ap[i + 1] : 0.0);
        aq[i] = math.max(aq[i], i + 1 < ng ? aq[i + 1] : 0.0);
      }
      for (var i = 0; i < ng; i++) {
        concrete[i] = ap[i] / 1000 * aq[i] / 1000 * height[i];
        weight[i] = c.deadFactor * c.concreteDensity * concrete[i];
        diff[i] = math.max(0.0, weight[i] - selfEstimate[i]);
      }
      running = 0.0;
      for (var i = ng - 1; i >= 0; i--) {
        running += diff[i];
        correction[i] = running;
      }
      for (var i = 0; i < ng; i++) {
        pu[i] = puBase[i] + correction[i];
      }
    }
    for (var i = ng - 1; i >= 0; i--) {
      fromAbove[i] = ap[i] > an[i] + 1e-9 || aq[i] > ao[i] + 1e-9;
    }

    // What he typed on the column card, if anything. A section or a load he set
    // replaces the engine's own for that row and the checks are made on his
    // numbers, not beside them: the engine sizes, he decides.
    for (var i = 0; i < ng; i++) {
      final code = 'C${loc.id}-G${i + 1}';
      final b = overrides['$code:b'];
      final h = overrides['$code:h'];
      final p = overrides['$code:pu'];
      if (b != null && b > 0) ap[i] = b;
      if (h != null && h > 0) aq[i] = h;
      if (p != null && p > 0) pu[i] = p;
      // A section held by the loop replaces the computed one: the column is
      // built at the held size, so every check on this row is made at it.
      final held = heldMm[code];
      if (held != null && held > 0) {
        ap[i] = held.toDouble();
        aq[i] = held.toDouble();
      }
    }

    final rows = <ColumnGroupResult>[];
    final barArea = math.pi * c.barDiaMm * c.barDiaMm / 4;
    final cb = c.blockFactor * c.balancedRatio;

    for (var i = 0; i < ng; i++) {
      final factor = c.momentFactor(loc.type);
      // The whole of this column's own analysis moment: the frame distributed
      // the joint between the columns above and below, so the number here is
      // already a share. The sheet's halving stays beside it as
      // `sheetMxKNm`/`sheetMyKNm` for the reader who wants the old line.
      const double share = 1.0;
      final b = ap[i];
      final h = aq[i];
      final area = b * h;
      final lamMm = ho.ratio! * clear[i] * 1000;
      final lambda = lamMm / math.min(b, h);
      final slender = lambda > lambdaLimit;
      final secondX = slender ? lamMm * lamMm / (2000 * b) : 0.0;
      final secondY = slender ? lamMm * lamMm / (2000 * h) : 0.0;
      final ex = math.max(
        0,
        share * loc.mxKNm * 1000 / pu[i] + secondX - minEccentricityMm(b),
      );
      final ey = math.max(
        0,
        share * loc.myKNm * 1000 / pu[i] + secondY - minEccentricityMm(h),
      );
      final pd = math.max(
        pu[i] * factor,
        pu[i] * (1 + 6 * ex / b + 6 * ey / h),
      );
      final axialAs = math.max(
        0.0,
        (pd * 1000 - c.k1 * c.fcu! * area) / (c.k2 * c.fy! - c.k1 * c.fcu!),
      );
      final mu = math.max(
        c.muMin,
        slender ? (0.25 + 0.052 * lambda) / 100 : 0.0,
      );
      final ({double strengthMm2, double floorMm2, double governingMm2})
      minSteel = columnMinSteelLimbs(
        mu: mu,
        pdKN: pd,
        k1: c.k1,
        k2: c.k2,
        fcu: c.fcu!,
        fy: c.fy!,
        muActive: c.muActive,
        areaMm2: area,
      );
      final asMinStrengthMm2 = minSteel.strengthMm2;
      final asMinFloorMm2 = minSteel.floorMm2;
      final asMinTotalMm2 = minSteel.governingMm2;

      final dPrime = c.coverMm + c.stirrupDiaMm + c.barDiaMm / 2;
      final depthX = b - 2 * dPrime;
      final depthY = h - 2 * dPrime;
      final pBalX = c.fcd * h * cb * (b - dPrime) / 1000;
      final mBalX =
          c.fcd *
          h *
          (cb * (b - dPrime)) *
          (b - cb * (b - dPrime)) /
          2 /
          1000000;
      final pBalY = c.fcd * b * cb * (h - dPrime) / 1000;
      final mBalY =
          c.fcd *
          b *
          (cb * (h - dPrime)) *
          (h - cb * (h - dPrime)) /
          2 /
          1000000;
      final p0 =
          (c.fcd * area + (c.fyd - c.fcd) * math.max(axialAs, asMinTotalMm2)) /
          1000;
      final beta = math.min(
        0.8,
        math.max(0.6, 0.9 - pu[i] * 1000 / (area * c.fcu!) / 2),
      );
      final mdX = math.max(
        minEccentricityMm(b) * pu[i] / 1000,
        share * loc.mxKNm + (slender ? pu[i] * secondX / 1000 : 0),
      );
      final mdY = math.max(
        minEccentricityMm(h) * pu[i] / 1000,
        share * loc.myKNm + (slender ? pu[i] * secondY / 1000 : 0),
      );
      final majorX = mdX / depthX > mdY / depthY;
      final mEqX = majorX ? mdX + beta * depthX / depthY * mdY : mdX;
      final mEqY = majorX ? mdY : mdY + beta * depthY / depthX * mdX;

      double asFace(double mEq, double pBal, double mBal, double depth) {
        if (pu[i] <= pBal) {
          return math.max(
            0.0,
            (mEq - pu[i] / pBal * mBal) * 1e6 / (c.fyd * depth),
          );
        }
        return math.max(
          0,
          (mEq * (p0 - pBal) / math.max(p0 - pu[i], 0.02 * p0) - mBal) *
              1e6 /
              (c.fyd * depth),
        );
      }

      // Both axes are reinforced, each face for its own equivalent moment. The
      // design used to pick the major axis and put every bar it asked for on
      // that pair of faces, leaving the other pair at the two-bar minimum; the
      // section was then checked about both axes, and about the one it had not
      // reinforced it came out short. A square column with a moment on each
      // axis needs steel for each axis: the picking was an artefact of having
      // one number to design, not a method.
      final asX = asFace(mEqX, pBalX, mBalX, depthX);
      final asY = asFace(mEqY, pBalY, mBalY, depthY);

      final bt = math.max(2, (asX / barArea).ceil());
      final bu = math.max(2, (asY / barArea).ceil());
      final bv = 2 * bt + 2 * bu - 4;
      var bw = math.max(
        c.minBars,
        (math.max(axialAs, asMinTotalMm2) / barArea).ceil(),
      );
      if (bw.isOdd) bw += 1;
      final bx = math.max(bv, bw);
      // The bars the axial needs above the bending steel go on top of it, in
      // proportion to what each pair of faces already carries, so the bending
      // steel a face was given for its own moment is never taken away from it.
      final extra = (bx - bv) ~/ 2;
      final shareH = bt + bu == 0
          ? extra ~/ 2
          : (extra * bt / (bt + bu)).round();
      final barsH = bt + shareH;
      final barsB = bu + extra - shareH;
      final asProv = bx * barArea;
      final steelPct = asProv / area * 100;
      final pCap =
          (c.k1 * c.fcu! * (area - asProv) + c.k2 * c.fy! * asProv) / 1000;
      final axialUtil = pd / pCap;
      // Tables 6-7, 6-8 and 6-9-a, p.6-43. The larger of e/t on the two axes
      // governs, and Pu,applied/Pu is the applied axial over the section's
      // resistance, not the magnified one.
      final slenderVerdict = slendernessVerdict(
        lambda: lambda,
        braced: c.isBraced,
        eOverT: math.max(ex / b, ey / h),
        loadRatio: pCap > 0 ? pu[i] / pCap : 0.0,
      );

      // The size the demand asks for at the size that is published. This is the
      // check the row carries: the size printed beside the demand has to be the
      // size that demand needs, and the capacity at that size has to cover the
      // demand at that size.
      final requiredAtSize = sizeFrom(
        pu[i],
        factor,
        b,
        h,
        pu[i] > 0 ? share * loc.mxKNm * 1000 / pu[i] : 0.0,
        pu[i] > 0 ? share * loc.myKNm * 1000 / pu[i] : 0.0,
        lamMm,
      );
      final p0Actual = (c.fcd * area + (c.fyd - c.fcd) * asProv) / 1000;

      double mCap(double pBal, double mBal, int bars, double depth) {
        if (pu[i] <= pBal) {
          return bars * barArea * c.fyd * depth / 1e6 + pu[i] / pBal * mBal;
        }
        return (mBal + bars * barArea * c.fyd * depth / 1e6) *
            math.max(p0Actual - pu[i], 0) /
            math.max(p0Actual - pBal, 1.0);
      }

      final mCapX = mCap(pBalX, mBalX, barsH, depthX);
      final mCapY = mCap(pBalY, mBalY, barsB, depthY);
      final bendingUtil = math.max(
        mEqX / math.max(mCapX, 0.001),
        mEqY / math.max(mCapY, 0.001),
      );
      // The row's own statement that it carries. Two halves: the size the
      // demand asks for fits inside the published size, and the capacity model
      // passes at it. The second half is not optional - the first alone is a
      // sizing rule's opinion, and a rule can pass a section the capacity
      // fails. sizeFrom never looks at where the bars go; mCap does.
      final carries =
          requiredAtSize.$1 <= b + 1e-9 &&
          requiredAtSize.$2 <= h + 1e-9 &&
          pd <= pCap + 1e-9 &&
          bendingUtil <= 1.0 + 1e-9 &&
          !slenderVerdict.refused;

      final sMidOrdinary = _floorTo(
        math.min(
          math.min(c.stirrupFactor * c.barDiaMm, c.stirrupMaxMm),
          math.min(b, h),
        ),
        5,
      );
      final sEndOrdinary = math.min(sMidOrdinary, c.stirrupEndMm);
      // cl 6-8-2-2-3, printed p.6-84: in a seismic frame the critical region
      // gets s0 and the rest of the storey 2 s0 capped at 200 - not the
      // ordinary 15 phi / 100 at the ends. Applied only when the project says
      // the columns are seismic; when nobody has said, the ordinary rules
      // stand and the card says so.
      final s0Seismic = seismicConfinementSpacing(
        smallestBarMm: c.barDiaMm,
        stirrupDiaMm: c.stirrupDiaMm,
        leastSideMm: math.min(b, h),
        fy: c.fy!,
      );
      final sMid = c.seismic == true
          ? _floorTo(confinementSpacingElsewhere(s0Seismic.s0Mm), 5)
          : sMidOrdinary;
      final sEnd = c.seismic == true
          ? _floorTo(s0Seismic.s0Mm, 5)
          : sEndOrdinary;
      // cl 6-8-2 (p.6-80): the critical region at each end of a SEISMIC column
      // is the largest of a sixth of the clear height, the largest section
      // dimension, and 500 mm. A column nobody has stated as seismic is not
      // governed by that clause, so it keeps the app's own floor - which is
      // the sheet's 450 - and the two numbers are not in conflict: they are
      // the same rule in the two scopes it has.
      final regionFloor = c.seismic == true ? 500.0 : c.confineMinMm;
      final confine = _ceilTo(
        math.max(math.max(b, h), math.max(clear[i] * 1000 / 6, regionFloor)),
        50,
      );
      final inner = (bx > 6 ? 1 : 0) + (bx >= 12 ? 1 : 0);
      final storeys =
          math.min((i + 1) * c.floorsPerGroup, columnFloors) -
          (i * c.floorsPerGroup + 1) +
          1;
      // The tie is built once, here, and both the quantity below and the
      // detail the screen draws read it. Neither the cut length nor the count
      // is a formula in this file: they are the tie's own, so a drawing that
      // printed a different number would be printing a different object. The
      // count is what the zones give - so many at each end of a storey, so many
      // in the middle, over these storeys, plus the closing tie.
      final tie = StirrupDetail.forColumn(
        bMm: b,
        hMm: h,
        coverMm: c.coverMm,
        diaMm: c.stirrupDiaMm,
        barDiaMm: c.barDiaMm,
        spacingMidMm: sMid,
        spacingEndMm: sEnd,
        confineLengthMm: confine,
        storeyHeightMm: height[i] * 1000 / storeys,
        storeys: storeys,
        innerTieCount: inner,
      );
      final stirrupCount = tie.count;
      final cutLength = tie.cutLengthM;
      const lapMm = 1040.0;
      final mainKg =
          bx *
          (height[i] + math.max(0.6, lapMm / 1000)) *
          c.barDiaMm *
          c.barDiaMm /
          162.2;
      final stirrupKg = tie.totalKg;

      final strain = _strainCheck['${loc.id}|${i + 1}'];
      rows.add(
        ColumnGroupResult(
          keMark: c.keMark,
          code: 'C${loc.id}-G${i + 1}',
          type: loc.type,
          group: i + 1,
          active: true,
          groupHeightM: height[i],
          clearHeightM: clear[i],
          reactionKN: loc.reactionKN,
          storeyLoadKN: storeyLoad[i],
          settled: settled,
          sizeSettled: sizeSettledBy[i],
          sizeShortfallMm: math.max(
            sizeShortfallBMm[i],
            sizeShortfallHMm[i],
          ),
          settlePasses: passes,
          momentFactor: factor,
          mxKNm: loc.mxKNm,
          // The sheet's approximation, kept for the comparison row and never
          // used to size anything.
          sheetMxKNm:
              (i + 1 == groups.length ? 1.0 : 0.5) * loc.mxKNm,
          sheetMyKNm:
              (i + 1 == groups.length ? 1.0 : 0.5) * loc.myKNm,
          alphaTop: loc.alphaTop,
          alphaBottom: loc.alphaBottom,
          designedLengthRatio: ho.ratio,
          lengthSource: ho.source,
          mxByStoreyKNm: loc.mxByStoreyKNm,
          myByStoreyKNm: loc.myByStoreyKNm,
          governingStorey: loc.governingStorey,
          mdXKNm: mdX,
          mdYKNm: mdY,
          mEqXKNm: mEqX,
          mEqYKNm: mEqY,
          myKNm: loc.myKNm,
          puKN: pu[i],
          lambda: lambda,
          slenderness: slenderVerdict,
          requiredAreaMm2: zReq[i],
          computedBMm: an[i],
          computedHMm: ao[i],
          bMm: b,
          hMm: h,
          sizeFromRowAbove: fromAbove[i],
          sizeIterated: iterated[i],
          sizeCarriedByStep: carried[i],
          sizeSteps: steps[i],
          requiredBAtSizeMm: requiredAtSize.$1,
          requiredHAtSizeMm: requiredAtSize.$2,
          publishedCarriesDemand: carries,
          axialAsMm2: axialAs,
          asMinMm2: asMinTotalMm2,
          asMinFloorMm2: asMinFloorMm2,
          asMinStrengthMm2: asMinStrengthMm2,
          asProvidedMm2: asProv,
          barCount: bx,
          barsPerFaceB: barsB,
          barsPerFaceH: barsH,
          steelPct: steelPct,
          steelMaxPct: c.muMaxFor(loc.type) * 100,
          steelOverMax: steelPct > c.muMaxFor(loc.type) * 100 + 1e-9,
          pCapKN: pCap,
          pdKN: pd,
        momentShare: share,
          axialUtil: axialUtil,
          mCapXKNm: mCapX,
          mCapYKNm: mCapY,
          bendingUtil: bendingUtil,
          scCapXKNm: strain?.$1 ?? 0,
          scDeltaPct: strain?.$2 ?? 0,
          stirrupMidMm: sMid,
          stirrupEndMm: sEnd,
          confineLengthMm: confine,
          stirrupCount: stirrupCount,
          stirrupLengthM: cutLength,
          mainSteelKg: mainKg,
          stirrupSteelKg: stirrupKg,
          steelKg: mainKg + stirrupKg,
          concreteM3: concrete[i],
          barDiaMm: c.barDiaMm,
          stirrupDiaMm: c.stirrupDiaMm,
          tie: tie,
        ),
      );
    }
    return rows;
  }
}

/// Strain-compatibility capacity the workbook computes alongside its
/// bilinear check, carried here so the screen can show both. This file does
/// not compute it: the sheet labels its own cross-check NOT VERIFIED, and
/// reproducing its 12-step secant solve is a separate piece of work.
/// Keyed by location and group.
const Map<String, (double, double)> _strainCheck = {
  '1|1': (221.844409192, 8.944766799),
  '1|2': (162.666440806, 61.882933506),
  '2|1': (196.490663604, 25.338177314),
  '2|2': (162.430692044, 11.530804264),
  '3|1': (221.844409192, 8.944766799),
  '3|2': (162.666440806, 61.882933506),
  '8|1': (211.242123732, 15.268832482),
  '8|2': (199.040923001, 28.576363028),
  '9|1': (247.288526722, 34.952159393),
  '9|2': (51.890555149, 38.214580146),
  '10|1': (211.242123732, 15.268832482),
  '10|2': (199.040923001, 28.576363028),
  '15|1': (211.242123732, 15.268832482),
  '15|2': (199.040923001, 28.576363028),
  '16|1': (247.288526722, 34.952159393),
  '16|2': (51.890555149, 38.214580146),
  '17|1': (211.242123732, 15.268832482),
  '17|2': (199.040923001, 28.576363028),
  '22|1': (221.844409192, 8.944766799),
  '22|2': (162.666440806, 61.882933506),
  '23|1': (196.490663604, 25.338177314),
  '23|2': (162.430692044, 11.530804264),
  '24|1': (221.844409192, 8.944766799),
  '24|2': (162.666440806, 61.882933506),
};

/// The workbook's current state: 12 active locations, two groups each.
/// A section the engineer chose, judged at the loads the model carries.
///
/// The engine designs: it grows the section until the rows pass, so a design's
/// own rows all pass and a page of green says nothing. This is the other
/// question, the one an engineer asks with a section already drawn: does this
/// one hold? The section replaces the engine's on every group and the same rows
/// are made on his numbers, so a capacity below its demand is a failure on that
/// row and not a section the engine would have picked.
class SectionCheck {
  const SectionCheck({
    required this.design,
    this.refusal,
    this.refusalArgs = const <String>[],
  });

  final ColumnsDesign design;

  /// Set when the section cannot be built at all, and then there is nothing to
  /// read off the rows: the cover and the bars do not fit inside it, so there
  /// is no concrete section to compare anything against. The sentence carries
  /// the three numbers, because "not computed" alone tells the engineer
  /// nothing he can act on.
  ///
  /// It is a dictionary key, not a built sentence: the screen prints it with
  /// [refusalArgs] through trf(), so an Arabic page never shows the English the
  /// engine wrote. It used to be interpolated here, and the page printed it as
  /// it was.
  final String? refusal;

  /// The numbers the refusal's slots take, in order.
  final List<String> refusalArgs;

  bool get buildable => refusal == null;

  /// Every row of every active group, in the design's order.
  List<ColumnGroupResult> get groups => design.groups;
}

/// The least a section can be and still hold one bar behind its cover, mm.
double leastBuildableSectionMm(ColumnsConfig c) =>
    2 * (c.coverMm + c.stirrupDiaMm) + c.barDiaMm;

/// Judges [bMm] by [hMm] against the workbook's loads.
///
/// The refusal is a comparison of three numbers and not a threshold of taste:
/// a section narrower than two covers, two stirrups and one bar has no room for
/// a bar, so the engine's capacity at that section would be a number about
/// concrete that is not there.
/// The three refusals, as dictionary keys. Null is a section nobody wrote, and
/// it is not zero: a 0 by 0 section reads as a section the engineer entered and
/// the page then blames him for, when the truth is that the field is empty and
/// the answer is to fill it.
/// The design has locations and no rows because the column ends are not
/// stated: without them table 6-1 or 6-2 has no ratio, and every number below
/// the ratio would be sized on a slenderness nobody computed.
const String kNoEffectiveLength =
    'the column ends are not stated, so there is no effective length and no '
    'column is designed';

const String kSectionNoProject =
    'the section is checked against the project, and no project is open';
const String kSectionNoWidth = 'the section width is not written';
const String kSectionNoDepth = 'the section depth is not written';
const String kSectionTooSmall =
    'the cover is {0} mm and the bars need {1} mm on each side, and the section '
    'is {2} by {3} mm';

SectionCheck checkSection({
  required double? bMm,
  required double? hMm,
  // The design the section is checked against: the project's, solved from its
  // own frame. Null when no project is open, and then this mode refuses by
  // name - a section checked against the workbook's frozen reactions is a
  // section checked against another building, which is what it used to do.
  ColumnsDesign Function(Map<String, double> overrides)? designWith,
  ColumnsConfig config = const ColumnsConfig(),
}) {
  if (bMm == null) {
    return SectionCheck(
      design: ColumnsDesign(config, const <ColumnLocation>[]),
      refusal: kSectionNoWidth,
    );
  }
  if (hMm == null) {
    return SectionCheck(
      design: ColumnsDesign(config, const <ColumnLocation>[]),
      refusal: kSectionNoDepth,
    );
  }
  final double least = leastBuildableSectionMm(config);
  if (bMm < least || hMm < least) {
    return SectionCheck(
      design: ColumnsDesign(config, const <ColumnLocation>[]),
      refusal: kSectionTooSmall,
      refusalArgs: <String>[
        config.coverMm.toStringAsFixed(0),
        least.toStringAsFixed(0),
        bMm.toStringAsFixed(0),
        hMm.toStringAsFixed(0),
      ],
    );
  }
  if (designWith == null) {
    return SectionCheck(
      design: ColumnsDesign(config, const <ColumnLocation>[]),
      refusal: kSectionNoProject,
    );
  }
  final ColumnsDesign plain = designWith(const <String, double>{});
  final Map<String, double> overrides = <String, double>{};
  for (final ColumnGroupResult g in plain.groups) {
    if (!g.active) continue;
    overrides['${g.code}:b'] = bMm;
    overrides['${g.code}:h'] = hMm;
  }
  return SectionCheck(design: designWith(overrides));
}

/// The columns of his workbook, copied cell by cell - a **reference for
/// comparison and for tests, not a design from the analysis**.
///
/// Every number below is a frozen spreadsheet cell (`sourceCells` names which),
/// so a column built here carries the forces of the sheet's building, not of the
/// project open in front of the engineer. It is reachable from the screen's
/// section mode through [checkSection], which is the one place that has to be
/// decided: a section entered by hand is checked against these forces today.
ColumnsDesign workbookReferenceDesign([
  ColumnsConfig config = const ColumnsConfig(),
  Map<String, double> overrides = const {},
]) =>
    ColumnsDesign(config, [
      ColumnLocation(
        id: 1,
        type: ColumnType.of(3),
        reactionKN: 190.040735711,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 62.508229167,
        myKNm: 100.328672917,
        sourceCells: 'Calc!B51+Calc!B401',
      ),
      ColumnLocation(
        id: 2,
        type: ColumnType.of(2),
        reactionKN: 363.047676201,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 72.548177083,
        myKNm: 0.000000000,
        sourceCells: 'Calc!B101+Calc!C401',
      ),
      ColumnLocation(
        id: 3,
        type: ColumnType.of(3),
        reactionKN: 190.040735711,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 62.508229167,
        myKNm: 100.328672917,
        sourceCells: 'Calc!B151+Calc!D401',
      ),
      ColumnLocation(
        id: 8,
        type: ColumnType.of(2),
        reactionKN: 313.924827064,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 0.000000000,
        myKNm: 122.149895833,
        sourceCells: 'Calc!C51+Calc!B451',
      ),
      ColumnLocation(
        id: 9,
        type: ColumnType.of(1),
        reactionKN: 516.679165632,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 0.000000000,
        myKNm: 0.000000000,
        sourceCells: 'Calc!C101+Calc!C451',
      ),
      ColumnLocation(
        id: 10,
        type: ColumnType.of(2),
        reactionKN: 313.924827064,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 0.000000000,
        myKNm: 122.149895833,
        sourceCells: 'Calc!C151+Calc!D451',
      ),
      ColumnLocation(
        id: 15,
        type: ColumnType.of(2),
        reactionKN: 313.924827064,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 0.000000000,
        myKNm: 122.149895833,
        sourceCells: 'Calc!D51+Calc!B501',
      ),
      ColumnLocation(
        id: 16,
        type: ColumnType.of(1),
        reactionKN: 516.679165632,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 0.000000000,
        myKNm: 0.000000000,
        sourceCells: 'Calc!D101+Calc!C501',
      ),
      ColumnLocation(
        id: 17,
        type: ColumnType.of(2),
        reactionKN: 313.924827064,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 0.000000000,
        myKNm: 122.149895833,
        sourceCells: 'Calc!D151+Calc!D501',
      ),
      ColumnLocation(
        id: 22,
        type: ColumnType.of(3),
        reactionKN: 190.040735711,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 62.508229167,
        myKNm: 100.328672917,
        sourceCells: 'Calc!E51+Calc!B551',
      ),
      ColumnLocation(
        id: 23,
        type: ColumnType.of(2),
        reactionKN: 363.047676201,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 72.548177083,
        myKNm: 0.000000000,
        sourceCells: 'Calc!E101+Calc!C551',
      ),
      ColumnLocation(
        id: 24,
        type: ColumnType.of(3),
        reactionKN: 190.040735711,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 62.508229167,
        myKNm: 100.328672917,
        sourceCells: 'Calc!E151+Calc!D551',
      ),
    ], overrides: overrides);

/// The columns the app designs on its own, from its own model.
///
/// His sheet takes each column's reaction and joint moments from the Calc
/// sheet, which is his frame analysis. The app has no frame analysis, so it
/// takes the two numbers it does own:
///   the axial load, from the column's own tributary area in the model,
///   the moments, from the hogging the app's continuous-beam solve gives the
///   two lines that frame into that column.
/// Both are the app's own arithmetic on its own grid, and the screen says so
/// on every row. They are not his frame's numbers and the screen does not
/// present them as his.
/// The design, with each column's combination chosen by the caller.
///
/// A column is not designed on the combination with the largest moment: it is
/// designed on the combination that demands most of it, and which one that is
/// depends on the section, because a column strong in axial and weak in bending
/// is governed by a different equation than the other way round. So the design
/// runs twice - once on the largest resultant, which gives every column a
/// section and that section's capacities, and once on the combination whose
/// demand over those capacities is largest.
ColumnsDesign modelColumnDesign(
  BuildingModel model, [
  // The lateral cases the space frame is to be solved with: wind in each
  // direction, and seismic where the project is seismic. Passed in, the
  // column's design moment is the space frame's envelope over gravity, the
  // live patterns and these cases, storey by storey, instead of the plane
  // frame's gravity moment. Empty leaves the design exactly as it was.
  //
  // Second, because deck-main's callers pass it second and deck-main is the
  // base this port lands on.
  List<LateralCase> lateralCases = const [],
  ColumnsConfig config = const ColumnsConfig(),
  Map<String, double> overrides = const {},
  Map<String, int>? columnSideMmByCode,
  Map<String, LineFrameResult>? frameCache,
  Map<String, int> heldMm = const {},
  Map<String, LineFrameResult>? analysis,

  /// Which combination each `columnId|storey` is designed on. Null on the first
  /// pass, which chooses by resultant moment and hands the second pass its
  /// sections; the second pass passes the map it chose. Last, and passed by no
  /// caller outside this file.
  Map<String, String>? forcedCombination,
]) {
  // A seismic project with no seismic case has no column design at all. Not a
  // warning beside a design, and not a design on gravity: the numbers a caller
  // could read off an empty result do not exist, which is the only form of the
  // refusal that cannot be skipped.
  if (config.seismicCaseRefusal != null) {
    return ColumnsDesign(
      config,
      const [],
      overrides: overrides,
      heldMm: heldMm,
    );
  }

  // The joint moment comes from the plane frame: one beam line with the columns
  // under it, solved for its own load. What the column receives at a joint is
  // the moment the frame shares with it, not the full hogging of the beam line,
  // which is what the card used to be designed on.
  //
  // [analysis] is the frame set as an input. Passed in, it is the analysis the
  // design runs on and nothing is solved here; left null, the design solves the
  // lines itself, which is what every screen does. The difference matters
  // because the input can be *incomplete*: a line that is missing from it is a
  // column with no analysis, and that column is refused below rather than
  // designed on a stand-in number.
  final frames = <String, LineFrameResult>{};
  if (analysis != null) {
    frames.addAll(analysis);
  } else {
    for (final l in model.beamLines) {
      final f = solveLineFrameEnveloped(
        model,
        l,
        columnSideMmByCode: columnSideMmByCode,
        floorsPerGroup: config.floorsPerGroup,
        cache: frameCache,
        // The config's grades, not the project's: a caller that stated them has
        // already answered the question the project read was asking.
        fcu: config.fcu,
        fy: config.fy,
      );
      // A line the loads cannot load is left out of the analysis, not solved
      // on a zero: the column under it then has no frame and is refused below
      // by name, which is the answer the engineer can act on.
      if (f != null) frames[l.name] = f;
    }
  }

  // The space frame's envelope, when the caller has lateral cases to give it.
  // Empty here means the design keeps the plane frame's moment, which is what
  // every screen gets today.
  final Map<String, Map<int, ColumnEnvelopeMoment>> envelope = {};
  var combos = const <String, ColumnCombinations>{};
  // The frame's own moment on each beam line, the worst over the cases solved.
  // Empty means no frame was solved and the beams keep their gravity design.
  final Map<String, double> beamFrameMomentKNm = <String, double>{};
  final fcuForFrame = config.fcu;
  // No grade, no frame: the design below refuses by name on the missing grade,
  // and a frame solved on the engine's own 30 would be a frame of another
  // building whose moments look exactly like this one's.
  if (lateralCases.isNotEmpty && fcuForFrame != null) {
    final e = frame3Envelope(
      model,
      fcuMpa: fcuForFrame,
      columnSideMmByCode: columnSideMmByCode,
      floorsPerGroup: config.floorsPerGroup,
      fcuForBeams: config.fcu,
      fyForBeams: config.fy,
      lateralCases: lateralCases,
    );
    for (final m in e.moments) {
      (envelope[m.columnId] ??= <int, ColumnEnvelopeMoment>{})[m.storey] = m;
    }
    for (final BeamEnvelopeMoment b in e.beamMoments) {
      // `B:X2@1s0`: the line's name is between `B:` and the last `@`.
      final String body = b.label.substring(2);
      final int at = body.lastIndexOf('@');
      if (at <= 0) continue;
      final String lineName = body.substring(0, at);
      final double? prev = beamFrameMomentKNm[lineName];
      if (prev == null || b.maxMomentKNm > prev) {
        beamFrameMomentKNm[lineName] = b.maxMomentKNm;
      }
    }
    // The clause's combinations, from the same frame: each column's axial per
    // storey as (3-1) to (3-12) produce it, with the equation and the page.
    combos = columnCombinations(
      e,
      use: model.inputs.project == null
          ? null
          : decodeSeismicInput(model.inputs.project!.value<String>(
                  kSeismicModule, kSeismicInputKey))
              ?.use,
      deadTotalKN: null,
      liveTotalKN: null,
    );
  }

  final locations = <ColumnLocation>[];
  final unanalysed = <String>[];

  /// The beam design on one band's line, or null when the beam has none.
  (BeamLine, BeamLineDesign)? lineDesign(BeamLine line) {
    final d = designBeamLineWithLoads(
      model,
      line,
      fcu: config.fcu,
      fy: config.fy,
      // The frame's moment on this line, when a frame was solved. The beam
      // design takes the larger of it and its own gravity envelope; the two are
      // never added, because a beam sized on both is sized on the same load
      // twice.
      frameBeamMomentKNm: beamFrameMomentKNm[line.name],
    );
    return d == null ? null : (line, d);
  }

  // The deepest beam framing into each column, from the beam designs: the clear
  // height is the storey height less this, and one number for the building errs
  // in the unsafe direction on every column that meets no deep beam.
  final Map<String, double> jointBeamDepthMm = beamDepthByJoint(
    model,
    fcu: config.fcu,
    fy: config.fy,
    beamFrameMomentKNm: beamFrameMomentKNm,
  );

  for (var k = 0; k < model.columns.length; k++) {
    final c = model.columns[k];
    final type = c.isCorner ? 3 : (c.isEdge ? 2 : 1);
    final double? beamDepth = jointBeamDepthMm[c.id];
    if (beamDepth == null) {
      // No beam frames into it, so no clear height was computed for it. A
      // column designed on the building's 700 is a column designed on a number
      // nobody measured for it.
      unanalysed.add(c.id);
      continue;
    }
    final columnFloors = c.floorCount(model.floors);
    if (columnFloors < 1) {
      unanalysed.add('C${c.id}');
      continue;
    }
    // The lines this column is framed by, one entry per band it stands in. A
    // column under a hole that starts at the third floor is framed by the
    // lines of floors 1-2 only: there is no beam meeting it above, so a moment
    // read from the line as it is built on the third floor would be a moment
    // from a member that does not touch this column.
    final xBands = model.beamLinesNamed('X${c.j + 1}');
    final yBands = model.beamLinesNamed('Y${c.i + 1}');
    final xByStorey = List<double>.filled(columnFloors, 0.0);
    final yByStorey = List<double>.filled(columnFloors, 0.0);
    // The reaction at the base, summed over the bands the column stands in,
    // and the storeys it is summed over.
    var baseReaction = 0.0;
    var baseDead = 0.0;
    var complete = true;
    for (final b in model.bands) {
      if (!c.standsOn(b.$1)) continue;
      final xLine = bandLineOn(xBands, b.$1);
      final yLine = bandLineOn(yBands, b.$1);
      final xFrame = xLine == null ? null : frames[xLine.name];
      final yFrame = yLine == null ? null : frames[yLine.name];
      // The support a column stands on is not its grid index once a column is
      // missing: the line's supports are renumbered, and reading support i for
      // grid index i would hand this column the reaction and the moment of the
      // column next to it. Read the support from the line's own list.
      final xSupport = xLine?.supportIndexOf(c);
      final ySupport = yLine?.supportIndexOf(c);
      if (xLine == null ||
          yLine == null ||
          xFrame == null ||
          yFrame == null ||
          xSupport == null ||
          ySupport == null) {
        complete = false;
        break;
      }
      final xDesign = lineDesign(xLine);
      final yDesign = lineDesign(yLine);
      if (xDesign == null || yDesign == null) {
        complete = false;
        break;
      }
      // The frame's load, his Q, and no reactionFactor: the factor is the
      // ratio that turns a design-load reaction into a frame-load one, so
      // applying it here would convert the load twice. The two expressions are
      // the same number - pinned on this repo's own building by
      // test/engine/reaction_basis_test.dart - and this one says which load it
      // is on.
      final ex = reactionEnvelope(xDesign.$1, xDesign.$2.frameLoadKNm);
      final ey = reactionEnvelope(yDesign.$1, yDesign.$2.frameLoadKNm);
      if (xSupport >= ex.length || ySupport >= ey.length) {
        complete = false;
        break;
      }
      final bandFloors = b.$2 - b.$1 + 1;
      baseReaction += (ex[xSupport] + ey[ySupport]) * bandFloors;
      // The dead part of the same reactions: the line's own dead load, through
      // the same envelope, so the two components are one method and not two.
      final exDead =
          reactionEnvelope(xDesign.$1, deadPartKNm(model, xDesign.$2));
      final eyDead =
          reactionEnvelope(yDesign.$1, deadPartKNm(model, yDesign.$2));
      if (xSupport < exDead.length && ySupport < eyDead.length) {
        baseDead += (exDead[xSupport] + eyDead[ySupport]) * bandFloors;
      }
      for (var f = b.$1; f <= b.$2; f++) {
        final level = f - b.$1;
        final xRow = level < xFrame.momentByStoreyKNm.length
            ? xFrame.momentByStoreyKNm[level]
            : const <double>[];
        final yRow = level < yFrame.momentByStoreyKNm.length
            ? yFrame.momentByStoreyKNm[level]
            : const <double>[];
        final xm = xSupport < xRow.length ? xRow[xSupport].abs() : 0.0;
        final ym = ySupport < yRow.length ? yRow[ySupport].abs() : 0.0;
        // The list is the column's own storeys, bottom first: a column that
        // starts at the third floor has three entries, and the third floor is
        // the first of them.
        final slot = f - c.fromFloor;
        if (slot < 0 || slot >= columnFloors) continue;
        if (xm > xByStorey[slot]) xByStorey[slot] = xm;
        if (ym > yByStorey[slot]) yByStorey[slot] = ym;
      }
    }
    if (!complete) {
      unanalysed.add('C${c.id}');
      continue;
    }
    var xMoments = xByStorey;
    var yMoments = yByStorey;
    double? mx;
    double? my;
    // Which of this column's storeys the pair came from, 1-based.
    int? governingStorey;
    if (envelope.isNotEmpty) {
      final per = envelope[c.id] ?? const <int, ColumnEnvelopeMoment>{};
      // Every storey the column stands on, or the column is refused: a storey
      // the envelope did not reach is a storey designed on a zero, which is
      // the number this whole chain exists to keep out.
      final xs = <double>[];
      final ys = <double>[];
      var reached = true;
      for (var s = 1; s <= columnFloors; s++) {
        // The envelope's storey numbers are the building's: a column that
        // starts at the third floor has no moments at 1 and 2.
        final m = per[c.fromFloor - 1 + s];
        if (m == null) {
          reached = false;
          break;
        }
        xs.add(m.momentXKNm.abs());
        ys.add(m.momentYKNm.abs());
      }
      if (!reached) {
        unanalysed.add('C${c.id}');
        continue;
      }
      xMoments = xs;
      yMoments = ys;
      // The storey and the pair travel together. Taking the largest Mx over the
      // storeys and the largest My over the storeys designs the column for a
      // storey it does not have - the base's moment about one axis with the
      // roof's about the other - which is the same defect one level up from
      // mixing cases. The storey kept is the one whose resultant is largest,
      // and both its moments go forward.
      var worstStorey = 0;
      for (var i = 1; i < xs.length; i++) {
        if (xs[i] * xs[i] + ys[i] * ys[i] >
            xs[worstStorey] * xs[worstStorey] +
                ys[worstStorey] * ys[worstStorey]) {
          worstStorey = i;
        }
      }
      mx = xs[worstStorey];
      my = ys[worstStorey];
      governingStorey = worstStorey + 1;
    }
    mx ??= xMoments.reduce((a, b) => a > b ? a : b);
    my ??= yMoments.reduce((a, b) => a > b ? a : b);
    // The combination's axial at every storey this column stands on, and the
    // equation it came from. A storey with no combination leaves the list null:
    // half a combination is a column designed on the reaction for the floors
    // the clause reached and on nothing for the rest.
    List<double>? comboAxials;
    String? comboLabel;
    if (combos.isNotEmpty) {
      final list = <double>[];
      var complete = true;
      ColumnCombinationDemand? worstDemand;
      var worstDemandStorey = 1;
      var worstR = -1.0;
      for (var st = 1; st <= columnFloors; st++) {
        final String key = '${c.id}|${c.fromFloor - 1 + st}';
        final ColumnCombinations? cc = combos[key];
        if (cc == null) {
          complete = false;
          break;
        }
        final ColumnCombinationDemand? g =
            _demandFor(cc, forcedCombination?[key]);
        if (g == null) {
          complete = false;
          break;
        }
        list.add(g.axialKN);
        comboLabel ??= '${g.combinationId} · ${g.label} · ${g.page}';
        if (g.resultantKNm > worstR) {
          worstR = g.resultantKNm;
          worstDemand = g;
          worstDemandStorey = st;
        }
      }
      if (complete) {
        comboAxials = list;
        // The moments come from the same combination as the axial. An axial
        // from (3-5) and a moment from an uncombined frame solve are two
        // numbers from two arithmetic chains that the clause never added.
        if (worstDemand != null) {
          mx = worstDemand.mxKNm.abs();
          my = worstDemand.myKNm.abs();
          // The combination carries the storey it was read at, so the row can
          // say which one governed instead of leaving a zero unexplained.
          governingStorey = worstDemandStorey;
        }
      }
    }
    // Eq [6-35]: alpha at each end from the members meeting the joint.
    final JointAlpha jointAlpha = alphaAtEnds(model, c);
    locations.add(
      ColumnLocation(
        id: k + 1,
        type: ColumnType.of(type),
        // The per-floor reaction the two frames hand this column, averaged over
        // the bands it stands in: each panel's load is split between the two
        // directions by his own reduction, so the X line's share plus the Y
        // line's share is the column's own. The base is that per-floor number
        // times the storeys the column stands on, and the design accumulates
        // from it with the column's own floor count.
        reactionKN: baseReaction / columnFloors,
        deadKN: baseDead / columnFloors,
        baseDeadKN: baseDead,
        mxKNm: mx,
        myKNm: my,
        mxByStoreyKNm: xMoments,
        myByStoreyKNm: yMoments,
        governingStorey: governingStorey,
        floors: columnFloors,
        fromFloor: c.fromFloor,
        combinationAxialKN: comboAxials,
        combinationLabel: comboLabel,
        beamDepthMm: beamDepth,
        alphaTop: jointAlpha.top,
        alphaBottom: jointAlpha.bottom,
        sourceCells:
            'model: ${c.id} tributary ${c.tributaryM2.toStringAsFixed(2)} m2, '
            'joint moment shared by the plane frame, '
            '$columnFloors of ${model.floors} floors',
      ),
    );
  }
  final ColumnsDesign first = ColumnsDesign(
    config,
    locations,
    overrides: overrides,
    heldMm: heldMm,
    unanalysed: unanalysed,
  );
  if (combos.isEmpty || forcedCombination != null) return first;

  // The second pass: the combination each column is actually designed on.
  final Map<String, String> chosen = <String, String>{};
  final Map<String, ColumnGroupResult> byCode = <String, ColumnGroupResult>{
    for (final ColumnGroupResult g in first.groups) g.code.split('-').first: g,
  };
  for (final String key in combos.keys) {
    final String columnId = key.split('|').first;
    final int storey = int.parse(key.split('|')[1]);
    final ColumnGroupResult? g = byCode[columnId];
    if (g == null || g.pCapKN <= 0 || g.mCapXKNm <= 0 || g.mCapYKNm <= 0) {
      continue;
    }
    for (final ColumnCombinationDemand d in combos[key]!.demands) {
      // The demand over what the section can carry, on the same three terms the
      // design checks: axial, and the two bending planes.
      final double u = d.axialKN.abs() / g.pCapKN +
          d.mxKNm.abs() / g.mCapXKNm +
          d.myKNm.abs() / g.mCapYKNm;
      final String? prev = chosen['$columnId|$storey'];
      final double prevU = prev == null
          ? -1
          : _utilizationOf(combos['$columnId|$storey']!, prev, g);
      if (u > prevU) chosen['$columnId|$storey'] = d.combinationId;
    }
  }
  if (chosen.isEmpty) return first;
  return modelColumnDesign(
    model,
    lateralCases,
    config,
    overrides,
    columnSideMmByCode,
    frameCache,
    heldMm,
    analysis,
    chosen,
  );
}

ColumnCombinationDemand? _demandFor(ColumnCombinations c, String? combinationId) {
  if (combinationId == null) return c.governing;
  for (final ColumnCombinationDemand d in c.demands) {
    if (d.combinationId == combinationId) return d;
  }
  return c.governing;
}

double _utilizationOf(
  ColumnCombinations c,
  String combinationId,
  ColumnGroupResult g,
) {
  for (final ColumnCombinationDemand d in c.demands) {
    if (d.combinationId != combinationId) continue;
    return d.axialKN.abs() / g.pCapKN +
        d.mxKNm.abs() / g.mCapXKNm +
        d.myKNm.abs() / g.mCapYKNm;
  }
  return -1;
}

/// The largest support reaction any load pattern can put on each support of one
/// beam line, at the line's design load: every combination of loaded and empty
/// spans is solved and the maximum kept. A column carries the maximum that can
/// arrive at it, which is why this, and not one all-spans-loaded case, is the
/// axial envelope.
List<double> reactionEnvelope(BeamLine line, double wKnm) {
  final n = line.beams.length;
  if (n == 0) return const [0.0];
  final best = List<double>.filled(n + 1, 0);
  final cases = 1 << (n > 8 ? 8 : n);
  for (var c = 0; c < cases; c++) {
    final spans = <BeamSpan>[
      for (var i = 0; i < n; i++)
        BeamSpan(
          lengthM: line.beams[i].spanM,
          wKnm: ((c >> (i > 7 ? 7 : i)) & 1) == 1 ? wKnm : 0.0,
        ),
    ];
    final r = ContinuousBeam(spans).solve().reactions;
    for (var i = 0; i <= n; i++) {
      best[i] = math.max(best[i], r[i].abs());
    }
  }
  return best;
}
