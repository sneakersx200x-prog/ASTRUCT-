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
// cannot read, and the guard in test/l10n/engine_language_guard_test.dart counts
// those. kSeismicCaseRefusal below is the pattern; copy it rather than write
// the next refusal another way.

import 'dart:math' as math;
import '../../input/tools/column_bars.dart';
import '../../results/check.dart';
import '../../results/uplift.dart';
import '../../input/tools/column_sections.dart';
import 'column_checks.dart';

import '../../input/tools/outcome.dart';
import '../loads/beam_loads.dart';
import '../beam/continuous_beam.dart';
import '../model/building_model.dart';
import '../frame/joint_moments.dart';
import '../frame/stiffness_factors.dart';
import '../misc/frame3_for_model.dart';
import '../misc/line_frame.dart';
import '../../input/tools/stirrup_detail.dart';
import '../../input/tools/development_length.dart';
import 'beams_at_column.dart';
import 'effective_length.dart';

/// The clause's own place for this column, for the ceiling on its steel.
ColumnPosition columnPositionOfType(ColumnType t) => switch (t) {
  ColumnType.interior => ColumnPosition.interior,
  ColumnType.edge => ColumnPosition.edge,
  ColumnType.corner => ColumnPosition.corner,
  ColumnType.none => ColumnPosition.interior,
};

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
/// It is a measure, not the verdict: the five conditions of cl 6-4-2 and the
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

/// The sentence a column row carries when a direction's bracing was never
/// stated. {0} is that direction: X or Y.
///
/// One template per count, not a list joined with "and": the join is a word,
/// and a word inside a slot is a word the dictionary never sees. A page in
/// Arabic would print "X and Y" in the middle of an Arabic sentence, which is
/// the same mixture the table names were pulled out of these strings for.
const String kBraceNoteUnstatedOne =
    'bracing not stated in direction {0}: say whether the building is braced '
    'in that direction (concrete walls carrying every horizontal force, and '
    'the five conditions of cl 6-4-2, p.6-41), and the column is not designed '
    'until you do';

/// The same sentence when both directions are unanswered: {0} and {1}.
const String kBraceNoteUnstatedBoth =
    'bracing not stated in directions {0} and {1}: say whether the building is '
    'braced in each (concrete walls carrying every horizontal force, and the '
    'five conditions of cl 6-4-2, p.6-41), and the column is not designed '
    'until you do';

/// The row's sentence when a direction is stated braced and the checklist is
/// what holds it back: the direction is answered, the conditions are not.
const String kBraceNoteConditionsOne =
    'braced in {0}: the five conditions of cl 6-4-2, p.6-41 are not confirmed, '
    'so the direction is not read as braced - confirm them on the columns '
    'page';

/// The same sentence for two directions: {0} and {1}.
const String kBraceNoteConditionsBoth =
    'braced in {0} and {1}: the five conditions of cl 6-4-2, p.6-41 are not '
    'confirmed, so neither direction is read as braced - confirm them on the '
    'columns page';

/// The sentence a column row carries when the two directions disagree. {0} and
/// {1} are the two states as keys ('braced', 'unbraced'), {2} the one the
/// column was designed on.
const String kBraceNoteFold =
    'braced in X: {0}, braced in Y: {1} - designed on the {2} state, because '
    'one H0 is used about both axes today. The other direction could be '
    'shorter.';

/// One line of the cl 6-4-2 checklist: the clause reference, the clause's own
/// wording, and whether the user confirmed it. Nothing here is inferred by the
/// code - a condition the code cannot check is the user's to confirm.
class BraceCondition {
  const BraceCondition({
    required this.code,
    required this.clauseEn,
    required this.key,
    required this.confirmed,
  });

  /// The clause's own number and item, as the page prints it.
  final String code;

  /// The same wording in English: the key the screen translates, so a row is
  /// one language and never a line of Arabic inside an English card.
  final String clauseEn;

  /// The project key this condition is confirmed in. Five conditions, five
  /// keys: one tick for five claims is a signature nobody can read back.
  final String key;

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

/// The lap a column's bars carry from one storey to the next, m per bar, from
/// the bar's own diameter and the concrete's grade: cl. 4-2-5-4 says a tension
/// lap is 1.3 Ld where more than half the bars are spliced at one section, and
/// Ld is the development length of 4-2-5 for that phi and that f_cu.
///
/// It used to be a flat 1.04 m, which is the right number for a 20 mm bar on
/// C25 and the wrong one for every other bar: 0.61 m for 12 mm (43 cm more
/// steel cut than the lap needs, printed in the schedule) and 1.27 m for 25 mm
/// (23 cm short, which is a bar that does not reach its lap). A lap is a
/// function of the bar, so it is computed from the bar.
double columnLapPerBarM({
  required double barDiaMm,
  required double fy,
  required double fcu,
}) {
  final double ld = developmentLengthMm(
    phiMm: barDiaMm,
    fy: fy,
    fcu: fcu,
    surface: BarSurface.deformed,
    end: BarEnd.straight,
    tension: true,
  );
  // A column is cast storey by storey and every bar is spliced at the slab
  // level, so more than half of them are spliced at one section.
  return tensionLapMm(
        ldMm: ld,
        lessThanTwiceRequired: true,
        moreThanHalfSpliced: true,
      ) /
      1000;
}


/// The fields a column config can be missing, one value each. A gap names the
/// field it is about so no reader can print one field's sentence for another's.
enum ColumnConfigGap { fcu, fy, cover }

class ColumnsConfig {
  /// The column's main bar, mm: the constructor's own default, named on the
  /// class so a reader that needs the bar does not build a whole config to
  /// find it, and so the default has one source rather than two.
  static const double defaultBarDiaMm = 16;

  const ColumnsConfig({
    // No defaults. As ∝ 1/fy and the section's capacity with sqrt(fcu), so a
    // column designed on the engine's own 30/400 is a column for another
    // building - and the screen used to fall back to exactly that when the
    // project had no grade.
    this.fcu,
    this.fy,
    /// Required: the cover the column is designed and drawn at. A default here
    /// was a column 5 or 15 mm shallow while the screen showed the project's
    /// own cover.
    required this.coverMm,
    this.barDiaMm = defaultBarDiaMm,
    this.coverBarMm = defaultBarDiaMm,
    this.stirrupDiaMm = 8,
    this.nFloors = 5,
    this.floorsPerGroup = 3,
    this.hGroundM = 3.5,
    this.hTypicalM = 3.0,
    this.beamMaxDepthMm = 700,
    this.brace = BraceState.unknown,
    this.braceX = BraceState.unknown,
    this.braceY = BraceState.unknown,
    this.braceWallsConcrete = false,
    this.braceSymmetric = false,
    this.braceNoLargeOpenings = false,
    this.braceNoSuddenStiffness = false,
    this.braceUniformLoads = false,
    this.braced = false,
    // Table 6-7, printed p.6-43: the short-column limit on lambda_t. The field
    // declarations carry the full reading, including the two columns this
    // engine does not measure.
    this.lambdaBraced = 15,
    this.lambdaUnbraced = 10,
    this.muMin = 0.008,
    this.muActive = 0.006,
    this.muMax = 0.04,
    this.minDimMm = 250,
    this.maxDimMm = 1000,
    this.coverNotEntered = false,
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
    this.alphaTop,
    this.alphaBottom,
    // True when alphaTop/alphaBottom are Eq [6-35] read at the model's own
    // joint, not numbers the engineer typed. The row that prints them says
    // which of the two it is: a measured joint and a stated one are not the
    // same claim, and the screen must not present the first as the second.
    this.alphaFromFrame = false,
    this.baseMomentDesigned,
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
    // cl. 6-1(ي): the effective second moments the frame is solved with. The
    // clause's cracked set is the default; the uncracked one is stated.
    this.stiffness = StiffnessFactors.cracked,
  });

  /// cl. 6-1(ي): what the frame multiplies each member's I_g by.
  ///
  /// Carried here, not read inside the frame builder, so one choice reaches
  /// the space frame, the plane frame and the walls together - three paths
  /// that would otherwise each keep their own idea of what is cracked.
  final StiffnessFactors stiffness;

  /// The two grades, from the project. Null when the project has not entered
  /// them, and then no column is designed.
  final double? fcu;
  final double? fy;

  /// The most passes the sizing loop may take. See [settlePassCap] above.
  final int settlePassCap;

  /// What this config is missing, as data: the field, and the sentence that
  /// names it.
  ///
  /// The sentence used to be a bare string in a list, and every reader picked
  /// one of them - `first` in two places, and a screen that printed the grades
  /// line for any empty group list. Three separate fixes to three callers left
  /// the shape alone, so the next caller wrote it again. A gap now carries the
  /// field it is about, and a reader that prints a gap prints the field's own
  /// sentence: a sentence about a field that was not checked cannot be built
  /// from this list.
  List<({ColumnConfigGap field, String message})> get gaps => [
    if (fcu == null)
      (field: ColumnConfigGap.fcu, message: 'the concrete grade f_cu'),
    if (fy == null)
      (field: ColumnConfigGap.fy, message: 'the steel grade f_y'),
    // No exposure section, no table entry: the cover is read from جدول (٤-١٣)
    // ص.٤-٧٢ through the section, and a cover the app picked itself is a column
    // designed and drawn shallower than the table allows. Named, not defaulted.
    if (coverMm <= 0)
      (
        field: ColumnConfigGap.cover,
        // Two reasons for the same zero, and the reader is told the one that is
        // true: a cover the project does not hold is a field on the project
        // page, and an exposure section is a choice on the cover card. Naming
        // the wrong one sends him to the wrong page.
        message: coverNotEntered
            ? 'the concrete cover is not entered, and it is read from Table '
                '4-13 through the exposure section: both are on the cover card '
                'in the inputs page, and the column is not designed on a '
                'number the app chose'
            : 'the exposure section (the cover is read from Table 4-13 '
                'through it, and the app does not choose one)',
      ),
  ];

  /// What this config is missing, named one at a time. A view of [gaps] for
  /// callers that only need the sentences.
  List<String> get missing => [for (final g in gaps) g.message];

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

  /// The bar the cover was read for, mm. The cover is a function of the bar -
  /// table 4-13 raises it to the largest bar in the section - and the bar is a
  /// design output: a design that settles on a bar larger than this one has a
  /// cover read for a bar it is not built with.
  final double coverBarMm;
  final double stirrupDiaMm;
  final int nFloors;
  final int floorsPerGroup;
  final double hGroundM;
  final double hTypicalM;
  final double beamMaxDepthMm;

  /// cl 6-4-2: whether the building is braced. Three states, not two: a
  /// building whose concrete walls and five conditions have not been confirmed
  /// is not "unbraced", it is unknown - and unknown takes the tighter limit,
  /// because the tighter limit is the safe direction and the other one is not.
  final BraceState brace;

  /// The bracing in each horizontal direction, as the project answered it.
  /// A building is braced by the walls that carry the horizontal force in that
  /// direction, and it can have them in one direction and not the other - so
  /// the question is asked twice and the answer is kept twice. [brace] above
  /// is the caller stating the building outright, and it wins over both.
  final BraceState braceX;
  final BraceState braceY;

