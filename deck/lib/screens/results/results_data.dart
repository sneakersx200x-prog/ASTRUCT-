// The results board's numbers: six quantity cards and ten families, each one
// either a figure the engine produced for the open project or the input that
// figure is waiting for.
//
// Nothing here invents a number. The chain is the app's own: the project's
// grid becomes a building, the building is designed by the column, footing and
// schedule engines, those designs become the bill of quantities, and the bill's
// concrete total becomes the material takeoff. A card whose link in that chain
// did not answer prints «مش محسوب» and names the link, which is what the old
// page could not do: it printed `Sample` - 275 m3, 25.6 t, 4186 bags - and a
// reader had no way to tell a sample from his own building.
import '../../data/models.dart' show fmtNum;
import '../../engine/design/column/column_engine.dart';
import '../../engine/design/beam/beam_crack.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/results/footing_seismic.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/results/checks_for_model.dart';
import '../../engine/results/check.dart';
import '../../engine/results/bill_blockers.dart';
import '../../engine/results/project_reading.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/quantities/project_materials.dart';
import '../../engine/design/quantities/concrete_rows.dart';
import '../../engine/design/quantities/quantity_board.dart';
import '../../engine/design/slab/slab_panels_for_model.dart';
import '../../engine/design/slab/slab_ribbed_for_model.dart';
import '../../engine/design/slab/ribbed_slab.dart' show RibbedSpanCheck;
import '../../engine/design/frame/frame_joints_result.dart';
import '../../engine/design/schedule/schedule_engine.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/geotech_project.dart';
import '../../engine/input/project/project_inputs.dart';
import 'package:astruct/l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../widgets/gap_name.dart';

/// One of the six cards at the top of the page.
class ResultCard {
  const ResultCard({
    required this.id,
    required this.label,
    required this.unit,
    this.value,
    this.decimals = 1,
    this.note,
    this.missing,
    this.incomplete = false,
  });

  final String id;

  /// The card's name, already in the page's language.
  final String label;

  /// `m³`, `t`, `pcs`, or the word the count is in.
  final String unit;

  /// Null when the engine produced no figure. Never a zero in its place.
  final double? value;

  final int decimals;

  /// A rate the card adds beside its figure, from the same engine numbers.
  final String? note;

  /// Why there is no figure, in the reader's language: the input that is
  /// missing, named.
  final String? missing;

  /// True when the figure is real and some of the members behind it are not:
  /// the number is the sum of what was designed, not of the building. The card
  /// says so on the figure itself - a bare figure is carried to a price sheet,
  /// a marked one is not.
  final bool incomplete;

  bool get computed => value != null;

  /// The figure as the card prints it, or the words that stand in for it.
  String get valueText => computed ? fmtNum(value!, decimals) : tr('not computed');

  /// The mark that goes with the figure, on its own line under it: the number
  /// is the sum of what was designed, not of the building.
  String get markText => tr('+ members not measured');
}

/// What a family produces: a quantity, or a verdict.
///
/// The two are different questions with different words. A quantity that did
/// not answer has no figure («مفيش كمية»); a check that did not run has no
/// verdict («مش متحقق»). One word for both leaves the engineer unable to tell
/// whether he is missing a number or missing a verification.
enum FamilyKind { quantity, check }

/// Why a family has no figure: the thing it needs is not in the project, or it
/// is there and the result does not reach the page.
///
/// The two are different work for the engineer: "no quantity" is an input he
/// owes the app, "not wired" is the app owing him a number it can already
/// compute. One word for both sends him looking for an input he already
/// entered.
enum FamilyState {
  none,
  noInput,
  unwired,
  notComputed,

  /// The figure is there and a member behind it failed its check.
  ///
  /// A row that printed its number and said nothing else read as a row that
  /// passed: the element checks row counted 331 computed checks and said
  /// nothing about the one that failed. The state is the row's own word for
  /// that, and the tile prints the figure in the failure colour when it is set.
  fail,
}

/// The verdicts on the element checks, counted by what each one says.
///
/// `CheckVerdict` has seven states and the row printed two of them. This holds
/// the count of each, so the row's figure is the decided checks and its note
/// names the rest instead of folding them into the figure.
class _CheckCounts {
  const _CheckCounts({
    required this.pass,
    required this.fail,
    required this.needsInput,
    required this.notApplicable,
    required this.review,
    required this.notComputed,
    required this.notChecked,
    required this.silent,
  });

  factory _CheckCounts.of(List<ElementCheck>? checks) {
    int pass = 0, fail = 0, needs = 0, na = 0, review = 0, nc = 0, nk = 0, si = 0;
    for (final ElementCheck c in checks ?? const <ElementCheck>[]) {
      final Check k = c.check;
      final String why = k.needsInput.isNotEmpty ? k.needsInput : k.fillInEn;
      switch (k.verdict) {
        case CheckVerdict.pass:
          pass++;
        case CheckVerdict.fail:
          fail++;
        case CheckVerdict.notComputed:
          if (why.isNotEmpty) {
            needs++;
          } else {
            nc++;
          }
        case CheckVerdict.review:
          review++;
        case CheckVerdict.notApplicable:
          na++;
        case CheckVerdict.notChecked:
          nk++;
        case CheckVerdict.silent:
          si++;
      }
    }
    return _CheckCounts(
      pass: pass,
      fail: fail,
      needsInput: needs,
      notApplicable: na,
      review: review,
      notComputed: nc,
      notChecked: nk,
      silent: si,
    );
  }