  /// The five things cl 6-4-2 asks for before a building counts as braced: the
  /// concrete walls that carry every horizontal force, continuous through the
  /// height and tied to the foundations, and the five conditions - a roughly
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
      code: '6-4-2 (و)',
      clauseEn:
          'concrete walls continuous over the full height of the building, '
          'connected to the foundations, carrying every horizontal force',
      key: 'braceConditionWalls',
      confirmed: braceWallsConcrete,
    ),
    BraceCondition(
      code: '6-4-2 (١)',
      clauseEn: 'a roughly symmetric layout in plan',
      key: 'braceConditionSymmetric',
      confirmed: braceSymmetric,
    ),
    BraceCondition(
      code: '6-4-2 (٢)',
      clauseEn: 'no large openings that disturb the shear deformation',
      key: 'braceConditionNoLargeOpenings',
      confirmed: braceNoLargeOpenings,
    ),
    BraceCondition(
      code: '6-4-2 (٣)',
      clauseEn: 'no sudden change of stiffness up the height',
      key: 'braceConditionNoSuddenStiffness',
      confirmed: braceNoSuddenStiffness,
    ),
    BraceCondition(
      code: '6-4-2 (٤)',
      clauseEn: 'loads even over the full height',
      key: 'braceConditionUniformLoads',
      confirmed: braceUniformLoads,
    ),
  ];

  /// The conditions the user has not confirmed yet, in clause order.
  List<BraceCondition> get braceUnconfirmed =>
      braceChecklist.where((c) => !c.confirmed).toList();

  /// The bracing in X, from the caller's outright statement or the project's
  /// own answer for that direction.
  ///
  /// "Braced" is a claim about five conditions of cl 6-4-2, and a direction
  /// stated braced without them confirmed is not braced: it is still unknown,
  /// which is the state the checklist exists to keep it in. Unbraced needs no
  /// checklist - a building without the walls is unbraced whether or not
  /// anyone has looked at the five conditions.
  /// The directions the project stated braced, in clause order, before the
  /// checklist is read. A direction in here was answered; what is missing is
  /// the five conditions, and a sentence that names the direction instead
  /// sends the reader back to the question he already answered.
  List<String> get braceStatedBracedDirections => <String>[
    if (brace == BraceState.braced || braceX == BraceState.braced) 'X',
    if (brace == BraceState.braced || braceY == BraceState.braced) 'Y',
  ];

  /// True where the checklist is what holds a stated braced direction back.
  bool get braceConditionsHoldBack =>
      braceStatedBracedDirections.isNotEmpty && !braceAllConfirmed;

  /// The refusal the slenderness cap earns: the conditions when they are the
  /// missing answer, the direction when the direction is.
  String get bracingRefusalKey {
    if (!braceConditionsHoldBack) return kEffectiveLengthBracingUnstated;
    return braceStatedBracedDirections.length == 1
        ? kEffectiveLengthBracingConditionsOne
        : kEffectiveLengthBracingConditionsBoth;
  }

  /// The slots [bracingRefusalKey] takes.
  List<String> get bracingRefusalArgs => braceConditionsHoldBack
      ? braceStatedBracedDirections
      : braceNoteArgs;

  BraceState get braceXResolved => _direction(brace, braceX);

  /// The bracing in Y, the same way.
  BraceState get braceYResolved => _direction(brace, braceY);

  BraceState _direction(BraceState outright, BraceState stated) {
    final BraceState s = outright != BraceState.unknown ? outright : stated;
    if (s == BraceState.braced && !braceAllConfirmed) return BraceState.unknown;
    return s;
  }

  /// The state the limits are taken from: braced only when BOTH directions are
  /// braced, unknown when either direction is unknown, and unbraced when
  /// either is unbraced. One H0 is used about both axes today, so the pair is
  /// reduced to the one that governs - the longer, unbraced one.
  BraceState get braceResolved {
    final BraceState x = braceXResolved;
    final BraceState y = braceYResolved;
    if (x == BraceState.unknown || y == BraceState.unknown) {
      return BraceState.unknown;
    }
    if (x == BraceState.unbraced || y == BraceState.unbraced) {
      return BraceState.unbraced;
    }
    return BraceState.braced;
  }

  /// The old two-state flag, kept so the wall screen and the tests that set it
  /// keep working. [brace] decides; this only fills it when the caller sets it.
  final bool braced;

  /// The short-column limit on lambda_t = H_e/t for a building braced in the
  /// direction, read from Table 6-7, printed p.6-43 (PDF 234). The page prints
  /// the table's number reversed, «جدول ٧-٦», the same way it prints every
  /// clause; the address is 6-7.
  ///
  /// The table has three columns: 15 is lambda_t (15 braced, 10 unbraced),
  /// beside it lambda_D = 12 for a circular section and lambda_i = 50 for the
  /// general radius-of-gyration ratio (8 and 35 unbraced). This file is the
  /// rectangular path and measures lambda_t, which is the code's measure for a
  /// rectangle; a circular section goes through `circular_column.dart`, where
  /// lambda_D is checked against the same table's 12 and 8.
  ///
  /// lambda_i is not a third check this app is missing. It is the same limit in
  /// other units: with i = 0.30 b (Eq 6-32-a) lambda_i = lambda_t / 0.30, so the
  /// table's 50 and 35 come to lambda_t 15.0 and 10.5, and the lambda_t cell
  /// (15 and 10) is the stricter of the two; with i = 0.25 D (Eq 6-32-b)
  /// lambda_i = 4 lambda_D, so 50 and 35 come to lambda_D 12.5 and 8.75, and the
  /// lambda_D cell (12 and 8) is stricter again. Arithmetic on the table's own
  /// numbers, not a second reading of the page.
  final double lambdaBraced;

  /// The same table's unbraced cell: 10 on lambda_t, Table 6-7, p.6-43. The
  /// slender ceiling above it is Table 6-8 on the same page (30 braced, 23
  /// unbraced on lambda_t; 25 and 18 on lambda_D; 100 and 70 on lambda_i).
  final double lambdaUnbraced;
  final double muMin;
  final double muActive;
  final double muMax;
  final double minDimMm;
  final double maxDimMm;

  /// True when the project holds no cover for the columns, so [coverMm] is the
  /// zero that refuses rather than a number the app chose. The gap's sentence
  /// reads this to name the field the engineer has to fill.
  final bool coverNotEntered;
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

  /// alpha at each end - Eq [6-35]'s joint stiffness, p.6-44 - when the
  /// engineer states it. Null is nobody stating it, and the general route then
  /// takes the page's own 10 for the two ends it names (a base not designed for
  /// moment, and an end nothing restrains) and refuses for the rest.
  final double? alphaTop;
  final double? alphaBottom;

  /// Whether the footing under this column is designed to resist moments.
  ///
  /// It is the page's own question, not a case: item ب of p.6-45 gives alpha =
  /// 10 at a column end connected to a base not designed for moment, whatever
  /// case that end carries. False therefore overrides the bottom end's case;
  /// true leaves the case to say what it says; null is nobody having answered,
  /// and then the case's own value stands rather than a guess about the base.
  final bool? baseMomentDesigned;

  /// Whether [alphaTop] and [alphaBottom] are the joint's own ratio from
  /// Eq [6-35] on the model, rather than a number the engineer stated.
  final bool alphaFromFrame;

  /// alpha at the bottom end: the page's 10 when the base is stated as not
  /// designed for moment, which beats any case, and otherwise the case's own
  /// value or the number stated by hand.
  double? get alphaAtBottomEnd => baseMomentDesigned == false
      ? kAlphaBaseNotDesignedForMoment
      : alphaForEndCase(bottomEndCase, stated: alphaBottom);

  /// The alpha the design actually used at each end, after the page's range.
  double? get alphaTopUsed => alphaForEndCase(topEndCase, stated: alphaTop);
  double? get alphaBottomUsed => alphaAtBottomEnd;

  /// A number was typed outside the page's range and replaced, and the screen
  /// says so rather than printing a joint the page does not allow: 0.8 entered
  /// and 1.00 used is a column designed on a different joint than the engineer
  /// asked for, silently.
  ({String key, List<String> args})? get alphaClampNote {
    String f(double v) => v.toStringAsFixed(2);
    final double? topUsed = alphaTopUsed;
    final double? bottomUsed = alphaBottomUsed;
    if (alphaTop != null && topUsed != null && (alphaTop! - topUsed).abs() > 1e-9) {
      return (
        key: 'alpha at the top was stated {0}; the page keeps alpha between 1 '
            'and 10, so the design uses {1}',
        args: <String>[f(alphaTop!), f(topUsed)],
      );
    }
    if (baseMomentDesigned != false &&
        alphaBottom != null &&
        bottomUsed != null &&
        (alphaBottom! - bottomUsed).abs() > 1e-9) {
      return (
        key: 'alpha at the base was stated {0}; the page keeps alpha between 1 '
            'and 10, so the design uses {1}',
        args: <String>[f(alphaBottom!), f(bottomUsed)],
      );
    }
    return null;
  }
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

  /// Tables!C49 / C50 by bracing state, in three states.
  ///
  /// `null` is the third one. The old getter answered `unknown` with the
  /// config's `braced` flag, so a building nobody had answered was limited as
  /// unbraced and every row read that as a fact. A caller now says what it does
  /// with the missing answer: return null, print the refusal, or hold a guard
  /// that makes the state unreachable.
  bool? get isBraced => switch (braceResolved) {
    BraceState.braced => true,
    BraceState.unbraced => false,
    BraceState.unknown => null,
  };

  /// The sentence a row carries about the bracing, as a dictionary key and the
  /// slots it takes - never as a finished English sentence.
  ///
  /// A row that says only "unbraced" tells an engineer who knows his building
  /// has walls in X that the app is wrong. The row says which direction was not
  /// stated, and when the two directions differ it says which one the column
  /// was designed on and that the other could be shorter. The sentence is a key
  /// so the page prints it in the reader's language; the slots that name a
  /// state are keys too ('braced', 'unbraced'), and the screen translates them
  /// before it fills them.
  String? get braceNoteKey {
    // A stated braced direction held back by the checklist is not an
    // unanswered direction: the row names the conditions, not the direction.
    if (braceConditionsHoldBack) {
      return braceStatedBracedDirections.length == 1
          ? kBraceNoteConditionsOne
          : kBraceNoteConditionsBoth;
    }
    final BraceState x = braceXResolved;
    final BraceState y = braceYResolved;
    if (x == BraceState.unknown && y == BraceState.unknown) {
      return kBraceNoteUnstatedBoth;
    }
    if (x == BraceState.unknown || y == BraceState.unknown) {
      return kBraceNoteUnstatedOne;
    }
    if (x != y) return kBraceNoteFold;
    return null;
  }

  /// The slots [braceNoteKey] takes.
  List<String> get braceNoteArgs {
    if (braceConditionsHoldBack) return braceStatedBracedDirections;
    final BraceState x = braceXResolved;
    final BraceState y = braceYResolved;
    if (x == BraceState.unknown || y == BraceState.unknown) {
      return <String>[
        if (x == BraceState.unknown) 'X',
        if (y == BraceState.unknown) 'Y',
      ];
    }
    if (x != y) {
      return <String>[x.name, y.name, braceResolved.name];
    }
    return const <String>[];
  }

  /// The same sentence in English, for a caller that prints no page: a report
  /// field, a test, a log. The screen uses the key.
  String? get braceNote => switch (braceNoteKey) {
        kBraceNoteUnstatedOne =>
          kBraceNoteUnstatedOne.replaceFirst('{0}', braceNoteArgs.first),
        kBraceNoteUnstatedBoth => kBraceNoteUnstatedBoth
            .replaceFirst('{0}', braceNoteArgs[0])
            .replaceFirst('{1}', braceNoteArgs[1]),
        kBraceNoteFold => kBraceNoteFold
            .replaceFirst('{0}', braceNoteArgs[0])
            .replaceFirst('{1}', braceNoteArgs[1])
            .replaceFirst('{2}', braceNoteArgs[2]),
        _ => null,
      };

  /// The slenderness cap, or null when the bracing is not stated: 15/30 braced
  /// against 10/23 unbraced, so a cap here would be the missing answer wearing
  /// a number.
  ///
  /// The first of each pair is the short-column limit from Table 6-7 and the
  /// second is the slender ceiling from Table 6-8, both printed on p.6-43
  /// (PDF 234). This getter returns the short-column limit only; the ceiling is
  /// [slendernessVerdict]'s, which reads the same page.
  double? get lambdaLimit => switch (isBraced) {
    true => lambdaBraced,
    false => lambdaUnbraced,
    null => null,
  };

  /// H0/H, from the pair of end cases, by the table the building is in.
  /// Whether the building is braced in X.
  bool get isBracedX => braceXResolved == BraceState.braced;

  /// Whether the building is braced in Y.
  bool get isBracedY => braceYResolved == BraceState.braced;

  /// H0/H in X, read from the table the X direction's bracing state picks.
  ///
  /// A building braced in X and not in Y is two different columns about its two
  /// axes: 0.75 about the braced one and 1.20 about the other. One ratio for
  /// both axes shortened the column in the direction nothing was holding, so
  /// the ratio is kept per direction and each axis is sized and checked on its
  /// own.
  EffectiveLength get effectiveLengthX => _effectiveLengthFor(braceXResolved, 'X');

  /// H0/H in Y, the same way.
  EffectiveLength get effectiveLengthY => _effectiveLengthFor(braceYResolved, 'Y');

  /// The governing ratio: the longer of the two, for the callers that print one
  /// number - a report line, a footing that takes the column's length. The
  /// design itself does not use it; it reads each axis from its own.
  EffectiveLength get effectiveLength {
    final EffectiveLength x = effectiveLengthX;
    final EffectiveLength y = effectiveLengthY;
    if (!x.ok) return x;
    if (!y.ok) return y;
    return y.ratio! > x.ratio! ? y : x;
  }

  /// The general route of p.6-44 read at the same ends and the same alpha, for
  /// the row that prints the table's number beside it.
  ///
  /// The design stays on the table - the clause allows the tables for an
  /// ordinary building, and the general route is the fallback for a pair of ends
  /// the tables do not carry. But the two routes can disagree by a tenth, and a
  /// tenth on the effective length is a tenth on the slenderness of every column
  /// in the building: the engineer sees both numbers and which one is being
  /// used, rather than a single number that looks like the only one.
  EffectiveLength? get effectiveLengthGeneralComparison {
    final EffectiveLength t = effectiveLength;
    if (!t.ok) return null;
    if (t.source == kEffectiveLengthGeneralBraced ||
        t.source == kEffectiveLengthGeneralUnbraced) {
      return null;
    }
    // `isBraced!` is a guard, not an assumption: `effectiveLength` above
    // already refused when the bracing is unstated (`!t.ok` returned), so the
    // unknown state cannot reach this line.
    final EffectiveLength g = effectiveLengthGeneral(
      braced: isBraced!,
      top: topEndCase,
      bottom: bottomEndCase,
      alphaTop: alphaForEndCase(topEndCase, stated: alphaTop),
      alphaBottom: alphaAtBottomEnd,
    );
    return g.ok ? g : null;
  }

  EffectiveLength _effectiveLengthFor(BraceState state, String axis) {
    final double? ke = keManual;
    // A factor stated by hand answers the question the table would have, so a
    // building with no bracing answer still designs - on the engineer's number,
    // marked as his.
    final bool braced = state == BraceState.braced;
    if (ke == null && state == BraceState.unknown) {
      // The tables print a cell for braced and a cell for unbraced. A state
      // nobody answered is neither, and reading the unbraced cell for it is a
      // number the project never gave: every column in the building came out
      // on 1.20 whatever the frame was. The end-case pair is refused the same
      // way, one function above.
      return EffectiveLength(
        refusalKey: bracingRefusalKey,
        refusalArgs: braceConditionsHoldBack
            ? braceStatedBracedDirections
            : <String>[axis],
      );
    }
    if (ke != null) {
      return effectiveLengthManual(
        ke: ke,
        braced: braced,
        top: topEndCase,
        bottom: bottomEndCase,
      );
    }
    final EffectiveLength table = effectiveLengthRatio(
      braced: braced,
      top: topEndCase,
      bottom: bottomEndCase,
    );
    // The tables print no cell for a case-4 bottom end, and a cantilever column
    // was refused outright. p.6-44 prints the general route for exactly the
    // pairs the tables do not carry, and it is written for the unbraced
    // building a case-4 end belongs to; a braced building with a case-4 end is
    // a contradiction the table's refusal names, and it keeps it.
    //
    // A base stated as not designed for moment takes the general route too, and
    // that is the page's own reading: case 1 covers a footing only «إذا كانت
    // الأساسات مصممة لتحمل العزوم», and item ب then gives that end alpha = 10.
    // Reading the table's case-1 cell anyway would hand back 1.20 for an end the
    // page has just taken out of case 1.
    // A stated alpha is the joint measured. Eq [6-35] is the joint's own
    // stiffness ratio, and the tables are a substitute for a joint nobody
    // measured - so when the analysis has given the joint its alpha, the
    // general route is the one that designs the column and the table is not.
    //
    // This line used to return the table whenever it had a cell, whatever
    // alpha was stated: the engineer typed the joint's stiffness (the columns
    // screen asks for it under «alpha at the top (Eq 6-35)»), the row printed
    // the general route's number beside it, and the design ran on the table.
    // A number shown and a different number used is the defect this file is
    // supposed to be the end of.
    final bool alphaStated = alphaTop != null || alphaBottom != null;
    if (!alphaStated && table.ok && baseMomentDesigned != false) return table;
    if (topEndCase == null || bottomEndCase == null) return table;
    // Eq [6-33] is the braced building's own general route, so a braced
    // building with a stated alpha takes it like any other; the table is the
    // fallback only while the joint is unmeasured.
    if (!alphaStated && braced && baseMomentDesigned != false) return table;
    return effectiveLengthGeneral(
      braced: braced,
      top: topEndCase,
      bottom: bottomEndCase,
      alphaTop: alphaForEndCase(topEndCase, stated: alphaTop),
      alphaBottom: alphaAtBottomEnd,
    );
  }

  /// The sentence a row carries when the stated factor sits below the table
  /// this building's bracing state reads, or null when it does not.
  ///
  /// A mark, not a refusal: the design runs on the stated factor, and the row
  /// says what that factor is being compared with.
  /// The dictionary key the row prints, or null when it prints no mark.
  ///
  /// This is a key with placeholders, never a sentence with the numbers already
  /// in it: a filled sentence is a key the dictionary never held, so tr() handed
  /// it back in English and the card carried an English paragraph on an Arabic
  /// page. [keMarkArgs] holds the numbers, in this key's order.
  String? get keMarkTemplate {
    final EffectiveLength e = effectiveLength;
    final double? ke = e.ratio;
    if (!e.belowTable || ke == null) return null;
    // No table is named when the bracing is unstated: the card prints the
    // refusal key with [braceNoteArgs] instead.
    if (isBraced == null) return bracingRefusalKey;
    return kEffectiveLengthBelowTable;
  }

  /// The three arguments of [kEffectiveLengthBelowTable], in order: the stated
  /// factor, the table the bracing state reads, and that table's lowest cell.
  ///
  /// [keMark] substitutes them into the English sentence, which is what the
  /// sheet prints. A screen that printed that sentence had an English
  /// paragraph on an Arabic page: the dictionary holds the key with its
  /// placeholders, and a sentence with the numbers already in it is a key the
  /// dictionary never held. The screen translates the key with these.
  List<String>? get keMarkArgs {
    final EffectiveLength e = effectiveLength;
    final double? ke = e.ratio;
    if (!e.belowTable || ke == null) return null;
    final bool? bracedNow = isBraced;
    // Unstated bracing prints the refusal key, whose one argument is the
    // directions the project has not answered.
    if (bracedNow == null) return bracingRefusalArgs;
    return <String>[
      ke.toStringAsFixed(2),
      bracedNow ? kEffectiveLengthTableBraced : kEffectiveLengthTableUnbraced,
      effectiveLengthLowest(braced: bracedNow).toStringAsFixed(2),
    ];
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
    coverBarMm: coverBarMm,
    stirrupDiaMm: stirrupDiaMm,
    nFloors: nFloors,
    floorsPerGroup: floorsPerGroup,
    hGroundM: hGroundM,
    hTypicalM: hTypicalM,
    beamMaxDepthMm: beamMaxDepthMm,
    brace: brace,
    // The two directions travel with the copy. They were dropped here, and a
    // config rebuilt for another building came back with its bracing unknown:
    // the columns of that building were then refused for an answer the project
    // had already given.
    braceX: braceX,
    braceY: braceY,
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
    // The joint travels with the copy. It was dropped here, and a config
    // rebuilt for another bar came back on the end-case table: the design at
    // the next bar was read at a different effective length from the design at
    // the first, silently, and the row showed the first.
    alphaTop: alphaTop,
    alphaBottom: alphaBottom,
    alphaFromFrame: alphaFromFrame,
    baseMomentDesigned: baseMomentDesigned,
    seismic: seismic,
    seismicCaseComputed: seismicCaseComputed,
    settlePassCap: settlePassCap,
    stiffness: stiffness,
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

  /// The same config with one number changed: the column's main bar, mm. The
  /// diameter is a design output, so the design has to be able to run the same
  /// location at another bar without rebuilding every other field by hand.
  ColumnsConfig withBarDiameter(double phiMm) => ColumnsConfig(
    fcu: fcu,
    fy: fy,
    coverMm: coverMm,
    barDiaMm: phiMm,
    coverBarMm: coverBarMm,
    stirrupDiaMm: stirrupDiaMm,
    nFloors: nFloors,
    floorsPerGroup: floorsPerGroup,
    hGroundM: hGroundM,
    hTypicalM: hTypicalM,
    beamMaxDepthMm: beamMaxDepthMm,
    brace: brace,
    braceX: braceX,
    braceY: braceY,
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
    // The joint travels with the copy. It was dropped here, and a config
    // rebuilt for another bar came back on the end-case table: the design at
    // the next bar was read at a different effective length from the design at
    // the first, silently, and the row showed the first.
    alphaTop: alphaTop,
    alphaBottom: alphaBottom,
    alphaFromFrame: alphaFromFrame,
    baseMomentDesigned: baseMomentDesigned,
    seismic: seismic,
    seismicCaseComputed: seismicCaseComputed,
    settlePassCap: settlePassCap,
    stiffness: stiffness,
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

  /// The same config with the joint's own alpha at both ends: Eq [6-35] read
  /// on the model, not a number typed on the card.
  ColumnsConfig withJointAlpha({
    required double top,
    required double bottom,
  }) => ColumnsConfig(
    fcu: fcu,
    fy: fy,
    coverMm: coverMm,
    barDiaMm: barDiaMm,
    coverBarMm: coverBarMm,
    stirrupDiaMm: stirrupDiaMm,
    nFloors: nFloors,
    floorsPerGroup: floorsPerGroup,
    hGroundM: hGroundM,
    hTypicalM: hTypicalM,
    beamMaxDepthMm: beamMaxDepthMm,
    brace: brace,
    braceX: braceX,
    braceY: braceY,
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
    // The joint this copy is about, and the flag that says the ratio was
    // measured at the model's joint rather than typed on the card.
    alphaTop: top,
    alphaBottom: bottom,
    alphaFromFrame: true,
    baseMomentDesigned: baseMomentDesigned,
    seismic: seismic,
    seismicCaseComputed: seismicCaseComputed,
    settlePassCap: settlePassCap,
    stiffness: stiffness,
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

  /// The same config with the cover read for another bar: the two numbers the
  /// cover is a function of, changed together.
  ColumnsConfig withCover({
    required double coverMm,
    required double coverBarMm,
  }) => ColumnsConfig(
    fcu: fcu,
    fy: fy,
    coverMm: coverMm,
    barDiaMm: barDiaMm,
    coverBarMm: coverBarMm,
    stirrupDiaMm: stirrupDiaMm,
    nFloors: nFloors,
    floorsPerGroup: floorsPerGroup,
    hGroundM: hGroundM,
    hTypicalM: hTypicalM,
    beamMaxDepthMm: beamMaxDepthMm,
    brace: brace,
    braceX: braceX,
    braceY: braceY,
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
    // The joint travels with the copy. It was dropped here, and a config
    // rebuilt for another bar came back on the end-case table: the design at
    // the next bar was read at a different effective length from the design at
    // the first, silently, and the row showed the first.
    alphaTop: alphaTop,
    alphaBottom: alphaBottom,
    alphaFromFrame: alphaFromFrame,
    baseMomentDesigned: baseMomentDesigned,
    seismic: seismic,
    seismicCaseComputed: seismicCaseComputed,
    settlePassCap: settlePassCap,
    stiffness: stiffness,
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

/// The design with the cover read for the bar it settles on.
///
/// The cover is a function of the largest bar in the section (table 4-13) and
/// the bar is a design output, so the two are joined by running the design,
/// reading the cover for the bar it settled on, and running it again. Three
/// passes; a design that still carries a bar larger than its cover after them
/// is returned as it is, and every group whose bar is past its cover says so on
/// its own row. A loop that took the last number and stayed quiet would publish
/// a drawing with a cover nobody read.
ColumnsDesign designWithCoverForItsBar({
  required ColumnsDesign Function(ColumnsConfig) designAt,
  required ColumnsConfig Function(double largestBarMm) configFor,
  int passes = 3,
}) {
  ColumnsDesign design = designAt(configFor(0));
  for (var pass = 0; pass < passes; pass++) {
    final double? chosen = design.largestBarDiaMm;
    if (chosen == null || chosen <= design.config.coverBarMm + 1e-9) break;
    design = designAt(configFor(chosen));
  }
  return design;
}

/// The bars the engine may design a column with, mm, tried smallest first.
///
/// A section that cannot hold Ø16 can hold Ø12: the clear spacing between bars
/// is what a bar diameter decides on its own, and the engine used to print the
/// failing row instead of the bar that fits.
const List<double> kColumnBarCandidates = <double>[12, 16, 20, 25];

/// One column location: the reaction and moments the beam analysis gives it.
/// The reaction is O on the sheet, which the workbook reads from two hand-mapped
/// cells of the Calc sheet per location (docs/analysis/columns_load_map.csv).
class ColumnLocation {
  const ColumnLocation({
    required this.id,
    required this.xIndex,
    required this.yIndex,
    required this.type,
    required this.reactionKN,
    required this.deadKN,
    required this.baseDeadKN,
    required this.mxKNm,
    required this.myKNm,
    this.mxByStoreyKNm = const [],
    this.myByStoreyKNm = const [],
    this.governingCaseX = '',
    this.governingCaseY = '',
    this.sourceCells = '',
    this.floors,
    this.fromFloor = 1,
  }) : assert(xIndex >= 0, 'a column stands on a grid line'),
       assert(yIndex >= 0, 'a column stands on a grid line');

  final int id;

  /// Where the column stands in the model's own grid: the index of its line in
  /// X and in Y. A column's position in the grid is its identity on the plan,
  /// so it is stated here rather than inferred from the order the design
  /// happens to list columns in - the first column a frame does not reach
  /// would break any order-based link.
  final int xIndex, yIndex;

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
  final double? deadKN;

  /// The same dead load before it is divided by the storeys the column stands
  /// on, kN: the whole column from its base up. [deadKN] is that over
  /// [ColumnLocation]'s own floors, which is what the column is sized per
  /// storey; a footing carries the whole of it and would otherwise have to
  /// multiply back, deriving a number this already holds.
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

  /// The name of the case that produced this column's largest moment in each
  /// plane, as the space frame named it. Empty when the design fell back to the
  /// plane frame, which carries no case names - and the row says that instead
  /// of leaving a blank that reads as "no case governs".
  final String governingCaseX, governingCaseY;
  final List<double> myByStoreyKNm;
  final String sourceCells;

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
/// من: سدس الارتفاع الصافي للعمود، البعد الأكبر لقطاع العمود، ٥٠٠ مم». So the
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
  final maxLimit = braced ? 30.0 : 23.0;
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
  ColumnGroupResult({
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
    this.demandBeforeStepMm,
    this.cappedByMaxDimMm = false,
    this.enteredOverMaxMm = 0,
    this.nonFiniteEntered = false,
    this.limitDimMm = 0,
    this.coverBarSettled = true,
    required this.settlePasses,
    required this.momentFactor,
    required this.mxKNm,
    required this.myKNm,
    this.mxByStoreyKNm = const [],
    this.myByStoreyKNm = const [],
    this.governingCaseX = '',
    this.governingCaseY = '',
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
    required this.coverMm,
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
    required this.steelClauseCeilingPct,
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
    this.keMarkTemplate,
    this.keMarkArgs,
    this.alphaTop,
    this.alphaBottom,
    this.alphaFromFrame = false,
    this.alphaBeamDepthProvisional = false,
    this.alphaCapGoverns = false,
    this.keUsed,
  });

  final String code;

  /// The mark a stated effective-length factor earns when it sits below the
  /// table: the row is designed on the stated value and says so. The key and
  /// its arguments are kept apart so the screen prints the page's language.
  final String? keMarkTemplate;

  /// The numbers [keMarkTemplate] asks for, in its own order.
  final List<String>? keMarkArgs;

  /// Alpha at each end, as the design used it: Eq [6-35]'s joint ratio from
  /// the model when [alphaFromFrame], and otherwise the end case's own value.
  final double? alphaTop;
  final double? alphaBottom;

  /// True when the two alphas above are the frame's joint ratio rather than a
  /// number stated on the card. The row that prints them says which.
  final bool alphaFromFrame;

  /// True when the beam depth the ratio was read on is the config's own,
  /// because the model had not sized a beam yet.
  final bool alphaBeamDepthProvisional;

  /// True when the page's cap on the ratio is what decided H0/H - a braced
  /// building at alpha 4 or more reads 1.000 whatever the joint is, and the
  /// row says the cap governs rather than naming a joint number the length
  /// does not follow.
  final bool alphaCapGoverns;

  /// H0/H the design ran on for this group, from that group's own joint.
  final double? keUsed;

  final ColumnType type;
  final int group;
  final bool active;
  final double groupHeightM;
  final double clearHeightM;
  /// The reaction of one floor of this column line, kN. It is not the load the
  /// group was designed on: the group carries every floor above it, and that
  /// number is [storeyLoadKN]. A reader who sees this one alone takes it for the
  /// group's load and reads a 300x300 column as carrying 527 kN when the design
  /// used 1001 kN.
  final double reactionKN;

  /// The load the design used for this group of storeys, kN: the floors above
  /// it, built from [reactionKN] by the first-storey and per-floor factors.
  final double storeyLoadKN;

  /// The same number as [storeyLoadKN], under the name a row prints.
  double get groupLoadKN => storeyLoadKN;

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

  /// The demand, mm, at the grid size one step below the one adopted, when the
  /// loop had to step up to carry itself. Null when no step was taken.
  final double? demandBeforeStepMm;

  /// True when the section the design needs is larger than the limit the
  /// engineer set on the card. The loop stops at the limit and the row says so
  /// instead of growing past a number a person chose for a reason.
  final bool cappedByMaxDimMm;

  /// The section he entered on the card, mm, when it is above [limitDimMm].
  /// Zero otherwise. The engine does not change his number: the row is built at
  /// the size he typed and every check is made on it, and this is the flag that
  /// says it is above the limit he set, so the row cannot pass in silence.
  final double enteredOverMaxMm;

  /// True when the section on the card is not a number at all: NaN or an
  /// infinity. `b > 0` is false for a NaN, so the entry was skipped and the
  /// engine's own size was published - a column built at 500 mm for a number
  /// the engineer typed and nobody answered. The row says it instead.
  final bool nonFiniteEntered;

  /// The limit the section stopped at, mm: the number the engineer entered.
  final double limitDimMm;

  /// The most bars this section's perimeter can hold at the clause's clear
  /// spacing: each bar takes its own diameter plus the same again as the gap
  /// cl 7-3-3-1 asks for, so the perimeter holds half of itself divided by the
  /// bar. Not a chosen number - the geometry of the section.
  double get barsThePerimeterHolds =>
      barDiaMm <= 0 ? 0 : (barPerimeterMm / (2 * barDiaMm)).floorToDouble();

  /// The section cannot hold what the design put in it: the steel is past the
  /// ceiling, the bars are closer than the clause allows, or there are more of
  /// them than the perimeter holds. The card says so in one sentence instead of
  /// printing four failures and drawing a section that cannot be built.
  bool get sectionTooSmall =>
      active &&
      (steelPct > steelMaxPct + 1e-9 ||
          clearBarSpacingMm < barDiaMm - 1e-9 ||
          barCount > barsThePerimeterHolds + 1e-9);

  /// False when the bar this group is built with is larger than the bar the
  /// cover was read for. The cover is a function of the bar, so a group here
  /// has a cover read for a bar it is not built with - the row says so and the
  /// drawing is not published as if it were right.
  final bool coverBarSettled;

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
  /// The key of [convergenceCheck]'s sentence and the slots it takes.
  String? get convergenceNoteKey => !settled
      ? kConvergenceNotSettled
      : !sizeSettled
      ? kConvergenceShortfall
      : null;

  List<String> get convergenceNoteArgs => !settled
      ? <String>['$settlePasses']
      : !sizeSettled
      ? <String>[sizeShortfallMm.toStringAsFixed(0)]
      : const <String>[];

  String get convergenceCheck => !settled
      ? 'REVIEW: did not settle in $settlePasses passes - the section was still '
            'growing when the loop stopped, so the load on it is short by its '
            'own last increment of self weight and this row is not a design'
      : !sizeSettled
      ? 'REVIEW: the section did not meet its own demand in the passes it took '
            '(${sizeShortfallMm.toStringAsFixed(0)} mm short)'
      : sizeCarriedByStep && demandBeforeStepMm != null
      ? 'OK settled in $settlePasses passes. The section is one grid step above '
            'the demand at the size below it: at ${(bMm - 50).toStringAsFixed(0)} '
            'mm the demand was ${demandBeforeStepMm!.toStringAsFixed(0)} mm, and '
            'at ${bMm.toStringAsFixed(0)} mm it carries itself with '
            '${requiredBAtSizeMm.toStringAsFixed(0)} mm required. A larger side '
            'lowers the second-order term and raises the minimum eccentricity, '
            'so the demand falls as the section grows: the step is the smallest '
            'one that carries itself, not a round-up.'
      : 'OK settled in $settlePasses passes';
  final double momentFactor;
  final double mxKNm;
  final double myKNm;

  /// The joint moment at each storey, bottom first, so a group covering several
  /// floors shows what each floor gives.
  ///
  /// The moments are the SPACE frame's, from `jointMomentsOf`, whose envelope
  /// carries the lateral cases. This comment said "from the plane frame" and
  /// that was wrong: the plane frame's moment is only the documented substitute
  /// used when a project has no lateral cases at all.
  final List<double> mxByStoreyKNm;

  /// The name of the case that produced this column's largest moment in each
  /// plane, as the space frame named it. Empty when the design fell back to the
  /// plane frame, which carries no case names - and the row says that instead
  /// of leaving a blank that reads as "no case governs".
  final String governingCaseX, governingCaseY;
  final List<double> myByStoreyKNm;

  /// The design moments the steel and the capacity checks are made against.
  final double mdXKNm;
  final double mdYKNm;

  /// The equivalent single-axis moments the bending check compares with the two
  /// capacities, after the biaxial beta. The strain-compatibility cross-check
  /// uses the same two.
  final double mEqXKNm;
  final double mEqYKNm;
  final double puKN;

  /// Whether the column is ever in tension. Its section is designed for
  /// compression and the type holds no smallest axial to compare, so the row
  /// says NOT COMPUTED rather than leaving the page to imply the column is
  /// always in compression. Moves no size.
  Check get uplift => columnUpliftCheck(elementId: code);

  final double lambda;

  /// Lambda against tables 6-7, 6-8 and 6-9-a: short, slender, or refused.
  final SlendernessVerdict slenderness;
  final double requiredAreaMm2;
  final double computedBMm;
  final double computedHMm;
  final double bMm;
  final double hMm;

  /// The cover the bars sit behind, mm. Carried on the row because the clear
  /// spacing between bars is a fact about this section and the row has to be
  /// able to state it: the drawing places the bars at cover + tie + half a bar
  /// inside each face, and a check that guessed the cover would judge a
  /// different section from the one the picture shows.
  final double coverMm;

  /// The perimeter the longitudinal bars are placed on, mm.
  ///
  /// The same geometry as `ColumnSectionPainter.positionsFor`: the face inset
  /// by the cover, the tie and half a bar, on all four sides. One formula, so
  /// the check and the drawing cannot disagree about where a bar is.
  double get barPerimeterMm {
    final double inset = coverMm + stirrupDiaMm + barDiaMm / 2;
    final double w = math.max(bMm - 2 * inset, 0);
    final double h = math.max(hMm - 2 * inset, 0);
    return 2 * (w + h);
  }

  /// The clear gap between neighbouring bars, mm. Negative is bars that overlap.
  double get clearBarSpacingMm {
    final double perimeter = barPerimeterMm;
    if (barCount <= 0 || perimeter <= 0) return 0;
    return perimeter / barCount - barDiaMm;
  }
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

  /// The ceiling cl 6-4-7 item ب prints for this column's place in the frame -
  /// 4 % interior, 5 % edge, 6 % corner, 8 % at a lap - as a percentage of the
  /// gross section. It is a counter beside [steelPct], not a replacement for
  /// the count: a count the 250 mm spacing forces can pass it, and the answer
  /// is a bigger section rather than fewer bars.
  final double steelClauseCeilingPct;

  /// True when the bars the clause forces put this section over that ceiling.
  bool get steelOverClauseCeiling =>
      steelPct > steelClauseCeilingPct + 1e-9;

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

  /// The column's own bars over the group's height, with no lap: what the
  /// quantity prints as the main steel, kg.
  double get mainNetKg =>
      barCount * groupHeightM * barDiaMm * barDiaMm / 162.2;

  /// The lap that [mainSteelKg] carries and [mainNetKg] does not, kg: the
  /// storey-to-storey splice, cut at the clause's lap for the bar.
  double get lapKg => mainSteelKg - mainNetKg;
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

/// DEAD CODE, kept on purpose. Nothing in `lib/` calls this: the live minimum
/// is [columnMinSteelLimbs], called from the design loop, and its two limbs are
/// what the page prints. A fix made here changes nothing on any screen - the
/// only caller is `test/engine/column_min_steel_test.dart`. Left in place with
/// this note so the next reader does not spend an afternoon on it, and so the
/// test that pins the formula keeps a name to call.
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

/// The section grid: the step every column side is rounded on, up and down.
/// One constant, because the sizing loop walks the grid and the rounding
/// that puts a size on it have to be the same step.
const double _sizeStepMm = 50;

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
    this.model,
  }) {
    // A project that does not hold the column's grades gets no design at all,
    // not a design on a default. The refusal sentence is spoken by
    // [convergeColumns] and by the screen; here the design stays empty so a
    // caller that skips the check still cannot read a number off it.
    if (config.missing.isNotEmpty) return;
    _run();
  }

  /// How many times the frame was solved to settle these sections, counting
  /// the first. One is a design nobody iterated: the page prints the count, so
  /// a number on the screen always says whether it is a settled one.
  int framePasses = 1;

  /// Whether the frame stopped moving. False is a design that hit the pass cap
  /// with a section still changing: the last pass is then not a fixed point,
  /// and the page says so instead of printing it as the answer.
  bool frameSettled = true;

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

  /// True when the bracing is not stated and the slenderness cap therefore
  /// cannot be read: no group is designed, and the screen says which answer is
  /// missing instead of printing a table built on a guessed one.
  bool get slendernessCapUnstated => config.lambdaLimit == null;

  /// The sentence that goes with [slendernessCapUnstated], with the directions
  /// the project has not answered.
  String get slendernessCapRefusal => config.bracingRefusalKey;

  /// The directions [slendernessCapRefusal] asks about.
  List<String> get slendernessCapArgs => config.bracingRefusalArgs;

  /// Why there are no groups, in one sentence, whenever there are none.
  ///
  /// The design has several ways to come back empty and each one keeps its
  /// reason in its own field: [config.missing] for a grade or the exposure
  /// section, [slendernessCapUnstated] for a direction nobody stated,
  /// [effectiveLengthRefused] for the ends, [unanalysed] for the columns the
  /// frame never reached, and [convergenceRefusal] for a loop that did not
  /// settle. A caller that read `missing` and `unanalysed` - which is what the
  /// CAD path and the screen read - saw twelve locations, zero groups, both of
  /// those empty and nothing to print, and went looking for a defect that was
  /// already named here. It happened twice in one session, for two different
  /// reasons. An empty design that names nothing is the worst shape: every
  /// reader after it circles a cause nobody wrote down.
  ///
  /// Null when there are groups. Never null when there are none.
  String? get whyEmpty => _said(whyEmptyReasons);

  /// [whyEmpty] as dictionary keys and their slots, one entry per reason.
  ///
  /// A page prints in its own language, and a sentence the engine filled in is
  /// not a key: `tr` on it finds nothing, and the page shows English in a red
  /// card on an Arabic screen - the defect the column page's own comment
  /// records at the card that printed the refusal. So the reasons travel as key
  /// plus args, and [whyEmpty] is these reasons with the slots filled: one
  /// source, so the sentence a log prints and the sentence a page prints cannot
  /// drift apart.
  ///
  /// Empty when there are groups.
  List<({String key, List<String> args})> get whyEmptyReasons {
    if (groups.isNotEmpty) return const <({String key, List<String> args})>[];
    if (config.missing.isNotEmpty) {
      return <({String key, List<String> args})>[
        for (final String m in config.missing)
          (key: 'no column is designed: $m', args: const <String>[]),
      ];
    }
    if (slendernessCapUnstated) {
      return <({String key, List<String> args})>[
        (key: slendernessCapRefusal, args: slendernessCapArgs),
      ];
    }
    if (effectiveLengthRefused) {
      return const <({String key, List<String> args})>[
        (
          key: 'no column is designed: the effective length has no H0/H to read',
          args: <String>[],
        ),
      ];
    }
    if (unanalysed.isNotEmpty) {
      return <({String key, List<String> args})>[
        (
          key: 'no column is designed: the frame did not reach {0} column(s)',
          args: <String>['${unanalysed.length}'],
        ),
        (
          key: 'the columns it did not reach: {0}',
          args: <String>[unanalysed.join(' · ')],
        ),
      ];
    }
    final String? unsettledWhy = convergenceRefusal;
    if (unsettledWhy != null) {
      return <({String key, List<String> args})>[
        (key: 'no column is designed: {0}', args: <String>[unsettledWhy]),
      ];
    }
    if (locations.isEmpty) {
      return const <({String key, List<String> args})>[
        (
          key: 'no column is designed: the model has no column to design',
          args: <String>[],
        ),
      ];
    }
    return const <({String key, List<String> args})>[
      (key: 'no column is designed, and no exit named why', args: <String>[]),
    ];
  }

  /// [whyEmptyReasons] as the keys alone, in order, for a page that translates
  /// one and counts the rest.
  List<String> get whyEmptyKeys => <String>[
        for (final ({String key, List<String> args}) r in whyEmptyReasons) r.key,
      ];

  /// The slots of [whyEmptyKeys], in the same order.
  List<String> get whyEmptyArgs => <String>[
        for (final ({String key, List<String> args}) r in whyEmptyReasons) ...r.args,
      ];

  static String? _said(List<({String key, List<String> args})> reasons) {
    if (reasons.isEmpty) return null;
    return <String>[
      for (final ({String key, List<String> args}) r in reasons)
        _fill(r.key, r.args),
    ].join('; ');
  }

  static String _fill(String key, List<String> args) {
    var out = key;
    for (var i = 0; i < args.length; i++) {
      out = out.replaceAll('{$i}', args[i]);
    }
    return out;
  }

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
        RefusalKeys.limit: kSizeMaxPasses.toDouble(),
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

  /// The building, when the caller holds it: the joints Eq [6-35] is read at.
  ///
  /// Optional, and null is a design that runs exactly as it did before the
  /// model was passed: a caller with no building keeps the end-case tables.
  /// The columns screen, the footings and the convergence loop all hold the
  /// model, and they pass it, so the ratio on the card is the frame's.
  final BuildingModel? model;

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
  /// A refusal the caller established before the design ran, with the values
  /// its sentence takes.
  ///
  /// The design's own refusals are read off what it computed. This one is for
  /// the states it never gets to compute: a frame with beam lines that have no
  /// design is a frame the solver refuses to solve, and the refusal has to
  /// name the lines rather than take the page down with a thrown state.
  String? refusalOverride;
  List<String> refusalOverrideArgs = const <String>[];

  String? get refusal {
    if (refusalOverride != null) return refusalOverride;
    if (groups.isNotEmpty) return null;
    // No groups is not "nothing to say". Every path that ends here has a named
    // reason, and a caller that reads null prints an empty table and calls it
    // done - which is how one lost line turned into every column returning
    // zero rows and every footing under them being skipped in silence.
    //
    // The reason is a **key**, never a sentence with the values already in it.
    // A sentence built here is a sentence no dictionary can hold, so the page
    // prints it in the engine's English: the columns screen had a full English
    // paragraph in a red box on an Arabic page for exactly this reason. The
    // values travel beside it, and the page puts them where its own word order
    // wants them.
    final String? seismic = config.seismicCaseRefusal;
    if (seismic != null) return seismic;
    if (config.missing.isNotEmpty) return _refusalMissingGrades;
    final EffectiveLength ho = config.effectiveLength;
    if (!ho.ok) {
      // The reason the ratio is missing, in its own words: "no H0" said
      // nothing about whether the ends were unstated or the bracing was.
      final String key = ho.refusalKey ?? kNoEffectiveLength;
      String said = key;
      for (var i = 0; i < ho.refusalArgs.length; i++) {
        said = said.replaceFirst('{$i}', ho.refusalArgs[i]);
      }
      return said;
    }
    if (unanalysed.isNotEmpty) return _refusalUnanalysed;
    if (locations.isEmpty) return _refusalNoColumns;
    return _refusalUnnamed;
  }

  /// The slots [refusal]'s key takes, in the order the key names them. Empty
  /// for the keys that carry none.
  List<String> get refusalArgs {
    if (refusalOverride != null) return refusalOverrideArgs;
    if (groups.isNotEmpty) return const <String>[];
    if (config.seismicCaseRefusal != null) return const <String>[];
    if (config.missing.isNotEmpty) {
      return <String>[config.missing.join(' and ')];
    }
    final EffectiveLength ho = config.effectiveLength;
    if (!ho.ok) return ho.refusalArgs;
    if (unanalysed.isNotEmpty) {
      return <String>['${unanalysed.length}', unanalysed.join(', ')];
    }
    return const <String>[];
  }

  /// The reasons a design with no rows gives, as dictionary keys.
  ///
  /// One sentence each, with `{0}` where a value goes: the page translates the
  /// key and places the value. The English here is the key's text, the same
  /// convention lib/l10n.dart uses.
  static const String _refusalMissingGrades =
      'the column design has no rows because the project has not entered {0}';
  static const String _refusalUnanalysed =
      'the column design has no rows because the frame analysis did not reach '
      '{0} column(s): {1}';
  static const String _refusalNoColumns =
      'the column design has no rows because the model has no columns to '
      'design';
  static const String _refusalUnnamed =
      'the column design has no rows, and the reason is not one this engine '
      'names - that is a defect, not an empty design';

  double get concreteM3 => groups.fold(0.0, (s, g) => s + g.concreteM3);
  double get steelT => groups.fold(0.0, (s, g) => s + g.steelKg) / 1000.0;
  double get maxDimMm => groups.isEmpty
      ? 0
      : groups.map((g) => math.max(g.bMm, g.hMm)).reduce(math.max);
  double get minDimUsedMm =>
      groups.isEmpty ? 0 : groups.map((g) => g.minDimMm).reduce(math.min);
  int get activeColumns => byLocation.where((l) => l.isNotEmpty).length;

  /// The largest bar the design settled on, mm. The cover is a function of the
  /// largest bar in the section, so this is the number the cover is read for
  /// after the design has run.
  /// Null when the design has no active group: a column that was refused has
  /// no bar, and 0 is a number every reader downstream passes as if it were
  /// measured - the wall's `dc`, the pad's dowel, a schedule line. The readers
  /// refuse by name instead.
  double? get largestBarDiaMm {
    final List<double> bars = <double>[
      for (final g in groups)
        if (g.active && g.barDiaMm > 0) g.barDiaMm,
    ];
    if (bars.isEmpty) return null;
    return bars.reduce(math.max);
  }
  bool get fireCoverPass => config.coverMm >= config.fireCoverRequired;

  void _run() {
    for (final loc in locations) {
      final rows = _designLocationAtBar(loc);
      byLocation.add(rows);
      groups.addAll(rows);
    }
  }

  /// Every group of this location is live and no row it prints fails. A row in
  /// `review` is not a failure: it is a number the engineer reads twice, and a
  /// bar chosen to turn a review green would be a bar chosen for nothing.
  bool _passesAt(List<ColumnGroupResult> rows, ColumnsConfig c) => rows.every(
    (g) =>
        !g.active ||
        columnChecks(g, lambdaLimit: c.lambdaLimit!).every(
          // Two rows are consequences of the choice, not evidence against it.
          // The section limit is the engineer's own number and no bar fixes it.
          // The cover row says the cover was read for another bar - which is
          // true of every candidate before the cover is re-read, so counting it
          // here would make the first bar above the cover unchosen forever.
          (r) =>
              r.verdict != CheckVerdict.fail ||
              r.id == 'max_dim' ||
              r.id == 'bar_cover',
        ),
  );

  /// The location designed at the bar its own section passes at.
  ///
  /// The bar is a design output, not an input: the engineer's own diameter is
  /// tried first, so a design that holds today at the configured bar is the
  /// same design tomorrow, and only where that bar fails does the engine look
  /// at the candidates. They are tried smallest first because the failure a
  /// bar can fix on its own is clear spacing - a bigger bar makes that worse -
  /// while capacity is the section's business, and the loop has already grown
  /// it. Nothing here re-solves the frame: the moment on a column does not
  /// change with the bar inside it.
  List<ColumnGroupResult> _designLocationAtBar(ColumnLocation loc) {
    if (!loc.active) return const [];
    final atConfigured = _designLocation(loc, config);
    if (_passesAt(atConfigured, config)) return atConfigured;
    for (final phi in kColumnBarCandidates) {
      if (phi == config.barDiaMm) continue;
      final c = config.withBarDiameter(phi);
      final rows = _designLocation(loc, c);
      if (_passesAt(rows, c)) return rows;
    }
    // No bar the engine holds passes at this location. The configured one is
    // returned, so the rows still say what fails rather than the design going
    // silent about a section that was never found.
    return atConfigured;
  }

  /// Eq [6-35] at the joint the group's column stands on, as a config that
  /// carries the ratio.
  ///
  /// The end-case tables print one alpha for the whole building. The model
  /// holds the sections and the lengths the ratio is made of, so the joint is
  /// measured instead of read off a table that never saw it. A null model, a
  /// factor stated by hand, or a joint with no beam keeps the config as it is,
  /// and the design then runs exactly as it did before this route existed.
  ///
  /// The section is the one the model holds for this group - written back by
  /// [convergeColumnDesign] on every pass - or, before the first pass has
  /// sized anything, the area the group's own axial estimate asks for. The
  /// beam depth is the model's own, or the config's when the model has not
  /// sized a beam yet, and the row says the depth was provisional.
  ({ColumnsConfig config, bool provisional, bool capGoverns}) _jointAlphaConfig(
    ColumnsConfig c,
    ColumnLocation loc,
    int group,
    double axialEstimateKN,
    double clearHeightM,
  ) {
    final BuildingModel? m = model;
    ({ColumnsConfig config, bool provisional, bool capGoverns}) unchanged() =>
        (config: c, provisional: false, capGoverns: false);
    if (m == null || c.keManual != null) return unchanged();
    double bMm;
    double hMm;
    final (double, double)? held = m.columnSectionsMm['C${loc.id}-G$group'];
    if (held != null && held.$1 > 0 && held.$2 > 0) {
      bMm = held.$1;
      hMm = held.$2;
    } else {
      final double area =
          math.max(axialEstimateKN, 0) * 1000 / c.sizingDenominator;
      final double side =
          math.max(c.minDimMm, math.sqrt(area / c.areaRatio));
      bMm = side;
      hMm = side;
    }
    // The larger of the section's two inertias. One alpha is carried to both
    // axes, and a ratio taken on the smaller one shortens the effective length
    // of the direction the joint actually restrains - the unsafe side.
    final double ic =
        math.min(bMm, hMm) * math.pow(math.max(bMm, hMm), 3).toDouble() / 12;
    final bool provisionalDepth = m.beamDepthPerLine.isEmpty;
    final List<BeamAtJoint> beams = beamsAtColumn(
      m,
      loc.xIndex,
      loc.yIndex,
      provisionalDepthMm:
          provisionalDepth && c.beamMaxDepthMm > 0 ? c.beamMaxDepthMm : null,
    );
    final double? a = alphaAtJoint(
      columnInertiaMm4: ic,
      columnHeightMm: clearHeightM * 1000,
      beams: beams,
    );
    if (a == null) {
      return (config: c, provisional: provisionalDepth, capGoverns: false);
    }
    // The group's bottom end is the joint at the bottom of its lowest storey,
    // its top end the joint at the top of its highest. The model holds one
    // beam layout for every floor, so both are the same joint and the group
    // reads one alpha at both ends; the largest of the two is kept per end, as
    // the decision says, which is that number today and stays the right one if
    // a per-floor layout arrives.
    final ColumnsConfig withAlpha = c.withJointAlpha(top: a, bottom: a);
    // Whether the page's cap is what stopped the ratio. 6-33 is <= H_o and
    // 6-34 is >= H_o, so a braced building at alpha 4 or more reads 1.000
    // whatever the joint is, and the row says the cap governs rather than
    // naming a joint number the length does not follow. The two equations are
    // repeated here for that one question, and the test pins them to the ones
    // the design ran.
    bool capped(BraceState state) {
      if (state != BraceState.braced) return false;
      final double sum = 0.7 + 0.05 * (a + a);
      final double low = 0.85 + 0.05 * a;
      return (sum < low ? sum : low) > 1.0;
    }

    return (
      config: withAlpha,
      provisional: provisionalDepth,
      capGoverns: capped(c.braceXResolved) || capped(c.braceYResolved),
    );
  }

  List<ColumnGroupResult> _designLocation(ColumnLocation loc, ColumnsConfig c) {
    if (!loc.active) return const [];
    // H0 is read below, per group: the ratio comes from the joint the group's
    // column stands on (Eq [6-35]), and the joint's stiffness is the section
    // the group is sized to - which is not known until the axial estimate of
    // every group is. One ratio per axis: a building braced in X and not in Y
    // has a shorter effective length about X than about Y, and the column is
    // sized and checked on each axis's own.
    // The cap is the table's (15/30 braced, 10/23 unbraced), and the table needs
    // the bracing answer. A factor stated by hand answers H0/H and does not
    // answer which table the column is slender against, so a location whose cap
    // cannot be read gets no design: the slenderness and the second-order
    // moment both hang off that number, and a section sized on a guessed cap is
    // a section nobody checked. Same exit as a refused H0: no groups, and the
    // screen says which answer is missing.
    if (c.lambdaLimit == null) return const [];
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
    final demandBeforeStep = List<double?>.filled(8, null);
    final List<bool> cappedByLimit = List<bool>.filled(8, false);
    // The size he typed, when it is above the limit: his number, kept as typed,
    // and flagged so the row cannot read as a design that fits the limit.
    final List<double> enteredOverMax = List<double>.filled(8, 0);
    final List<bool> nonFiniteEntered = List<bool>.filled(8, false);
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
          c.beamMaxDepthMm / 1000.0;
    }

    // Top down: the weight of the columns above feeds the group below it.
    for (var i = ng - 1; i >= 0; i--) {
      final g = i + 1;
      final j = (g - 1) * c.floorsPerGroup + 1;
      storeyLoad[i] =
          loc.reactionKN *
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

    // Eq [6-35] at the joint, one config per group: the ratio each group's
    // effective length is read from. A group whose column is bigger than the
    // one above it meets a stiffer column, a larger alpha and a longer H0 -
    // which is why the ratio is the group's and not the building's.
    final List<({ColumnsConfig config, bool provisional, bool capGoverns})>
        perGroup =
        <({ColumnsConfig config, bool provisional, bool capGoverns})>[
      for (var i = 0; i < ng; i++)
        _jointAlphaConfig(c, loc, i + 1, puBase[i], clear[i]),
    ];
    final List<EffectiveLength> hoX = <EffectiveLength>[
      for (final x in perGroup) x.config.effectiveLengthX,
    ];
    final List<EffectiveLength> hoY = <EffectiveLength>[
      for (final x in perGroup) x.config.effectiveLengthY,
    ];
    // No ratio, no design: an H0 taken from nowhere is a slenderness nobody
    // computed, and every number below - the section, the steel, the verdict -
    // is sized on it. One group with no ratio is the whole location refused,
    // as one axis with no ratio refused it before: a card that printed the
    // groups it could and dropped the one it could not would read as a column
    // the building does not have.
    for (var i = 0; i < ng; i++) {
      if (!hoX[i].ok || !hoY[i].ok) return const [];
    }

    // Guarded above: a location whose cap cannot be read returned no groups,
    // so this line is only reached with the bracing answered.
    final double lambdaLimit = c.lambdaLimit!;
    final an = List<double>.filled(8, 0);
    final ao = List<double>.filled(8, 0);
    final ap = List<double>.filled(8, 0);
    final aq = List<double>.filled(8, 0);
    final zReq = List<double>.filled(8, 0);
    final iterated = List<bool>.filled(8, false);
    final carried = List<bool>.filled(8, false);
    final steps = List<int>.filled(8, 0);
    final fromAbove = List<bool>.filled(8, false);

    // The second-order moment about one axis, from that axis's own effective
    // length. The slenderness is read against the side the moment bends about:
    // lamX/b for the b axis, lamY/h for the h axis.
    double secondOrder(double lam, double side) =>
        lam / side > lambdaLimit ? lam * lam / (2000 * side) : 0.0;

    (double, double) sizeFrom(
      double t,
      double factor,
      double b0,
      double h0,
      double ex,
      double ey,
      double lamX,
      double lamY,
    ) {
      final pd = math.max(
        t * factor,
        t *
            (1 +
                6 *
                    math.max(
                      0,
                      ex + secondOrder(lamX, b0) - minEccentricityMm(b0),
                    ) /
                    b0 +
                6 *
                    math.max(
                      0,
                      ey + secondOrder(lamY, h0) - minEccentricityMm(h0),
                    ) /
                    h0),
      );
      final b = math.max(
        c.minDimMm,
        _ceilTo(math.sqrt(pd * 1000 / c.sizingDenominator / c.areaRatio), _sizeStepMm),
      );
      final h = math.max(c.minDimMm, _ceilTo(b * c.areaRatio, _sizeStepMm));
      return (b, h);
    }

    for (var i = 0; i < ng; i++) {
      final factor = c.momentFactor(loc.type);
      const double share = 1.0;
      final t = puBase[i];
      final lamX = hoX[i].ratio! * clear[i] * 1000;
      final lamY = hoY[i].ratio! * clear[i] * 1000;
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
        final s = sizeFrom(t, factor, b, h, ex, ey, lamX, lamY);
        final nb = math.min(
          c.maxDimMm,
          math.max(c.minDimMm, _floorTo((b + s.$1) / 2, _sizeStepMm)),
        );
        final nh = math.min(
          c.maxDimMm,
          math.max(c.minDimMm, _floorTo((h + s.$2) / 2, _sizeStepMm)),
        );
        n++;
        if (nb == b && nh == h) break;
        b = nb;
        h = nh;
      }
      // The mean of a size and the size one grid step above it floors back to
      // the same size, so the damped step can rest one step under its own
      // demand. That gap is closed here, once, by walking the grid up until
      // the section meets its own demand. It is taken, not iterated: a mean
      // step through it would put the loop back into the oscillation this
      // replaced.
      //
      // One grid step at a time, not a jump to what the demand asks for at the
      // resting size. A larger side takes the second-order term down and lifts
      // the minimum eccentricity, so the demand FALLS as the section grows: the
      // size the demand asks for at 550 mm can be 650 mm while 600 mm already
      // carries its own demand. Jumping to it built the 650 and left 50 mm of
      // concrete and steel with no demand behind them - the section is the
      // smallest grid size that carries itself, and that is what the row
      // publishes.
      var up = sizeFrom(t, factor, b, h, ex, ey, lamX, lamY);
      // The demand at the size the last step left, kept so the row can say why
      // the section is one grid step above what it publishes: a larger side
      // takes the second-order term down and lifts the minimum eccentricity, so
      // the demand FALLS as the section grows and the demand at 600 can be 650.
      double? demandBeforeStepMm;
      while ((up.$1 > b + 1e-9 || up.$2 > h + 1e-9) && n < 44) {
        // The engineer's limit is a decision, not a suggestion: the step stops
        // at it and the row says the design stopped there. Growing past it in
        // silence is a column somebody builds where it does not belong.
        if (b >= c.maxDimMm - 1e-9 || h >= c.maxDimMm - 1e-9) break;
        demandBeforeStepMm = up.$1 > up.$2 ? up.$1 : up.$2;
        b = math.min(c.maxDimMm, b + _sizeStepMm);
        h = math.min(c.maxDimMm, h + _sizeStepMm);
        tookCarryStep = true;
        n++;
        up = sizeFrom(t, factor, b, h, ex, ey, lamX, lamY);
      }
      sizeSettledBy[i] = up.$1 <= b + 1e-9 && up.$2 <= h + 1e-9;
      cappedByLimit[i] = (b >= c.maxDimMm - 1e-9 || h >= c.maxDimMm - 1e-9) &&
          (up.$1 > b + 1e-9 || up.$2 > h + 1e-9);
      sizeShortfallBMm[i] = up.$1 > b + 1e-9 ? up.$1 - b : 0.0;
      sizeShortfallHMm[i] = up.$2 > h + 1e-9 ? up.$2 - h : 0.0;
      an[i] = b;
      ao[i] = h;
      steps[i] = n;
      iterated[i] = b != b0 || h != h0;
      carried[i] = tookCarryStep;
      demandBeforeStep[i] = demandBeforeStepMm;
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
        const double share = 1.0;
        final exi = share * loc.mxKNm * 1000 / t;
        final eyi = share * loc.myKNm * 1000 / t;
        final lamX = hoX[i].ratio! * clear[i] * 1000;
        final lamY = hoY[i].ratio! * clear[i] * 1000;
        var up = sizeFrom(t, factor, ap[i], aq[i], exi, eyi, lamX, lamY);
        var guard = 0;
        // The same grid walk as the sizing loop, on the corrected load: one
        // step at a time, so the section is the smallest that carries its own
        // corrected demand and not the size that demand named at a smaller
        // side. The steps taken here are the row's steps: a section grown on
        // its own self weight was grown by this loop, and a row that reported
        // the first loop's count reported a size it had already left.
        while ((up.$1 > ap[i] + 1e-9 || up.$2 > aq[i] + 1e-9) && guard < 40) {
          // The engineer's limit holds here too. This loop grows the section on
          // its own corrected self weight, and it grew past the limit the
          // sizing loop had just stopped at - the row printed 1150 for a column
          // the card capped at 900.
          if (ap[i] >= c.maxDimMm - 1e-9 || aq[i] >= c.maxDimMm - 1e-9) {
            cappedByLimit[i] = true;
            break;
          }
          ap[i] = math.min(c.maxDimMm, ap[i] + _sizeStepMm);
          aq[i] = math.min(c.maxDimMm, aq[i] + _sizeStepMm);
          moved = true;
          carried[i] = true;
          steps[i] = steps[i] + 1;
          guard++;
          up = sizeFrom(t, factor, ap[i], aq[i], exi, eyi, lamX, lamY);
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
      // A NaN is not a number and not a zero: `b > 0` is false for it, so it
      // used to be dropped and the engine's own size published as if he had
      // typed nothing. It is recorded here and the row refuses it by name.
      if (b != null && !b.isFinite) nonFiniteEntered[i] = true;
      if (h != null && !h.isFinite) nonFiniteEntered[i] = true;
      if (b != null && b.isFinite && b > 0) ap[i] = b;
      if (h != null && h.isFinite && h > 0) aq[i] = h;
      if (p != null && p > 0) pu[i] = p;
      // A section held by the loop replaces the computed one: the column is
      // built at the held size, so every check on this row is made at it.
      final held = heldMm[code];
      if (held != null && held > 0) {
        ap[i] = held.toDouble();
        aq[i] = held.toDouble();
      }
      // His number is not the engine's to change, and it is not the engine's to
      // wave through either. A section above the limit the card carries is used
      // as typed, checked at that size, and flagged: the sizing loops stop at
      // the limit on their own, so a row above it came from here and nowhere
      // else.
      final entered = math.max(ap[i], aq[i]);
      if (entered > c.maxDimMm + 1e-9) enteredOverMax[i] = entered;
    }

    // The size the engine publishes is the size the row is built at. `an`/`ao`
    // are the sizing loop's resting size, and the stacking rule, the self-weight
    // settle and an override can all move the row above it: a card that printed
    // the resting size beside the section actually adopted showed a demand the
    // section it described did not have - computed 600, built 650.
    for (var i = 0; i < ng; i++) {
      an[i] = ap[i];
      ao[i] = aq[i];
    }

    final rows = <ColumnGroupResult>[];
    final barArea = math.pi * c.barDiaMm * c.barDiaMm / 4;
    final cb = c.blockFactor * c.balancedRatio;

    for (var i = 0; i < ng; i++) {
      final factor = c.momentFactor(loc.type);
      const double share = 1.0;
      final b = ap[i];
      final h = aq[i];
      final area = b * h;
      final lamMmX = hoX[i].ratio! * clear[i] * 1000;
      final lamMmY = hoY[i].ratio! * clear[i] * 1000;
      final lambdaX = lamMmX / b;
      final lambdaY = lamMmY / h;
      // The row's own slenderness is the governing one of the two, and each
      // axis carries its own second-order moment.
      final lambda = lambdaX > lambdaY ? lambdaX : lambdaY;
      final slender = lambda > lambdaLimit;
      final secondX =
          lambdaX > lambdaLimit ? lamMmX * lamMmX / (2000 * b) : 0.0;
      final secondY =
          lambdaY > lambdaLimit ? lamMmY * lamMmY / (2000 * h) : 0.0;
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
      // cl 6-4-7 item و, p.6-55: a side over 300 mm may not be detailed with
      // corner bars alone, and the intermediate bars sit no more than 250 mm
      // apart. The count the area asked for is a floor, not the answer - a
      // 600 x 600 column with four corner bars is a section the clause forbids
      // whatever its area says, and the design would have drawn it.
      final ({int bars, double spacingMm, bool cornerOnly}) clauseLayout =
          columnLongitudinalLayout(bMm: b, hMm: h);
      final bx = math.max(math.max(bv, bw), clauseLayout.bars);
      // The bars the axial needs above the bending steel go on top of it, in
      // proportion to what each pair of faces already carries, so the bending
      // steel a face was given for its own moment is never taken away from it.
      final extra = (bx - bv) ~/ 2;
      final shareH = bt + bu == 0
          ? extra ~/ 2
          : (extra * bt / (bt + bu)).round();
      final barsH0 = bt + shareH;
      final barsB0 = bu + extra - shareH;
      // Each face carries at least the bars the clause puts on its own side,
      // and the total is what those faces add up to: the corner bars are
      // counted once, in both faces.
      final int barsH = math.max(barsH0, barsAlongFace(h));
      final int barsB = math.max(barsB0, barsAlongFace(b));
      final int bxFinal = math.max(bx, 2 * barsH + 2 * barsB - 4);
      final asProv = bxFinal * barArea;
      final steelPct = asProv / area * 100;
      final pCap =
          (c.k1 * c.fcu! * (area - asProv) + c.k2 * c.fy! * asProv) / 1000;
      final axialUtil = pd / pCap;
      // Tables 6-7, 6-8 and 6-9-a, p.6-43. The larger of e/t on the two axes
      // governs, and Pu,applied/Pu is the applied axial over the section's
      // resistance, not the magnified one.
      final slenderVerdict = slendernessVerdict(
        lambda: lambda,
        // Guarded above, like the cap: an unstated bracing never reaches here.
        braced: c.isBraced!,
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
        lamMmX,
        lamMmY,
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
      // A bar is spliced at every floor it passes, not once over the group: the
      // column is cast storey by storey and the splice sits at the slab level,
      // which is a construction joint. The clause fixes the lap's LENGTH (cl
      // 4-2-5-4), not how many a bar carries. His sheet adds 0.6 m a bar a
      // floor; the length here is the clause's, from this bar's phi and this
      // building's f_cu.
      final double lapPerBarM = columnLapPerBarM(
        barDiaMm: c.barDiaMm,
        fy: c.fy!,
        fcu: c.fcu!,
      );
      final mainKg =
          bxFinal *
          (height[i] + storeys * lapPerBarM) *
          c.barDiaMm *
          c.barDiaMm /
          162.2;
      final stirrupKg = tie.totalKg;

      final strain = _strainCheck['${loc.id}|${i + 1}'];
      rows.add(
        ColumnGroupResult(
          keMarkTemplate: c.keMarkTemplate,
          keMarkArgs: c.keMarkArgs,
          alphaTop: perGroup[i].config.alphaTopUsed,
          alphaBottom: perGroup[i].config.alphaBottomUsed,
          alphaFromFrame: perGroup[i].config.alphaFromFrame,
          alphaBeamDepthProvisional: perGroup[i].provisional,
          alphaCapGoverns: perGroup[i].capGoverns,
          keUsed: hoX[i].ratio,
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
          demandBeforeStepMm: demandBeforeStep[i],
        cappedByMaxDimMm: cappedByLimit[i],
        enteredOverMaxMm: enteredOverMax[i],
        nonFiniteEntered: nonFiniteEntered[i],
        limitDimMm: c.maxDimMm,
        coverBarSettled: c.barDiaMm <= c.coverBarMm + 1e-9,
          sizeShortfallMm: math.max(
            sizeShortfallBMm[i],
            sizeShortfallHMm[i],
          ),
          settlePasses: passes,
          momentFactor: factor,
          mxKNm: loc.mxKNm,
          mxByStoreyKNm: loc.mxByStoreyKNm,
          myByStoreyKNm: loc.myByStoreyKNm,
          governingCaseX: loc.governingCaseX,
          governingCaseY: loc.governingCaseY,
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
          coverMm: c.coverMm,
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
          barCount: bxFinal,
          barsPerFaceB: barsB,
          barsPerFaceH: barsH,
          steelPct: steelPct,
          steelClauseCeilingPct:
              maxLongitudinalRatio(columnPositionOfType(loc.type)) * 100,
          steelMaxPct: c.muMaxFor(loc.type) * 100,
          steelOverMax: steelPct > c.muMaxFor(loc.type) * 100 + 1e-9,
          pCapKN: pCap,
          pdKN: pd,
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

/// The section each column stands on, per storey, in the shape
/// [BuildingModel.columnSectionsMm] carries: `C8#1`, and the plain `C8` for a
/// reader that has no storey in hand.
///
/// The design knows the section of every column at every storey; the frame read
/// the model's single side instead, because nothing wrote this map. One
/// function writes it, so the frame, the drawing and the page read one answer.
Map<String, (double, double)> columnSectionsOf(
  ColumnsDesign design, {
  int floorsPerGroup = 3,
}) {
  final out = <String, (double, double)>{};
  for (final ColumnGroupResult g in design.groups) {
    if (!g.active || g.bMm <= 0 || g.hMm <= 0) continue;
    final int dash = g.code.indexOf('-G');
    if (dash <= 0) continue;
    final String column = g.code.substring(0, dash);
    final int band = int.tryParse(g.code.substring(dash + 2)) ?? g.group + 1;
    final int first = (band - 1) * floorsPerGroup + 1;
    for (var storey = first; storey < first + floorsPerGroup; storey++) {
      out['$column#$storey'] = (g.bMm, g.hMm);
    }
    out[column] = (g.bMm, g.hMm);
    // The band key as well: `columnSectionKey` is what the plane frame looks a
    // section up by and what the design reads its held section by, and it says
    // `C3-G2` where this map used to say only `C3#4`. Two formats for one
    // section is how a lookup misses in silence: the plane frame solved every
    // column on the model's single side, and the design's held-section read
    // never found a section at all.
    out[columnSectionKey(column, first, floorsPerGroup)] = (g.bMm, g.hMm);
  }
  return out;
}

/// The design a building settles on: the sections the columns come out at,
/// handed back to the frame that designed them, until they stop moving.
///
/// The frame is solved on the sections; the sections are the design of the
/// moments that solve produced. One pass designs a building whose columns are
/// all the model's single side, and on the reference building that pass differs
/// from the settled design in six of twelve columns. The design therefore runs
/// until the sections stop changing, and [passes] and [settled] say how that
/// went - a reader looking at a number has to know whether it is a fixed point
/// or a design that was still moving when the passes ran out.
class ColumnConvergence {
  const ColumnConvergence({
    required this.design,
    required this.model,
    required this.sections,
    required this.passes,
    required this.settled,
    required this.maxPasses,
    required this.lateralCaseCount,
    this.lateralReason,
  });

  /// The design at the last pass run.
  final ColumnsDesign design;

  /// The model the last pass was solved on: it carries the sections, so every
  /// reader after this one - the footing, the drawing, the page - reads the
  /// same ones.
  final BuildingModel model;

  final Map<String, (double, double)> sections;

  /// How many passes ran, counting the first.
  final int passes;

  /// Whether the sections stopped moving. False is a design that hit the cap
  /// with a section still changing, and it says so rather than calling the last
  /// pass the answer.
  final bool settled;

  final int maxPasses;

  /// The lateral cases the loop ran on. Zero is a design that settled on
  /// gravity: it converges, and it is not a lateral design.
  final int lateralCaseCount;

  /// Why there was no lateral case, when there was none.
  final String? lateralReason;

  /// The sentence the page prints.
  ///
  /// 'Settled' is a word that reassures, so it may not be printed over a design
  /// that never saw a lateral case: a building whose seismic run stopped - a
  /// 64 m building stops at 8-b-2 p.156, where the code formula for the period
  /// ends - converges on gravity in two passes and looks finished.
  String get verdict {
    if (lateralCaseCount == 0) {
      return 'settled on gravity alone: no lateral case reached this design, '
          'so these sections are not a lateral design'
          '${lateralReason == null ? '' : ' - $lateralReason'}';
    }
    return settled
        ? 'the design settled at pass $passes'
        : '$maxPasses passes and the sections were still moving: the last pass '
            'is not a fixed point';
  }
}

/// The column design, run until the frame stops moving.
///
/// This is the door the app uses. [modelColumnDesign] runs one pass and returns
/// the sections that pass reached, which are the sections of a building the
/// frame was never solved on: on the reference building that is 11 of 24 groups
/// at a different size, and 10 of 12 footings sized on them. The settled design
/// carries its own count and verdict, so a page can say whether the number it
/// shows is a fixed point.
/// How many times the whole column design has been run in this process.
///
/// A reading runs it more than once - the cover loop runs it again for the bar
/// it settled on, and the footing set used to run it a third time on the same
/// model - and a count is the only guard for that which cannot pass on a fast
/// machine. Reset by a test, never by the app.
int columnDesignRuns = 0;

ColumnsDesign modelColumnDesignSettled(
  BuildingModel model,
  List<LateralCase> lateralCases,
  ColumnsConfig config, {
  int maxPasses = kSizeMaxPasses,
  Map<String, double> overrides = const <String, double>{},
  String? lateralReason,
  Map<String, LineFrameResult>? frameCache,
}) {
  columnDesignRuns++;
  // A model whose beam lines carry no design has no frame: the solver refuses
  // to solve a frame made of the columns alone, because its reactions are not
  // the building's. That refusal used to be a thrown state, which is a page
  // that dies while it is being built. It is returned here instead, naming the
  // lines, so the screen prints it the way it prints every other refusal.
  final List<String> undesigned = <String>[
    for (final BeamLine l in model.beamLines)
      if (!model.beamDepthPerLine.containsKey(l.name)) l.name,
  ];
  final ColumnConvergence conv;
  try {
    conv = convergeColumnDesign(
      model,
      lateralCases,
      config: config,
      maxPasses: maxPasses,
      overrides: overrides,
      lateralReason: lateralReason,
      frameCache: frameCache,
    );
  } on StateError catch (e) {
    // The frame solver refuses a frame whose beam lines carry no design: the
    // frame would be the columns alone, and its reactions are not the
    // building's. It refuses by throwing, and a throw here is a page that dies
    // while it is being built. The refusal is returned as a refusal instead,
    // naming the lines, and the screen prints it the way it prints every other
    // one. Only this one state is caught: any other state error is a defect and
    // keeps travelling.
    if (undesigned.isEmpty) rethrow;
    return ColumnsDesign(config, const <ColumnLocation>[])
      ..refusalOverride = 'the beam lines are not designed yet'
      ..refusalOverrideArgs = <String>[undesigned.join(' · ')];
  }
  conv.design
    ..framePasses = conv.passes
    ..frameSettled = conv.settled;
  return conv.design;
}

/// [model] designed on its own sections until they stop moving.
///
/// Eight, not six, and the number is measured: on a ten-storey building the
/// sections stop changing at pass 6, and a loop that stops at six never runs
/// the pass that would have seen it - so the design was reported as still
/// moving. Nothing oscillated: of 48 groups over twelve passes, none went up
/// and then down and up again, two made a single bounce, and the rest only
/// moved one way.
const int kSizeMaxPasses = 8;

/// The sections, keyed the way the plane frame looks them up: `C3-G2` to the
/// column's side in millimetres.
///
/// The plane frame reads `columnSideMmByCode` and falls back to the model's one
/// uniform side when the map is absent or the key misses. Passing null here -
/// which is what this loop did - solved every column of every pass on that one
/// side, so the frame the design settled against was a frame that never saw a
/// settled section.
Map<String, int> _sideMmOf(Map<String, (double, double)> sections) {
  final out = <String, int>{};
  for (final MapEntry<String, (double, double)> e in sections.entries) {
    if (!e.key.contains('-G')) continue;
    final int mm = e.value.$1.round();
    if (mm > 0) out[e.key] = mm;
  }
  return out;
}

ColumnConvergence convergeColumnDesign(
  BuildingModel model,
  List<LateralCase> lateralCases, {
  required ColumnsConfig config,
  int maxPasses = kSizeMaxPasses,
  Map<String, double> overrides = const {},
  String? lateralReason,
  Map<String, LineFrameResult>? frameCache,
}) {
  var current = model;
  var sections = model.columnSectionsMm;
  // One cache for every pass of this one call. The key carries the section map,
  // the floors-per-group, the stiffness and the line's loads, so a line that
  // did not move between two passes is not solved again - and a line that did
  // move cannot hit it. It is never handed out of this function.
  final cache = frameCache ?? <String, LineFrameResult>{};
  // The first pass has no settled sections to solve on: the model carries none
  // yet, and a map with a gap in it is refused by the space frame rather than
  // guessed. From the second pass on, the frame is solved on the sections the
  // pass before it produced.
  var design = modelColumnDesign(
    current,
    lateralCases,
    config,
    overrides,
    null,
    cache,
  );
  for (var pass = 1; pass < maxPasses; pass++) {
    final next = columnSectionsOf(design, floorsPerGroup: config.floorsPerGroup);
    if (next.isEmpty) {
      // A design with no groups has no sections to hand back: the pass count
      // is the answer and the refusal is on the design.
      return ColumnConvergence(
        design: design,
        model: current,
        sections: sections,
        passes: pass,
        settled: true,
        maxPasses: maxPasses,
        lateralCaseCount: lateralCases.length,
        lateralReason: lateralReason,
      );
    }
    final changed = next.keys.any((String k) => sections[k] != next[k]);
    sections = next;
    if (!changed) {
      return ColumnConvergence(
        design: design,
        model: current,
        sections: sections,
        passes: pass,
        settled: true,
        maxPasses: maxPasses,
        lateralCaseCount: lateralCases.length,
        lateralReason: lateralReason,
      );
    }
    current = current.copyWith(columnSectionsMm: sections);
    design = modelColumnDesign(
      current,
      lateralCases,
      config,
      overrides,
      _sideMmOf(sections),
      cache,
    );
  }
  final next = columnSectionsOf(design, floorsPerGroup: config.floorsPerGroup);
  final changed = next.keys.any((String k) => sections[k] != next[k]);
  return ColumnConvergence(
    design: design,
    model: current.copyWith(columnSectionsMm: next.isEmpty ? sections : next),
    sections: next.isEmpty ? sections : next,
    passes: maxPasses,
    settled: !changed,
    maxPasses: maxPasses,
    lateralCaseCount: lateralCases.length,
    lateralReason: lateralReason,
  );
}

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
    this.engineSections = const <String, (double, double)>{},
  });

  final ColumnsDesign design;

  /// The section the engine's own design settles on for each column, by code.
  ///
  /// A section entered by hand is checked against the loads of a design that
  /// has a section of its own, and a failing row that says only "8.49 against
  /// 6.00" leaves the reader to work out what would pass. This is that answer,
  /// read from the same model and the same forces: the section the design
  /// itself comes to on this load.
  final Map<String, (double, double)> engineSections;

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

  /// The worst verdict any row of this section carries.
  ///
  /// A section is not judged by a count of green rows: one failing row is a
  /// section that does not hold, and a page that prints the rows and leaves the
  /// sum to the reader is a page where a red row can sit under a heading that
  /// says the section was checked. A refused section is not a pass either - it
  /// has no rows, and no rows is the state that says nothing was compared.
  CheckVerdict get verdict {
    if (!buildable) return CheckVerdict.notComputed;
    CheckVerdict worst = CheckVerdict.pass;
    for (final ColumnGroupResult g in groups) {
      if (!g.active) continue;
      for (final ColumnCheck r
          in columnChecks(
            g,
            lambdaLimit: design.config.lambdaLimit!,
            engineSection: engineSections[g.code],
          )) {
        switch (r.verdict) {
          case CheckVerdict.fail:
            return CheckVerdict.fail;
          case CheckVerdict.review:
            if (worst == CheckVerdict.pass) worst = CheckVerdict.review;
          case CheckVerdict.notComputed:
            if (worst == CheckVerdict.pass) worst = CheckVerdict.notComputed;
          case CheckVerdict.notChecked:
          case CheckVerdict.silent:
          case CheckVerdict.notApplicable:
          case CheckVerdict.pass:
            break;
        }
      }
    }
    return worst;
  }

  /// The rows that are not a pass, so the page can name them instead of
  /// saying "see the rows".
  List<
          ({
            String group,
            String id,
            String name,
            CheckVerdict verdict,
            double ratio,
            double? value,
            double? limit,
            String unit
          })>
      get rowsNotPassing {
    final List<
            ({
              String group,
              String id,
              String name,
              CheckVerdict verdict,
              double ratio,
              double? value,
              double? limit,
              String unit
            })>
        out = <
            ({
              String group,
              String id,
              String name,
              CheckVerdict verdict,
              double ratio,
              double? value,
              double? limit,
              String unit
            })>[];
    for (final ColumnGroupResult g in groups) {
      if (!g.active) continue;
      for (final ColumnCheck r
          in columnChecks(
            g,
            lambdaLimit: design.config.lambdaLimit!,
            engineSection: engineSections[g.code],
          )) {
        if (r.verdict == CheckVerdict.pass) continue;
        final double? v = r.value;
        final double? l = r.limit;
        out.add((
          group: g.code,
          id: r.id,
          // The row's name in the page's language comes from the dictionary by
          // its English name; the id is a key, not a word.
          name: r.nameEn,
          verdict: r.verdict,
          ratio: v == null || l == null || l == 0 ? 0 : v / l,
          // The row's own two numbers, so the card prints 8.49 % against 6.00 %
          // and not a bare 1.41: a row named "the ceiling of the longitudinal
          // steel ratio" printing 1.41 reads as one and a half per cent.
          value: v,
          limit: l,
          unit: r.unit,
        ));
      }
    }
    return out;
  }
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
  required ColumnsConfig config,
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
  final Map<String, (double, double)> engineSections =
      <String, (double, double)>{};
  for (final ColumnGroupResult g in plain.groups) {
    if (!g.active) continue;
    overrides['${g.code}:b'] = bMm;
    overrides['${g.code}:h'] = hMm;
    engineSections[g.code] = (g.bMm, g.hMm);
  }
  return SectionCheck(
    design: designWith(overrides),
    engineSections: engineSections,
  );
}

/// The columns of his workbook, copied cell by cell - a **reference for
/// comparison and for tests, not a design from the analysis**.
///
/// Every number below is a frozen spreadsheet cell (`sourceCells` names which),
/// so a column built here carries the forces of the sheet's building, not of the
/// project open in front of the engineer. It is reachable from the screen's
/// section mode through [checkSection], which is the one place that has to be
/// decided: a section entered by hand is checked against these forces today.
ColumnsDesign workbookReferenceDesign(
  ColumnsConfig config, [
  Map<String, double> overrides = const {},
]) =>
    ColumnsDesign(config, [
      ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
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
        xIndex: 0,
        yIndex: 1,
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
        xIndex: 0,
        yIndex: 2,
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
        xIndex: 1,
        yIndex: 0,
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
        xIndex: 1,
        yIndex: 1,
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
        xIndex: 1,
        yIndex: 2,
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
        xIndex: 2,
        yIndex: 0,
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
        xIndex: 2,
        yIndex: 1,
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
        xIndex: 2,
        yIndex: 2,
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
        xIndex: 3,
        yIndex: 0,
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
        xIndex: 3,
        yIndex: 1,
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
        xIndex: 3,
        yIndex: 2,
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
ColumnsDesign modelColumnDesign(
  BuildingModel model,
  // The lateral cases the space frame is to be solved with: wind in each
  // direction, and seismic where the project is seismic. Required, not an
  // empty default: a caller that forgets them designs every column on gravity
  // and the design looks complete, so the compiler asks instead of the reader.
  List<LateralCase> lateralCases,
  ColumnsConfig config, [
  Map<String, double> overrides = const {},
  Map<String, int>? columnSideMmByCode,
  Map<String, LineFrameResult>? frameCache,
  Map<String, int> heldMm = const {},
  Map<String, LineFrameResult>? analysis,
  JointMoments? jointMoments,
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
        stiffness: config.stiffness,
        baseMomentDesigned: config.baseMomentDesigned ?? false,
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

  // The joint's moments, written once. [jointMoments] is the record as an
  // input: passed in, it is the analysis the design runs on and nothing is
  // solved here, which is how the column, the beam, the joint check and the
  // footing read one number instead of four. Left null, the record is built
  // from the space frame - the same one place, not a second division.
  //
  // A record that carries a refusal is not an empty design: the design keeps
  // the plane frame's moment only when the project has no lateral cases to give
  // the space frame, which is the documented fallback, and refuses when the
  // refusal is anything else.
  final JointMoments joints = jointMoments ??
      jointMomentsOf(
        model,
        fcuMpa: config.fcu,
        lateralCases: lateralCases,
        columnSideMmByCode: columnSideMmByCode,
        floorsPerGroup: config.floorsPerGroup,
        stiffness: config.stiffness,
        baseMomentDesigned: config.baseMomentDesigned ?? false,
        fcuForBeams: config.fcu,
        fyForBeams: config.fy,
      );
  final bool useJoints = joints.ok;

  final locations = <ColumnLocation>[];
  final unanalysed = <String>[];

  /// The beam design on one band's line, or null when the beam has none.
  (BeamLine, BeamLineDesign)? lineDesign(BeamLine line) {
    final d = designBeamLineWithLoads(
      model,
      line,
      fcu: config.fcu,
      fy: config.fy,
    );
    return d == null ? null : (line, d);
  }

  for (var k = 0; k < model.columns.length; k++) {
    final c = model.columns[k];
    // The case that governs this column, from the envelope's own names. Empty
    // when the design fell back to the plane frame, which has no case names.
    var xGoverning = -1.0;
    var yGoverning = -1.0;
    var xCase = '';
    var yCase = '';
    final type = c.isCorner ? 3 : (c.isEdge ? 2 : 1);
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
    if (useJoints) {
      // Every storey the column stands on, or the column is refused: a storey
      // the envelope did not reach is a storey designed on a zero, which is
      // the number this whole chain exists to keep out.
      final xs = <double>[];
      final ys = <double>[];
      var reached = true;
      for (var s = 1; s <= columnFloors; s++) {
        // The envelope's storey numbers are the building's: a column that
        // starts at the third floor has no moments at 1 and 2.
        final m = joints.at(c.id, c.fromFloor - 1 + s);
        if (m == null) {
          reached = false;
          break;
        }
        xs.add(m.mxKNm.abs());
        ys.add(m.myKNm.abs());
        // The case that produced the largest moment in each plane, carried out
        // with the moment. The envelope names it and nothing read it: a column
        // designed by the seismic case printed no such thing on its row.
        if (m.mxKNm.abs() >= xGoverning) {
          xGoverning = m.mxKNm.abs();
          xCase = m.caseX;
        }
        if (m.myKNm.abs() >= yGoverning) {
          yGoverning = m.myKNm.abs();
          yCase = m.caseY;
        }
      }
      if (!reached) {
        unanalysed.add('C${c.id}');
        continue;
      }
      xMoments = xs;
      yMoments = ys;
    }
    final mx = xMoments.reduce((a, b) => a > b ? a : b);
    final my = yMoments.reduce((a, b) => a > b ? a : b);
    locations.add(
      ColumnLocation(
        id: k + 1,
        xIndex: c.i,
        yIndex: c.j,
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
        governingCaseX: xCase,
        governingCaseY: yCase,
        floors: columnFloors,
        fromFloor: c.fromFloor,
        sourceCells:
            'model: ${c.id} tributary ${c.tributaryM2.toStringAsFixed(2)} m2, '
            'joint moment shared by the plane frame, '
            '$columnFloors of ${model.floors} floors',
      ),
    );
  }
  return ColumnsDesign(
    config,
    locations,
    overrides: overrides,
    heldMm: heldMm,
    unanalysed: unanalysed,
    model: model,
  );
}

/// The largest support reaction any load pattern can put on each support of one
/// beam line, at the line's design load.
///
/// A column carries the maximum that can arrive at it, and that maximum is not
/// the all-spans-loaded case: a support reaction is the sum of what the spans
/// either side of it deliver, and an empty span next to a loaded one hands more
/// to the support than a uniformly loaded line does. So this is an envelope over
/// the patterns, and it sits about 1.2 to 1.25 times the fully loaded reaction
/// on an interior support - by design, because the spans are continuous and not
/// simply supported. A number near 1.2 here is not a double count.
///
/// The envelope is exact, and it is read off the influence of each span rather
/// than by enumerating the patterns. A support reaction is linear in the load,
/// so the largest it can reach is the sum of the positive influences of every
/// span, and the largest of the other sign is the sum of the negative ones. One
/// solve per span, and no pattern left out.
///
/// It was enumerated, up to eight spans: `1 << (n > 8 ? 8 : n)` with every span
/// past the seventh reading the seventh's bit, so on a line of nine or more
/// spans the pattern "this span loaded, the next one empty" was never solved.
/// Measured against a full enumeration, the envelope was 10.97 % short at the
/// ninth support of a nine-span line and 16.53 % short at the tenth of a
/// twelve-span one - a column designed on less than the line delivers to it.
List<double> reactionEnvelope(BeamLine line, double wKnm) {
  final n = line.beams.length;
  if (n == 0) return const [0.0];
  final up = List<double>.filled(n + 1, 0);
  final down = List<double>.filled(n + 1, 0);
  for (var j = 0; j < n; j++) {
    final spans = <BeamSpan>[
      for (var i = 0; i < n; i++)
        BeamSpan(lengthM: line.beams[i].spanM, wKnm: i == j ? 1.0 : 0.0),
    ];
    final r = ContinuousBeam(spans).solve().reactions;
    for (var i = 0; i <= n; i++) {
      final v = r[i] * wKnm;
      if (v > 0) {
        up[i] += v;
      } else {
        down[i] -= v;
      }
    }
  }
  return <double>[for (var i = 0; i <= n; i++) math.max(up[i], down[i])];
}