  final int pass;
  final int fail;
  final int needsInput;
  final int notApplicable;
  final int review;
  final int notComputed;
  final int notChecked;
  final int silent;

  /// The checks the engine made and decided: the ones that passed and the ones
  /// that failed. This is the figure the row prints.
  int get decided => pass + fail;

  int get total =>
      pass +
      fail +
      needsInput +
      notApplicable +
      review +
      notComputed +
      notChecked +
      silent;

  bool get anyFail => fail > 0;

  /// The line under the figure: the total, then every state that is not a pass,
  /// by name. A state with nothing in it is left out, except the failure, which
  /// is never left out when it is there.
  String note(String Function(String, List<String>) trf) {
    final List<String> parts = <String>[
      '${decided.toString()} of ${total.toString()}',
    ];
    if (fail > 0) parts.add(trf('{0} failed', <String>[fail.toString()]));
    if (needsInput > 0) {
      parts.add(trf('{0} need an input', <String>[needsInput.toString()]));
    }
    if (review > 0) {
      parts.add(trf('{0} to review', <String>[review.toString()]));
    }
    if (notApplicable > 0) {
      parts.add(trf('{0} not applicable', <String>[notApplicable.toString()]));
    }
    if (notComputed > 0) {
      parts.add(trf('{0} not computed', <String>[notComputed.toString()]));
    }
    if (notChecked > 0) {
      parts.add(trf('{0} the engine does not check', <String>[notChecked.toString()]));
    }
    if (silent > 0) {
      parts.add(trf('{0} with a silent clause', <String>[silent.toString()]));
    }
    return parts.join(' · ');
  }
}

/// One of the ten families below the cards.
class FamilyRow {
  const FamilyRow({
    required this.id,
    required this.label,
    required this.unit,
    this.kind = FamilyKind.quantity,
    this.state = FamilyState.noInput,
    this.value,
    this.decimals = 1,
    this.note,
    this.missing,
    this.navId,
  });

  final String id;

  final FamilyKind kind;

  /// Why there is no figure, when there is none.
  final FamilyState state;
  final String label;
  final String unit;
  final double? value;
  final int decimals;
  final String? note;

  /// The page this row opens, when it opens one. The element-checks row is a
  /// count of the rows on the verification tab: the number says there is a
  /// problem, and this is what takes the reader to where it is.
  final String? navId;

  /// The input or the engine this family is waiting for. Required: a row with
  /// no number and no reason is the thing this page exists to stop.
  final String? missing;

  bool get computed => value != null;

  /// The words that stand in for a figure, in this row's own state.
  ///
  /// The word is the state's, never the kind's. This used to ask the kind
  /// first - `if (kind == FamilyKind.check) return tr('not verified')` - so a
  /// check row printed one word whatever its state was. On the reference
  /// project five of the thirteen rows printed «not verified» for five
  /// different truths: an input the engineer had not entered, a result the app
  /// had never stored, a clause that does not reach the building, and two rows
  /// with no figure at all. A reader cannot act on a word that covers all of
  /// them: "you have not entered it", "we have not computed it" and "the
  /// clause does not apply to your building" are three different jobs, and the
  /// word now says which one it is.
  String get valueText {
    if (computed) return fmtNum(value!, decimals);
    switch (state) {
      case FamilyState.notComputed:
        return tr('not computed');
      case FamilyState.unwired:
        return tr('not wired');
      case FamilyState.noInput:
        // The row has named its inputs in [missing]. The word says who owes
        // them, and it is the engineer's own page.
        return tr('no inputs yet');
      case FamilyState.none:
      case FamilyState.fail:
        // A state that says a figure was made, on a row that carries none:
        // nothing made it. Printing «not verified» here said the app had
        // looked and could not decide, when it had not made the number at all.
        return tr('not computed');
    }
  }
}

/// Everything the results page prints, read once from the open project.
class ResultsData {
  const ResultsData({
    this.projectName,
    this.subtitle,
    this.cards = const <ResultCard>[],
    this.families = const <FamilyRow>[],
    this.measuredLines = 0,
    this.missingLines = 0,
    this.emptyReason,
    this.board,
    this.rows = const <ConcreteRow>[],
    this.billReason,
    this.columns,
    this.footings,
    this.schedule,
    this.blocker,
  });

  /// Null when no project is open: the page then says so instead of naming one.
  final String? projectName;

  /// Floors, spans and the saved date, from the project's own values.
  final String? subtitle;

  final List<ResultCard> cards;

  /// The families, in the order the page prints them.
  final List<FamilyRow> families;

  /// The families that produce a quantity, and the families that produce a
  /// verdict. The page prints them as two tables, each with its own word for a
  /// family that did not answer.
  List<FamilyRow> get quantityFamilies =>
      families.where((FamilyRow f) => f.kind == FamilyKind.quantity).toList();

  List<FamilyRow> get checkFamilies =>
      families.where((FamilyRow f) => f.kind == FamilyKind.check).toList();

  /// Lines of the bill that carry a figure, and lines that do not.
  final int measuredLines;
  final int missingLines;

  /// The one cause holding back the most of those lines, and how many: the
  /// page prints what to do, not only how many lines are short.
  final BillBlocker? blocker;

  /// Why the page has nothing: no project, or a project with no grid yet.
  final String? emptyReason;

  /// The bill itself, built once for this project. The cards and the table are
  /// two views of this one object: a figure beside a table that was computed
  /// twice is a figure that will disagree with the table on the next input.
  final QuantityBoard? board;

  /// The concrete, member by member: the rows the table prints, from the same
  /// designs the board's concrete section is the sum of.
  final List<ConcreteRow> rows;

  /// Why the table has no rows, when it has none: a bill with no member is not
  /// a bill of zero.
  final String? billReason;

  /// The two designs the member lists open: a column group and a footing carry
  /// their own steel, and a member's page prints the number its own design
  /// holds rather than a share of the total.
  final ColumnsDesign? columns;
  final FootingsDesign? footings;

  /// The bar schedule the member lists open: a beam line's bars and anchorage,
  /// a panel's four marks. The page prints the schedule's own row for a member,
  /// never a second design of it.
  final BarSchedule? schedule;

  bool get hasProject => projectName != null;

  /// The board, the materials and the designs, for the open project.
  ///
  /// Expensive - the column design solves every beam line and the footings
  /// design runs the whole chain - so the screen reads this once per change of
  /// the project's values, not once per rebuild.
  /// A model key in the page's words. The gap is the answer, and a key an
  /// engineer has to look up is not an answer: each one is the field's own name
  /// on the sheet that writes it.
  static ResultsData read(AppState app) {
    final Project? project = app.project;
    if (project == null) {
      return ResultsData(
        cards: _cards(null, null, why: tr('no project is open')),
        families: _families(null, why: tr('no project is open')),
        emptyReason: tr('no project is open'),
      );
    }

    final BuildingModel? model = app.model;
    final String name = project.name;
    if (model == null) {
      // What the model is missing, named. This said "no spans are entered"
      // whatever was missing, on a screen that prints the two spans in large
      // numbers above it: a project whose spans were entered and whose slab
      // thickness was not was sent to the model screen to type the spans it
      // already had, and the field it owed - the slab thickness, on the
      // project's own sheet, in metres - was named nowhere.
      final List<String> gaps = app.modelGaps;
      final bool grid = gaps.contains('xSpans') || gaps.contains('ySpans');
      final String why = grid
          ? tr('the project has no grid yet: no spans are entered')
          : trf('the building is not built yet: {0} is not entered', <String>[
              gaps.map(gapName).join(' · '),
            ]);
      return ResultsData(
        projectName: name,
        subtitle: _subtitle(project, null),
        cards: _cards(null, null, why: why),
        families: _families(null, why: why),
        emptyReason: why,
      );
    }

    final ProjectReading? reading = app.reading();
    if (reading == null) {
      final String why = app.computing
          ? tr('the design is being computed')
          : tr('the design has not run yet');
      return ResultsData(
        projectName: name,
        subtitle: _subtitle(project, model),
        cards: _cards(null, null, why: why),
        families: _families(null, why: why),
        emptyReason: why,
      );
    }
    // Every check the designs made, and a named row for the elements that made
    // none: a card that showed only the checks that exist would reassure the
    // reader about the elements nobody checked.
    final List<ElementCheck> elementChecks = checksForModel(reading);
    final MaterialsReadiness grades = reading.grades;
    final String? noGrades = grades.complete
        ? null
        : trf('the grades are not entered: {0}', <String>[
            grades.unset.map(_gradeName).join(' · '),
          ]);
    final QuantityBoard? board = reading.board;
    final ProjectMaterials? materials = reading.materials;
    final ColumnsDesign? columns = reading.columns;
    final FootingsDesign? footings = reading.footings;
    final BarSchedule? schedule = reading.schedule;
    final List<ConcreteRow> rows = reading.rows;
    final String? billReason =
        reading.billEmpty ? tr('the bill has no member: nothing in the model is designed yet') : null;

    return ResultsData(
      projectName: name,
      subtitle: _subtitle(project, model),
      cards: _cards(board, materials, builtArea: model.planAreaM2 * model.floors, why: noGrades),
      families: _families(
        columns,
        columnsRefusal: reading.columnsMissing,
        slabPanels: reading.slabPanels,
        ribbed: ribbedPanelsForModel(model),
        materials: reading.materials,
        joints: FrameJointsResult.read(project),
        jointsStale: FrameJointsResult.hasStaleResult(project),
        slabEnteredMm: model.slabThicknessM * 1000,
        stairCrack: reading.stairCrack,
        why: noGrades,
        lateral: reading.lateralCases,
        footingSeismic: reading.footingSeismic,
        elementChecks: elementChecks,
      ),
      measuredLines: board == null
          ? 0
          : board.sections.fold<int>(0, (int a, QuantitySection s) => a + s.parts.where((QuantityLine l) => l.measured).length),
      missingLines: board == null
          ? 0
          : board.notMeasured.length,
      blocker: biggestBlockerOf(
        board: board,
        columnsDesigned: columns != null && columns.groups.isNotEmpty,
        // The same function the engine reads: the soil card's number, or the
        // layers' lowest q_all at the founding level.
        bearingEntered: bearingKpaOf(project).known,
      ),
      emptyReason: noGrades,
      board: board,
      rows: rows,
      billReason: billReason ?? noGrades,
      columns: columns,
      footings: footings,
      schedule: schedule,
    );
  }

  /// `5 floors · 15.0 × 12.0 m · saved 2026-12-26 09:12`, from the project.
  static String? _subtitle(Project project, BuildingModel? model) {
    final parts = <String>[];
    if (model != null) {
      parts.add(trf('{0} floors', <String>['${model.floors}']));
      parts.add(
        '${model.widthM.toStringAsFixed(1)} × ${model.depthM.toStringAsFixed(1)} m',
      );
    }
    parts.add(
      trf('saved {0}', <String>[
        '${project.modified.year}-${_two(project.modified.month)}-'
            '${_two(project.modified.day)} ${_two(project.modified.hour)}:'
            '${_two(project.modified.minute)}',
      ]),
    );
    return parts.join(' · ');
  }

  static String _two(int v) => v < 10 ? '0$v' : '$v';

  /// The two grades as the page names them: the word, not the cell's key.
  static String _gradeName(String key) => switch (key) {
    'f_cu' => tr('the concrete grade'),
    'f_y' => tr('the steel grade'),
    _ => tr(key),
  };

  // ------------------------------------------------------------------ cards

  /// The six cards, in the deck's order, from the bill and the takeoff.
  static List<ResultCard> _cards(
    QuantityBoard? board,
    ProjectMaterials? materials, {
    double? builtArea,
    String? why,
  }) {
    final String notDesigned = why ?? tr('no member has been designed yet');

    // Null when the section measured nothing: a card that prints 0.00 for a
    // building whose members were never designed is a card that says the
    // building has no steel, and that is a measurement that did not happen.
    final double? concrete = board?.sectionTotal('concrete');
    final double? steelKg = board?.sectionTotal('steel');
    final takeoff = materials?.takeoff;

    // The members the bill could not measure, named: the card says which
    // designs are missing instead of a generic sentence.
    String concreteMissing = notDesigned;
    String steelMissing = notDesigned;
    if (board != null) {
      final List<String> unmeasured = board
          .sectionById('concrete')!
          .notMeasured
          .map((QuantityLine l) => l.label)
          .toList();
      if (unmeasured.isNotEmpty) {
        final ({int measured, int of}) n = board.sectionCounts('concrete');
        concreteMissing = trf('{0} of {1} measured, the rest not designed: {2}',
            <String>['${n.measured}', '${n.of}', unmeasured.join(' · ')]);
      }
      final List<String> unmeasuredSteel = board
          .sectionById('steel')!
          .notMeasured
          .map((QuantityLine l) => l.label)
          .toList();
      if (unmeasuredSteel.isNotEmpty) {
        final ({int measured, int of}) n = board.sectionCounts('steel');
        steelMissing = trf('{0} of {1} measured, the rest not designed: {2}',
            <String>['${n.measured}', '${n.of}', unmeasuredSteel.join(' · ')]);
      }
    }

    String materialsMissing = notDesigned;
    if (materials != null && materials.missing.isNotEmpty) {
      materialsMissing = trf('the project has not entered {0}', <String>[
        materials.missing.map(tr).join(' · '),
      ]);
    } else if (materials != null) {
      materialsMissing = tr('the takeoff has not run');
    }

    return <ResultCard>[
      ResultCard(
        id: 'concrete',
        label: tr('RC concrete'),
        unit: unitOf('m3'),
        value: concrete,
        incomplete: board != null &&
            board.sectionById('concrete')!.notMeasured.isNotEmpty,
        note: concrete == null || builtArea == null || builtArea <= 0
            ? null
            : trf('{0} m³ per built m²', <String>[
                fmtNum(concrete / builtArea, 3),
              ]),
        missing: concreteMissing,
      ),
      ResultCard(
        id: 'steel',
        label: tr('Reinforcing steel'),
        unit: tr('t'),
        value: steelKg == null ? null : steelKg / 1000,
        decimals: 2,
        incomplete: board != null && board.sectionById('steel')!.notMeasured.isNotEmpty,
        note: steelKg == null || concrete == null || concrete <= 0
            ? null
            : trf('{0} kg per m³', <String>[
                fmtNum(steelKg / concrete, 1),
              ]),
        missing: steelMissing,
      ),
      ResultCard(
        id: 'cement',
        label: tr('Cement'),
        unit: tr('t'),
        value: takeoff?.cementTotalT,
        note: takeoff == null
            ? null
            : trf('{0} bags of 50 kg', <String>[
                fmtNum(takeoff.cementBags, 0),
              ]),
        missing: materialsMissing,
      ),
      ResultCard(
        id: 'sand',
        label: tr('Sand'),
        unit: unitOf('m3'),
        value: takeoff?.sandTotalM3,
        note: takeoff == null
            ? null
            : trf('concrete {0} · mortars {1} · fill {2}', <String>[
                fmtNum(takeoff.sandConcreteM3, 1),
                fmtNum(takeoff.sandMortarsM3, 1),
                fmtNum(takeoff.sandFillM3, 1),
              ]),
        missing: materialsMissing,
      ),
      ResultCard(
        id: 'gravel',
        label: tr('Gravel / dolomite'),
        unit: unitOf('m3'),
        value: takeoff?.gravelM3,
        note: takeoff == null
            ? null
            : tr('the concrete mix\'s coarse aggregate'),
        missing: materialsMissing,
      ),
      ResultCard(
        id: 'bricks',
        label: tr('Bricks'),
        unit: tr('pcs'),
        value: takeoff?.bricksTotal,
        decimals: 0,
        note: takeoff == null
            ? null
            : trf('external {0} · partitions {1}', <String>[
                fmtNum(takeoff.bricksExternal, 0),
                fmtNum(takeoff.bricksInternal, 0),
              ]),
        missing: materialsMissing,
      ),
    ];
  }

  // --------------------------------------------------------------- families

  /// The ten families the board does not reach yet, each with the input or the
  /// engine it is waiting for.
  /// The families with no reading behind them, for a test that judges the rows
  /// themselves - which page a row opens - without paying for a design.
  static List<FamilyRow> familiesForTest() =>
      _families(null, why: 'no project is open');

  static List<FamilyRow> _families(
    ColumnsDesign? columns, {
    String? why,
    LateralCases? lateral,
    FootingSeismic? footingSeismic,
    List<ElementCheck>? elementChecks,
    // The slab's own numbers: the panels the reading designed, and the
    // thickness the man entered. The check row compares the two with the
    // thickness the deflection route asks for, on the panel that decides it.
    SlabPanels? slabPanels,
    /// The material takeoff the bill already produced: its own gravel and sand
    /// are the aggregate, counted once in one place.
    ProjectMaterials? materials,
    /// The joint rows the portal frame page stored, or null when it has not run
    /// since the project last changed. The board does not design a frame.
    FrameJointsResult? joints,
    /// True when a result was stored and the project has moved since: the row
    /// says the frame is older than the project rather than printing its
    /// numbers.
    bool jointsStale = false,
    /// The ribbed panels the same model designs, when the project's slab type
    /// says its slabs are ribbed or waffle. A solid project answers with none,
    /// and that is the row's own third state rather than a gap.
    RibbedPanels? ribbed,
    BeamCrackResult? stairCrack,
    double? slabEnteredMm,
    /// What the column design was refused for, named field by field, when the
    /// reading has a design that produced no group. Empty when the columns were
    /// designed. Without it the row says no column exists for a column the
    /// engine refused by name.
    List<String> columnsRefusal = const <String>[],
  }) {
    // What the engine decided about each check, counted once and read by the
    // element-checks row below.
    final _CheckCounts checks = _CheckCounts.of(elementChecks);

    // Column dimensions: a real design result when the columns were designed.
    double? columnCount;
    String? columnNote;
    // Every field the design is missing, not the first one. Printing one sends
    // a reader back to the page once per field, when the engine knew all of
    // them before the first trip. The join is the shape footing_engine already
    // uses for its own list of reasons.
    String columnMissing = why ??
        (columnsRefusal.isEmpty
            ? tr('no column has been designed')
            : columnsRefusal.map((String m) => tr(m)).join('; '));
    if (columns != null) {
      final active = columns.groups.where((ColumnGroupResult g) => g.active).toList();
      if (active.isNotEmpty) {
        columnCount = active.length.toDouble();
        final sections = <String>[];
        for (final g in active) {
          final s = '${g.bMm.round()}×${g.hMm.round()}';
          if (!sections.contains(s)) sections.add(s);
        }
        columnNote = trf('sections {0}', <String>[sections.join(' · ')]);
        columnMissing = '';
      }
    }

    // The deflection rows the beam engine already made. The board said
    // «not verified» over them, so a building whose every beam had a
    // deflection read as one where nothing was checked. The row counts the
    // spans that carry a number and names the worst of them; it computes
    // nothing of its own.
    final List<Check> deflectionRows = <Check>[
      if (elementChecks != null)
        for (final ElementCheck e in elementChecks)
          if (e.check.id == 'deflection') e.check,
    ];
    final List<Check> deflectionComputed = <Check>[
      for (final Check c in deflectionRows)
        if (c.verdict != CheckVerdict.notComputed &&
            c.value != null &&
            c.limit != null &&
            c.limit! > 0)
          c,
    ];
    // The aggregate the takeoff counted, or null when it has not run. Read,
    // not computed: `gravelM3` is the mix's own rate over the board's concrete.
    final double? aggregateM3 = materials?.takeoff?.gravelM3;

    // The ribbed panels whose span check the engine made: the design the page
    // and the schedule read. A panel with no centre-to-centre span has no span
    // check, and is not counted as one that passed.
    final List<RibbedPanel> ribbedSpanRows = <RibbedPanel>[
      if (ribbed != null)
        for (final RibbedPanel p in ribbed.panels)
          if (p.design.spanCheck != null) p,
    ];
    (String, double, String)? ribbedWorstSpan;
    (String, String)? ribbedImpossible;
    for (final RibbedPanel p in ribbedSpanRows) {
      final RibbedSpanCheck sc = p.design.spanCheck!;
      if (sc.impossible) {
        ribbedImpossible ??= (p.id, sc.caveat);
        continue;
      }
      if (ribbedWorstSpan == null ||
          sc.effectiveSpanM > ribbedWorstSpan.$2) {
        ribbedWorstSpan = (p.id, sc.effectiveSpanM, sc.governedBy);
      }
    }

    // The worst span is the worst of every row that carries a number, the
    // not-computed ones included. Choosing it among the decided rows printed
    // «the worst span: 4.0 mm against 20.0» over a building whose worst span
    // deflects 11.3: the line with the largest number was the line that had not
    // been answered, so the sentence was true of the survivors and false as
    // written. A row that says "worst" has to mean it, and carry the verdict
    // when the worst is not a pass.
    final List<Check> deflectionWithNumbers = <Check>[
      for (final Check c in deflectionRows)
        if (c.value != null && c.limit != null && c.limit! > 0) c,
    ];
    Check? worstDeflection;
    for (final Check c in deflectionWithNumbers) {
      if (worstDeflection == null ||
          c.value! / c.limit! >
              worstDeflection.value! / worstDeflection.limit!) {
        worstDeflection = c;
      }
    }
    final int deflectionOpen =
        deflectionWithNumbers.where((Check c) => c.verdict == CheckVerdict.notComputed).length;

    return <FamilyRow>[
        // The aggregate the material takeoff already counted: `gravelM3` is the
        // coarse aggregate of the mix over the concrete the bill measured, and
        // the sand is counted beside it. The board said «not wired» over a
        // number the takeoff had already worked out.
        FamilyRow(
          id: 'aggregate',
          kind: FamilyKind.quantity,
          label: tr('Aggregate'),
          unit: unitOf('m3'),
          value: aggregateM3,
          state: aggregateM3 != null
              ? FamilyState.none
              : (materials == null || materials.missing.isNotEmpty
                  ? FamilyState.noInput
                  : FamilyState.unwired),
          note: aggregateM3 == null
              ? null
              : trf(
                  'the coarse aggregate of the mix over {0} m3 of concrete; '
                  'the sand is {1} m3 on its own line',
                  <String>[
                    (materials?.concreteVolumeM3 ?? 0).toStringAsFixed(1),
                    (materials?.takeoff?.sandConcreteM3 ?? 0)
                        .toStringAsFixed(1),
                  ],
                ),
          missing: aggregateM3 != null
              ? null
              : (materials == null
                  ? tr('the material takeoff has not run for this project')
                  : (materials.missing.isNotEmpty
                      ? trf('the material takeoff is missing {0}',
                          <String>[materials.missing.join(', ')])
                      : tr(
                          'the mix produced no gravel: the concrete total or '
                          'the mix is not held',
                        ))),
        ),
        // The run's own base shear, or the run's own reason. This row used to
        // print one sentence about a page nobody had opened, on every project,
        // whether or not the page had been filled in.
        FamilyRow(
          id: 'seismic',
          kind: FamilyKind.check,
          label: tr('Seismic'),
          unit: 'kN',
          decimals: 0,
          state: lateral == null || lateral.cases.isEmpty
              ? FamilyState.noInput
              : FamilyState.none,
          value: lateral?.baseShearKN,
          note: lateral == null || lateral.cases.isEmpty
              ? null
              : trf('{0} cases, both directions', <String>[
                  '${lateral.cases.length}',
                ]),
          missing: lateral == null || lateral.cases.isEmpty
              ? (lateral?.reason ??
                  tr('the seismic page: no zone, soil or ductility level is entered'))
              : null,
        ),
        // The element checks, counted by what the engine actually decided.
        //
        // This row counted every verdict that was not `notComputed` as a check
        // that ran. On the reference project that was 381 of 412, and 50 of
        // those 381 were rows the engine never checked: 39 `notApplicable` -
        // deliberately not this element's - and 11 `review`, which is a question
        // waiting for the engineer. A number that counts a row nobody decided
        // as a check that passed is the same defect as a zero standing for "not
        // measured", one level up.
        //
        // The figure is now the checks the engine made and decided: pass plus
        // fail. The note carries the rest by name, because each one asks the
        // reader for something different - an input, a review, or nothing.
        FamilyRow(
          id: 'element_checks',
          navId: 'checks',
          kind: FamilyKind.check,
          label: tr('Element checks'),
          unit: '',
          decimals: 0,
          state: checks.total == 0
              ? (elementChecks == null ? FamilyState.noInput : FamilyState.unwired)
              : (checks.anyFail ? FamilyState.fail : FamilyState.none),
          value: checks.total == 0 ? null : checks.decided.toDouble(),
          note: checks.total == 0 ? null : checks.note(trf),
          missing: checks.total == 0
              ? (elementChecks == null
                  ? tr('no element design has run')
                  : tr('the element designs do not return their checks yet'))
              : null,
        ),
        // The joint rows exist and are made on the portal frame page, from the
        // capacities that engine hands out. The board does not run a frame to
        // fill one row: a results page that designs a frame every time it opens
        // is the same defect as a screen that designs on build. The row names
        // the page, and it reads a stored result the day the frame page writes
        // one - which it does not today (it stores only its stiffness choice).
        FamilyRow(
          id: 'frame_joints',
          kind: FamilyKind.check,
          label: tr('Frame joints'),
          unit: tr('joints'),
          decimals: 0,
          navId: 'portal_frame',
          value: joints == null ? null : joints.checked.toDouble(),
          state: joints == null ? FamilyState.noInput : FamilyState.none,
          note: joints == null
              ? null
              : (joints.failed == 0
                  ? trf('{0} joint rows, none failing', <String>[
                      '${joints.checked}',
                    ])
                  : trf('{0} of {1} joint rows fail', <String>[
                      '${joints.failed}',
                      '${joints.checked}',
                    ])),
          missing: joints != null
              ? null
              : (jointsStale
                  ? tr(
                      'the stored joint result is older than the project: the '
                      'portal frame page has not run since the last change',
                    )
                  : tr(
                      'the joints are checked on the portal frame page: the '
                      'board does not run a frame, and this project holds no '
                      'stored joint result',
                    )),
        ),
        // The stair's crack width, from the detail the bill builds for it.
        FamilyRow(
          id: 'stair_crack',
          kind: FamilyKind.check,
          label: tr('Stair crack width'),
          unit: 'mm',
          // A width of 0.000 is a measurement: it says the crack was computed
          // and came out nil. On a project with no stair in the plan nothing was
          // computed, and the row printed 0.000 beside a "Stairs - no quantity"
          // row three lines above it. A zero standing in for "not measured" is
          // the defect this page exists to remove.
          value: stairCrack?.width?.wkMm,
          decimals: 3,
          state: stairCrack?.width == null
              ? (stairCrack == null ? FamilyState.notComputed : FamilyState.noInput)
              : FamilyState.none,
          missing: stairCrack?.width == null
              ? (stairCrack?.refusal != null
                  ? tr(stairCrack!.refusal!.key)
                  : tr('no stair is detailed, or the stair holds no cover'))
              : null,
          note: stairCrack?.width == null
              ? null
              : trf('the waist, on a one-metre strip: the limit {0} mm from the exposure section',
                  <String>[stairCrack!.width!.wMaxMm.toStringAsFixed(2)]),
        ),
        FamilyRow(
          id: 'stairs',
          kind: FamilyKind.quantity,
          label: tr('Stairs'),
          unit: '',
          missing: tr('no stair is on the plan'),
        ),
        FamilyRow(
          id: 'pile_cap',
          kind: FamilyKind.quantity,
          label: tr('Pile cap'),
          unit: '',
          missing: tr('the pile cap inputs: no cap is entered'),
        ),
        FamilyRow(
          id: 'clear_spacing',
          kind: FamilyKind.check,
          // Not "not wired": nothing in the engine arranges the bars into rows,
          // so there is no result to wire. The schedule prints the bars as text
          // and the clear spacing of 4-2-3-2 asks about rows of bars. The work
          // is a row-by-row arrangement in the engine, and until it exists the
          // row says so instead of promising a number the app holds.
          state: FamilyState.notComputed,
          label: tr('Clear spacing'),
          unit: '',
          missing: tr(
            'the row-by-row arrangement of the bars is not computed in the '
            'engine yet: the schedule prints each bar as text, and the clear '
            'spacing is a distance between rows',
          ),
        ),
        FamilyRow(
          id: 'column_dimensions',
          label: tr('Column dimensions'),
          unit: tr('columns'),
          value: columnCount,
          decimals: 0,
          note: columnNote,
          missing: columnMissing.isEmpty ? null : columnMissing,
        ),
        // The slab's thickness, checked where it is designed: the entered
        // number, the clause's requirement and the panel that decides between
        // them, in one line. Two sources for one thickness is what put the
        // steel 10 mm off the concrete; the row that prints both is what makes
        // that impossible to reintroduce quietly.
        if (slabPanels != null && slabPanels.panels.isNotEmpty)
          () {
            SlabPanel thinnest = slabPanels.panels.first;
            for (final SlabPanel p in slabPanels.panels) {
              if (p.design.thickness - p.design.thicknessRequired <
                  thinnest.design.thickness - thinnest.design.thicknessRequired) {
                thinnest = p;
              }
            }
            final double marginMm =
                thinnest.design.thickness - thinnest.design.thicknessRequired;
            return FamilyRow(
              id: 'slab_thickness',
              kind: FamilyKind.check,
              label: tr('Slab thickness'),
              unit: 'mm',
              // The row is called "Slab thickness" and it printed the margin:
              // 15.0 mm under that title on a slab entered at 140, with the note
              // beside it saying 140. A number under a label that does not
              // describe it is worse than no number - an engineer reading 15 mm
              // concludes his thickness is wrong when it is the allowance that
              // is 15. The value is the thickness; the note carries the rest.
              value: thinnest.design.thickness,
              // A thickness nobody entered is not the designed one. The
              // sheet said «entered 250 mm» on a project where nothing was
              // entered: the number was the engine's, printed as the man's.
              // The row names the gap and leaves the engine's number to the
              // panel that decides it.
              note: slabEnteredMm != null && slabEnteredMm > 0
                  ? trf(
                      'entered {0} mm · the clause asks {1} mm · the thinnest panel {2}',
                      <String>[
                        slabEnteredMm.toStringAsFixed(0),
                        thinnest.design.thicknessRequired.toStringAsFixed(0),
                        thinnest.id,
                      ],
                    )
                  : trf(
                      'no thickness entered · the clause asks {0} mm · the thinnest panel {1}',
                      <String>[
                        thinnest.design.thicknessRequired.toStringAsFixed(0),
                        thinnest.id,
                      ],
                    ),
              missing: marginMm < 0
                  ? tr('the panel is thinner than the deflection route asks for')
                  : null,
            );
          }(),
        FamilyRow(
          id: 'deflections',
          kind: FamilyKind.check,
          label: tr('Deflections'),
          unit: tr('spans'),
          decimals: 0,
          navId: 'checks',
          value: deflectionComputed.isEmpty
              ? null
              : deflectionComputed.length.toDouble(),
          state: deflectionComputed.isNotEmpty
              ? FamilyState.none
              : (deflectionRows.isEmpty
                  ? FamilyState.unwired
                  : FamilyState.noInput),
          note: worstDeflection == null
              ? null
              : <String>[
                  trf(
                    'the worst span: {0} mm against {1} mm, {2}',
                    <String>[
                      worstDeflection.value!.toStringAsFixed(1),
                      worstDeflection.limit!.toStringAsFixed(1),
                      worstDeflection.elementId,
                    ],
                  ),
                  // The verdict travels with the number: a reader who sees the
                  // worst span and its limit has no way to know that the row
                  // itself is open, and the two numbers then read as the answer.
                  if (worstDeflection.verdict == CheckVerdict.notComputed)
                    tr('and its verdict is not computed: one limb of the '
                        'clause has no limit yet'),
                  if (deflectionOpen > 0)
                    trf('{0} of the {1} spans carry a number and no verdict',
                        <String>[
                          '${deflectionOpen}',
                          '${deflectionWithNumbers.length}',
                        ]),
                ].join(' '),
          missing: deflectionComputed.isNotEmpty
              ? null
              : (deflectionRows.isEmpty
                  ? tr(
                      'no beam line is designed yet, so no span has a '
                      'deflection to read',
                    )
                  : tr(
                      'the deflection rows are made and carry no number: the '
                      'span, the service load or the steel is not held',
                    )),
        ),
        // The ribbed panel's spans, from the design the page and the schedule
        // read: 6-2-1-1-1 takes the moment on the effective span, so the row is
        // the number the rib steel was designed on. The engine made it and the
        // board said «not wired» over it.
        FamilyRow(
          id: 'ribbed_spans',
          kind: FamilyKind.check,
          label: tr('Ribbed spans'),
          unit: tr('panels'),
          decimals: 0,
          navId: 'slab',
          value: ribbedSpanRows.isEmpty ? null : ribbedSpanRows.length.toDouble(),
          // No number and a named reason, in both of the two cases that have
          // none: the ribbed design refused or is missing an input, and the
          // slabs are solid so the clause never reaches this building.
          state: ribbedSpanRows.isNotEmpty
              ? FamilyState.none
              : FamilyState.noInput,
          note: ribbedWorstSpan == null
              ? null
              : trf(
                  'the panel {0} is designed on the effective span {1} m, {2}',
                  <String>[
                    ribbedWorstSpan.$1,
                    ribbedWorstSpan.$2.toStringAsFixed(3),
                    tr(ribbedWorstSpan.$3),
                  ],
                ),
          missing: ribbedSpanRows.isNotEmpty
              ? (ribbedImpossible == null
                  ? null
                  : trf('the panel {0} has a span that cannot be built: {1}',
                      <String>[ribbedImpossible.$1, tr(ribbedImpossible.$2)]))
              : (ribbed == null
                  ? tr('the ribbed panels are not read on this page')
                  : ((ribbed.missing.isNotEmpty || ribbed.refused.isNotEmpty)
                      ? (ribbed.refused.isNotEmpty
                          ? trf('the ribbed design is refused: {0}',
                              <String>[ribbed.refused.first])
                          : trf('the ribbed design is missing {0}',
                              <String>[ribbed.missing.join(', ')]))
                      : tr(
                          'the slabs are solid: the ribbed spans of 6-2-1-1-1 '
                          'apply to a ribbed or waffle panel, and this project '
                          'has none',
                        ))),
        ),
        // Two different states, and they used to be one sentence: the factors
        // not entered, and the factors entered with nothing to check against.
        // The second is where a project with a full seismic run stands today -
        // the footing's horizontal load and overturning moment are read by the
        // equilibrium and written by nothing on the path that builds it.
        FamilyRow(
          id: 'stability',
          kind: FamilyKind.check,
          label: tr('Stability'),
          unit: '',
          state: footingSeismic?.requiredSlidingFactor == null
              ? FamilyState.noInput
              : FamilyState.unwired,
          missing: footingSeismic?.requiredSlidingFactor == null
              ? tr(
                  'the seismic page: the overturning and sliding factors are '
                  'not entered',
                )
              : tr(
                  'the factors are entered, and the footing has no horizontal '
                  'load or overturning moment to check: nothing on the path '
                  'writes them',
                ),
        ),
      ];
  }
}
