// Every check the building's designs produced, in one list.
//
// The engines that return a Check - the bearing, sliding and overturning of a
// footing, and the element engines that were converted - each keep their own
// list, and the screens that wanted to show "the checks" had nothing to read:
// ColumnsDesign, FootingsDesign and BarSchedule return results, not checks, so
// a page that asked for the checks got an empty table and looked like a
// building nothing had been checked on.
//
// This collects what exists and names what does not. It never decides a verdict
// of its own: a check that an engine made is passed through exactly as it was
// made, and an element whose engine does not produce checks yet gets a row that
// says so. A card that showed forty green rows and said nothing about the twenty
// elements nobody checked would be a card reassuring the reader about work that
// has not been done.

import '../input/tools/crack_width.dart';
import '../design/slab/slab_crack.dart';
import '../input/project/crack_section.dart';
import 'seismic_base_shear.dart';
import '../input/project/project.dart';
import '../../l10n/l10n.dart';
import '../design/beam/beam_checks.dart';
import '../design/beam/beam_deflection_for_line.dart';
import '../design/beam/beam_engine.dart';
import '../design/column/column_checks.dart';
import '../design/column/column_engine.dart' show ColumnConfigGap;
import '../../l10n/l10n.dart';
import '../design/beam/beam_checks.dart';
import '../design/beam/beam_engine.dart';
import '../design/foundation/footing_engine.dart';
import '../design/loads/beam_loads.dart';
import '../design/model/building_model.dart';
import 'check_source.dart';
import 'lateral_cases.dart';
import '../design/foundation/pile_cap_checks.dart';
import '../design/foundation/pile_cap_engine.dart';
import '../design/foundation/pile_cap_from_model.dart';
import '../design/shrinkage/shrinkage_steel.dart';
import '../design/slab/slab_clause_checks.dart';
import '../design/stair/stair_detailing.dart';
import '../design/slab/slab_panels_for_model.dart';
import '../design/foundation/footing_seismic.dart';
import 'check.dart';
import 'frame_checks.dart';
import '../design/frame/frame_joints_result.dart';
import 'source_ref.dart';
import 'project_reading.dart';

/// One check, and the element it belongs to.
class ElementCheck {
  const ElementCheck({
    required this.elementId,
    required this.elementName,
    required this.check,
    this.elementKey = '',
    this.elementCode = '',
  });

  /// The engine's own name for the element: `C1-G1` for a column group,
  /// `C1-G1` for the footing under it.
  final String elementId;

  /// The element as a reader knows it, in the engine's own language:
  /// `Footing C1-G1`. The PDF and the English report read this.
  final String elementName;

  /// The same name as a dictionary key and its argument, so a screen prints it
  /// in the reader's language from one source: `Footing {0}` and `C1-G1`. Empty
  /// where an element has no key yet, and the reader falls back to
  /// [elementName].
  final String elementKey;
  final String elementCode;

  /// The element's name in the reader's language, from [elementKey] when the
  /// engine gave one, and the engine's own name when it did not.
  String elementLabel(String Function(String, List<String>) trf) =>
      elementKey.isEmpty ? elementName : trf(elementKey, <String>[elementCode]);

  final Check check;

  bool get notComputed => check.verdict == CheckVerdict.notComputed;
}

/// The sentence a row carries when its engine has no check to give yet.
const String kChecksNotCollected =
    'this element\'s design does not produce its checks in the shared model yet';

/// Every check the reading's designs produced, and a named row for every
/// element that produced none.
List<ElementCheck> checksForModel(ProjectReading reading) {
  final List<ElementCheck> out = <ElementCheck>[];

  // The pile caps: every row the cap designed, cited or not.
  //
  // `checkOfCapRow` was written and never called, and the reading carried no
  // caps, so these rows never reached this list - a number on the cap screen
  // with a name and nothing behind it. A row that has no clause yet is printed
  // with `NoCitationYet` and counted as work to do: skipping it would be a
  // silent refusal, and a silent refusal is the one thing this list must never
  // be.
  final PileCapsFromModel? caps = reading.pileCaps;
  if (caps != null) {
    for (final PileCapAtColumn cap in caps.caps) {
      final List<CapCheck> rows = cap.result?.checks ?? const <CapCheck>[];
      for (final CapCheck row in rows) {
        final CheckSource source = row.source ??
            NoCitationYet('${row.name} - the clause is not read yet');
        out.add(ElementCheck(
          elementId: 'cap-${cap.column}',
          elementName: 'Pile cap ${cap.column}',
          // The key the tab groups by. Without it the cap's rows were in this
          // list and in no element: a number with a name and no owner, which
          // is the one thing the tab exists to prevent.
          elementKey: 'Pile cap {0}',
          elementCode: cap.column,
          check: checkOfCapRow(
            row,
            id: row.id,
            elementId: 'cap-${cap.column}',
            nameKey: row.name,
            source: switch (source) {
              ClauseSource(:final String clause, :final String page) =>
                SourceRef.code(clause, page: page),
              AppDecision(:final String why) => SourceRef.method(why),
              NoCitationYet(:final String what) => SourceRef.method(what),
            },
          ),
        ));
      }
    }
  }


  // The stair: the one element the tab never carried. The design makes its own
  // checks - a name, the two numbers it compared and the clause they came from
  // - and every one of them reached the schedule and stopped there. A building
  // whose stair does not fit its opening produced nothing at all, so the tab
  // read as a building with every element checked.
  final StairDetail? stair = reading.stairDetail;
  if (stair != null) {
    if (stair.refused) {
      // A refusal is an answer, not an absence: the row says the stair is not
      // detailed and prints the reason the design gave, in its own words.
      out.add(ElementCheck(
        elementId: 'stair',
        elementName: 'Stair',
        elementKey: 'Stair {0}',
        elementCode: 'stair',
        check: Check(
          id: 'stair_detail',
          elementId: 'stair',
          nameKey: 'The stair is detailed',
          verdict: CheckVerdict.fail,
          source: SourceRef.method('the stair design\'s own answer'),
          noteEn: stair.refusal ?? '',
          noteAr: stair.refusal ?? '',
        ),
      ));
    } else {
      for (final StairCheck c in stair.checks) {
        out.add(ElementCheck(
          elementId: 'stair',
          elementName: 'Stair',
          elementKey: 'Stair {0}',
          elementCode: 'stair',
          check: Check(
            id: 'stair_${c.name.hashCode}',
            elementId: 'stair',
            nameKey: c.name,
            verdict: c.notApplicable
                ? CheckVerdict.notApplicable
                : (c.unverified
                      ? CheckVerdict.review
                      : (c.passes ? CheckVerdict.pass : CheckVerdict.fail)),
            source: SourceRef.method(c.source),
            valueText: c.value,
            limitText: c.limit,
            noteEn: c.detail,
            noteAr: c.detail,
          ),
        ));
      }
    }
  }

  // The footings: three checks each, made by the footing engine itself.
  final FootingsDesign? footings = reading.footings;
  if (footings != null) {
    for (final FootingResult f in footings.results) {
      out.add(ElementCheck(
        elementId: f.code,
        elementName: 'Footing ${f.code}',
        elementKey: 'Footing {0}',
        elementCode: f.code,
        check: f.bearing,
      ));
      // Whether the pad can be pulled out of the ground. A footing whose lift
      // off nobody checked is not a footing that stays down, and this list is
      // the one place a reader counts what was and was not checked.
      out.add(ElementCheck(
        elementId: f.code,
        elementName: 'Footing ${f.code}',
        elementKey: 'Footing {0}',
        elementCode: f.code,
        check: f.uplift,
      ));
      final FootingEquilibrium? eq = f.equilibrium;
      if (eq == null) {
        out.add(ElementCheck(
          elementId: f.code,
          elementName: 'Footing ${f.code}',
          elementKey: 'Footing {0}',
          elementCode: f.code,
          check: const Check(
            id: 'equilibrium',
            nameKey: 'sliding and overturning',
            verdict: CheckVerdict.notComputed,
            source:
                SourceRef.method('the footing has no equilibrium: no lateral '
                    'case reached it'),
            noteEn:
                'the footing has no equilibrium: no lateral case reached it',
          ),
        ));
        continue;
      }
      out.add(ElementCheck(
        elementId: f.code,
        elementName: 'Footing ${f.code}',
        elementKey: 'Footing {0}',
        elementCode: f.code,
        check: eq.sliding,
      ));
      out.add(ElementCheck(
        elementId: f.code,
        elementName: 'Footing ${f.code}',
        elementKey: 'Footing {0}',
        elementCode: f.code,
        check: eq.overturning,
      ));
    }
  }

  // The columns: the six rows the design already computes for its group card,
  // carried into the shared shape.
  //
  // They were a placeholder per group - "this element's design does not produce
  // its checks in the shared model yet" - while `columnChecks` next door built
  // all six with their values, limits, verdicts and clause references. The
  // verification page read 24 rows of nothing over a column design that had
  // every number in it.
  final columns = reading.columns;
  if (columns != null) {
    // The cap is the bracing answer: table 6-8's lambda limit is read from the
    // state the engineer stated, and a project that never answered it has no
    // cap. This line used to assert it with a `!` on the reading that the groups
    // were empty in that case, and it is not: a project with no bracing answer
    // carries a columns design whose cap is null, and the assertion threw while
    // the assistant screen was building - the whole page died on «no project»
    // because a number it does not need yet was not there.
    final double? lambdaLimit = columns.config.lambdaLimit;
    // Nothing to compare against. The columns are not dropped: a family that
    // vanishes from the list reads as a family that passed, which is the one
    // thing this list must not say. They carry one row that names what is
    // missing, the way every other family does when it computes nothing.
    if (lambdaLimit == null) {
      out.add(ElementCheck(
        elementId: 'columns',
        elementName: trf('Columns', const <String>[]),
        elementKey: 'Columns',
        elementCode: 'columns',
        check: Check(
          id: 'columns_bracing',
          elementId: 'columns',
          nameKey: 'The columns',
          verdict: CheckVerdict.notComputed,
          source: SourceRef.code('6-4-2', page: '6-41'),
          noteEn: enf(
            'the bracing is not stated, so table 6-8\'s slenderness cap is not '
            'read and no column is checked: the state is a claim about the '
            'walls and the five conditions of cl 6-4-2, and it is the '
            'engineer\'s to make',
            const <String>[],
          ),
          noteAr: arf(
            'the bracing is not stated, so table 6-8\'s slenderness cap is not '
            'read and no column is checked: the state is a claim about the '
            'walls and the five conditions of cl 6-4-2, and it is the '
            'engineer\'s to make',
            const <String>[],
          ),
          atMost: false,
          // The answer is two chips on the columns page, one per direction,
          // and the card sends the reader to that card rather than to the page.
          needsInput: 'column.bracing',
        ),
      ));
    }
    // The bracing is stated and the family still has no group: the config is
    // missing a value the design cannot run without. The columns used to vanish
    // from this list right here - bracing answered, the cover not - and a family
    // that vanishes reads as a family that passed, which is the one thing this
    // list must not say. One row per gap, carrying the field that closes it.
    if (lambdaLimit != null && columns.groups.isEmpty) {
      for (final ({ColumnConfigGap field, String message}) g
          in columns.config.gaps) {
        out.add(ElementCheck(
          elementId: 'columns',
          elementName: trf('Columns', const <String>[]),
          elementKey: 'Columns',
          elementCode: 'columns',
          check: Check(
            id: 'columns_${g.field.name}',
            elementId: 'columns',
            nameKey: 'The columns',
            verdict: CheckVerdict.notComputed,
            source: g.field == ColumnConfigGap.cover
                ? const SourceRef.code('4-13', page: '4-72')
                : const SourceRef.method('the materials the design reads'),
            fillInEn: g.message,
            fillInAr: tr(g.message),
            noteEn: enf('no column is designed: {0}', <String>[g.message]),
            noteAr: arf('no column is designed: {0}', <String>[tr(g.message)]),
            // The one place each gap is entered: the cover is read from table
            // 4-13 through the exposure section, and the grades are typed on
            // the slab page.
            needsInput: switch (g.field) {
              ColumnConfigGap.cover => 'cover.section',
              ColumnConfigGap.fcu => 'model.f_cu',
              ColumnConfigGap.fy => 'model.f_y',
            },
          ),
        ));
      }
    }
    if (lambdaLimit != null) {
      for (final group in columns.groups) {
        if (!group.active) continue;
        for (final ColumnCheck row
            in columnChecks(group, lambdaLimit: lambdaLimit)) {
          out.add(ElementCheck(
            elementId: group.code,
            elementName: 'Column ${group.code}',
            elementKey: 'Column {0}',
            elementCode: group.code,
            check: Check(
              // The row's id is what the spec pairs on, and what a reader of the
              // verification tab is looking at. It was dropped when the rows were
              // collected, so every column row arrived with an empty id: the list
              // showed them, and nothing could say which of the six it was.
              id: row.id,
              elementId: group.code,
              nameKey: row.nameEn,
              verdict: row.verdict,
              source: row.source,
              value: row.value,
              limit: row.limit,
              unit: row.unit,
              atMost: row.atMost,
              // The sentence the row carries. It was dropped here, so every
              // column row arrived with no note at all and an Arabic screen
              // printed «ملاحظة هذا الصف غير مترجمة» under nine rows on each of
              // the 24 column groups - 216 rows, all of them with a sentence
              // already written in the engine and an Arabic entry already in the
              // dictionary. The marker was telling the truth about this list, not
              // about the translation.
              noteKey: row.noteKey,
              noteArgs: row.noteArgs,
            ),
          ));
        }
        // The column's own lift-off: the design assumes compression, and this
        // row says out loud that no combination ever asked the other question.
        out.add(ElementCheck(
          elementId: group.code,
          elementName: 'Column ${group.code}',
          elementKey: 'Column {0}',
          elementCode: group.code,
          check: group.uplift,
        ));
        // The case the design moment came from. The space frame names it on
        // every joint and nothing read it, so a column designed by the seismic
        // case printed a moment with no case beside it - the same defect as a
        // number with no clause, one layer up.
        final bool named = group.governingCaseX.isNotEmpty ||
            group.governingCaseY.isNotEmpty;
        final String both = group.governingCaseY.isEmpty ||
                group.governingCaseY == group.governingCaseX
            ? group.governingCaseX
            : '${group.governingCaseX} + ${group.governingCaseY}';
        out.add(ElementCheck(
          elementId: group.code,
          elementName: 'Column ${group.code}',
          elementKey: 'Column {0}',
          elementCode: group.code,
          check: Check(
            id: 'column_governing_case',
            elementId: group.code,
            nameKey: 'The case that governs this column',
            verdict: named ? CheckVerdict.pass : CheckVerdict.notComputed,
            source: const SourceRef.code('3-2-1-1', page: '3-2'),
            fillInEn: named ? both : '',
            fillInAr: named ? both : '',
            noteEn: named
                ? 'the largest moment over every case the frame solved, and the '
                    'case that produced it: the design moment is that one'
                : 'no lateral case reached this column, so the design fell back '
                    'to the plane frame and the moment carries no case name',
            // The Arabic slot held the English sentence, so an Arabic page
            // printed English on 24 column rows - and it looked translated
            // because the slot was filled.
            noteAr: named
                ? 'أكبر عزم في كل الحالات اللي الإطار حلها، والحالة اللي طلّعته: '
                    'عزم التصميم هو ده'
                : 'مفيش حالة أفقية وصلت للعمود ده، فالتصميم رجع للإطار المستوي '
                    'والعزم مالوش اسم حالة',
          ),
        ));
      }
    }
  }

  // The frame: the lateral analysis every number above sits on. It ran, and
  // none of it reached this list - a building whose storey forces do not add up
  // to its base shear read as a building with nothing to check.
  final LateralCases lateral = reading.lateralCases;
  if (lateral.isEmpty) {
    out.add(ElementCheck(
      elementId: 'frame',
      elementName: 'Frame',
      elementKey: 'Frame {0}',
      elementCode: '1',
      check: Check(
        id: 'lateral_cases',
        elementId: 'frame',
        nameKey: 'The lateral cases',
        verdict: CheckVerdict.notComputed,
        source: const SourceRef.method('the seismic run'),
        fillInEn: lateral.reason ?? 'a seismic run for this building',
        needsInput: 'seismic.cases',
        // Both limbs, from the dictionary: a row that fills only the English
        // one prints its reason in English on an Arabic page.
        fillInAr: tr(lateral.reason ?? 'a seismic run for this building'),
        noteEn: lateral.reason ?? 'the project has no usable seismic run',
      ),
    ));
  } else {
    final double sumKN = lateral.cases.first.storeyForcesKN
        .fold<double>(0, (double a, double b) => a + b);
    final double? baseKN = lateral.baseShearKN;
    // 1e-6 kN is a floating-point tolerance, not an engineering one: the sum
    // and the base shear are the same arithmetic in a different order, so a gap
    // here is the last bits of a double and nothing else. It is not a margin to
    // widen when a building "nearly" closes - a real gap is a failure, and the
    // number printed beside it is what says how big.
    final bool closes = baseKN != null && (sumKN - baseKN).abs() < 1e-6;
    out.add(ElementCheck(
      elementId: 'frame',
      elementName: 'Frame',
      elementKey: 'Frame {0}',
      elementCode: '1',
      check: Check(
        id: 'lateral_equilibrium',
        elementId: 'frame',
        // A consistency row, and it says so in its own name. The two numbers
        // come from the same run, so this row can only fail when the run stops
        // adding up: it is not a verdict on the frame's strength, and a reader
        // who took a green row here for "the frame is fine" would be reading a
        // guarantee the row never made.
        nameKey: 'Consistency: the storey forces add up to the base shear',
        verdict: baseKN == null
            ? CheckVerdict.notComputed
            : (closes ? CheckVerdict.pass : CheckVerdict.fail),
        source: const SourceRef.method('the storey forces the run delivers'),
        value: sumKN,
        limit: baseKN,
        unit: 'kN',
        atMost: false,
        fillInEn: baseKN == null ? 'the design base shear' : '',
        fillInAr: baseKN == null ? tr('the design base shear') : '',
        noteEn: closes
            ? 'the storey forces sum to the base shear: the analysis closes'
            : 'the storey forces do not sum to the base shear: every number '
                'carried from this run is suspect',
        noteAr: closes
            ? 'قوى الأدوار بتجمع على قاعدة القص: التحليل بيقفل'
            : 'قوى الأدوار مش بتجمع على قاعدة القص: كل رقم جاي من الرن ده '
                'مشكوك فيه',
      ),
    ));
  }

  // The frames the grid draws, against the frames the project says resist.
  //
  // One number for both directions was a number read twice: a building braced
  // in X and not in Y said "3 frames" and passed both rows, and the row that
  // should have said "Y has four lines and three resisting" said nothing at
  // all. The two directions are two rows because the grid differs between them
  // and the engineer's count is now per direction too.
  final BuildingModel? bm = reading.model;
  final Project? pr = reading.project;
  if (bm != null && pr != null) {
    final LateralGrid grid = lateralGridOf(bm);
    for (final ({String dir, bool alongX, int lines}) d
        in <({String dir, bool alongX, int lines})>[
      (dir: 'X', alongX: true, lines: grid.framesAlongX),
      (dir: 'Y', alongX: false, lines: grid.framesAlongY),
    ]) {
      final int? stated = framesInDirectionOf(pr, alongX: d.alongX);
      final int missing = stated == null ? 0 : d.lines - stated;
      out.add(ElementCheck(
        elementId: 'frame',
        elementName: 'Frame',
        elementKey: 'Frame {0}',
        elementCode: 'frame',
        check: Check(
          id: 'frames_resisting_${d.dir.toLowerCase()}',
          elementId: 'frame',
          nameKey: d.dir == 'X'
              ? 'Frames resisting in X, of the lines the grid draws'
              : 'Frames resisting in Y, of the lines the grid draws',
          verdict: stated == null
              ? CheckVerdict.notComputed
              : (missing <= 0 ? CheckVerdict.pass : CheckVerdict.fail),
          source: const SourceRef.method('the grid, and the count the engineer states'),
          value: stated?.toDouble(),
          limit: d.lines.toDouble(),
          unit: 'frames',
          atMost: false,
          // No screen writes these two counts (the keys
          // `framesInDirectionX/Y` have no writer in lib/), so the card names
          // them and offers no button: a gap the app cannot close is still a
          // gap, and it is printed rather than dropped.
          needsInput: stated == null
              ? (d.alongX ? 'frame.resistingX' : 'frame.resistingY')
              : '',
          fillInEn: stated == null
              ? 'the number of frames resisting in this direction'
              : '',
          fillInAr: stated == null
              ? tr('the number of frames resisting in this direction')
              : '',
          noteKey: d.dir == 'X'
              ? 'The grid draws {0} lines in X and {1} of them resist: {2} are not part of the lateral system in this direction.'
              : 'The grid draws {0} lines in Y and {1} of them resist: {2} are not part of the lateral system in this direction.',
          noteArgs: <String>[
            '${d.lines}',
            '${stated ?? 0}',
            '${missing < 0 ? 0 : missing}',
          ],
        ),
      ));
    }
  }

  // The frame's joint rows: the nine of 6-8-2-1, 6-8-2-3-2 and 6-8-2-2-3.
  //
  // The frame sat on this list as three lateral rows and nothing else, so the
  // clauses its page checks - the geometry of the frame, the four conditions on
  // the column of the joint, the nine of the limited grade - were nowhere here.
  // The rows are the page's own, stored when the page designed the frame: not a
  // second design run inside a board, and not a second verdict. The state is
  // the state the page gave the row.
  //
  // A frame page that has not been opened stores nothing, and the row says so
  // and names the page. Absent is not zero and it is not a pass.
  if (pr != null) {
    final FrameJointsResult? stored = FrameJointsResult.read(pr);
    if (stored == null || stored.rows.isEmpty) {
      final bool stale = FrameJointsResult.hasStaleResult(pr);
      out.add(ElementCheck(
        elementId: 'frame',
        elementName: 'Frame',
        elementKey: 'Frame {0}',
        elementCode: 'frame',
        check: Check(
          id: 'joint_rows',
          elementId: 'frame',
          nameKey: 'The frame joints, the clauses of 6-8-2',
          verdict: CheckVerdict.notComputed,
          source: const SourceRef.code('6-8-2', page: 'p.6-81'),
          fillInEn: 'the frame page, which designs the frame and its joints',
          fillInAr: tr('the frame page, which designs the frame and its joints'),
          noteEn: stale
              ? 'the frame has changed since its joints were checked: rows kept '
                    'from the frame it was would describe a frame that is not '
                    'this one, so they are not printed'
              : 'the frame has not been designed on its page, and its joint rows '
                    'are made there',
          noteAr: stale
              ? tr('the frame has changed since its joints were checked: rows '
                    'kept from the frame it was would describe a frame that is '
                    'not this one, so they are not printed')
              : tr('the frame has not been designed on its page, and its joint '
                    'rows are made there'),
        ),
      ));
    } else {
      for (final Check c in frameChecks(stored.rows, elementId: 'frame')) {
        out.add(ElementCheck(
          elementId: 'frame',
          elementName: 'Frame',
          elementKey: 'Frame {0}',
          elementCode: 'frame',
          check: c,
        ));
      }
    }
  }

  // The beams: one list per line, built by `beamRowsFor` - the same function
  // the beam page renders and its verdict card counts. The page and this list
  // were two builders, so the tab could list nine rows while the page showed a
  // failure the nine did not contain; a row added to one was invisible to the
  // other. One builder, called from both. Two builders also leave state that
  // one reads and the other does not, which is how a test that passed alone
  // failed in the suite.
  for (final ({BeamLine line, BeamLineDesign design}) beam in reading.beams) {
    if (beam.design.design.result == null) continue;
    final String name = beam.line.lineName ?? beam.line.name;
    for (final Check c in beamRowsFor(beam.design, name)) {
      out.add(ElementCheck(
        elementId: name,
        elementName: trf('beam {0}', <String>[name]),
        // The row's kind, so a count of beams is a count of beams. Without it
        // the dashboard's "Beams" line counted rows whose key was 'Beam {0}'
        // and found none: 42 beam checks sat under a card that said the beams
        // were not computed, and the board's headline 81 % was one of them.
        elementKey: 'Beam {0}',
        elementCode: name,
        check: c,
      ));
    }
  }

  // The slabs: clause 6-2-1-2-3's rows, made by the panel's own design. The
  // top mesh is the first of them, and it is the one that matters most: a
  // 180 mm panel was designed, its mesh was computed, and no row carried it -
  // so the panel read green with no top mesh placed at all.
  final SlabPanels? slabs = reading.slabs;
  if (slabs != null) {
    // Item 3 of 6-2-1-2-3 compares two spans that are ADJACENT in the direction
    // of the cut; the panel beside this one is found on the grid the panels
    // carry, in slab_panels_for_model. An edge bay has none, and that is passed
    // as null rather than as the other direction of the same panel - the two are
    // not adjacent, and comparing them made a 5 x 6 bay read as exactly 20 %
    // apart by construction and a 5 x 7 bay refuse a cut the clause allows.
    for (final SlabPanel panel in slabs.panels) {
      for (final Check check in slabClauseChecks(
        panel.design,
        elementId: panel.id,
        tensionZoneEndMm: reading.tensionZoneEndMm,
        adjacentSpanMm: adjacentSpanAlongCutMm(slabs.panels, panel),
      )) {
        out.add(ElementCheck(
          elementId: panel.id,
          elementName: 'Slab ${panel.id}',
          elementKey: 'Slab {0}',
          elementCode: panel.id,
          check: check,
        ));
      }
    }
  }

  // The shrinkage and temperature steel, as a row of its own for every slab.
  //
  // It was inside "the minimum steel" and nowhere else, so an element that
  // never applied the clause read exactly like one that did. The panel's mesh
  // is decided once, by [slabShrinkageMesh], and the row carries that area: the
  // drawing, the bar table and this verdict read one answer. The row used to
  // pass `PlacedSteel.none` by hand while the plate drew the mesh, so a panel
  // with Ø8@200 on the drawing read `not computed` on the board.
  if (slabs != null) {
    final SlabShrinkage which =
        reading.slabOnGround ? SlabShrinkage.onGround : SlabShrinkage.suspended;
    for (final SlabPanel panel in slabs.panels) {
      final ({
        double diaMm,
        double spacingMm,
        double areaMm2,
        double requiredMm2PerMetre,
      })? mesh = slabShrinkageMesh(
        which: which,
        fcu: reading.grades.fcu,
        fy: reading.grades.fy,
        thicknessMm: panel.design.thickness,
      );
      out.add(ElementCheck(
        elementId: panel.id,
        elementName: trf('slab {0}', <String>[panel.id]),
        elementKey: 'Slab {0}',
        elementCode: panel.id,
        check: slabShrinkageCheck(
          elementId: panel.id,
          which: which,
          fcu: reading.grades.fcu,
          fy: reading.grades.fy,
          thicknessMm: panel.design.thickness,
          placed: mesh == null
              ? const PlacedSteel.none(kNoExtentNote)
              : PlacedSteel.area(mesh.areaMm2),
        ),
      ));
    }
  }

  // The slab's crack width: cl. 4-3-2 p.4-66 and Eq 4-83 to 4-85 p.4-67, on
  // every panel. The clause carries no exemption - not for a thickness above
  // 160 mm, not for exposure section 3 or 4, not for a live load above 5, not
  // for fy above 420 - so a slab with no crack row is a slab the app never
  // checked. The row is the beam's own card on a one-metre strip, so the two
  // elements cannot word the same clause two ways.
  if (slabs != null) {
    final ExposureSection? crackSection = projectExposureSection(reading.project);
    for (final SlabPanel panel in slabs.panels) {
      for (final Check c in slabCrackChecks(
        panel.design,
        section: crackSection,
        elementId: panel.id,
      )) {
        out.add(ElementCheck(
          elementId: panel.id,
          elementName: trf('slab {0}', <String>[panel.id]),
          elementKey: 'Slab {0}',
          elementCode: panel.id,
          check: c,
        ));
      }
    }
  }

  // The footings: 6-7-1 item 3, 0.10 per cent of the gross section and not
  // less than 20 per cent of the main steel. The engine applies it inside the
  // minimum-steel clamp, where a reader cannot tell it from the moment steel -
  // so it gets a row of its own, with the two numbers the clamp compared.
  if (footings != null) {
    for (final FootingResult f in footings.results) {
      final double weaker = f.asB < f.asL ? f.asB : f.asL;
      final double main = f.asB > f.asL ? f.asB : f.asL;
      out.add(ElementCheck(
        elementId: f.code,
        elementName: trf('footing {0}', <String>[f.code]),
        elementKey: 'Footing {0}',
        elementCode: f.code,
        check: footingShrinkageCheck(
          elementId: f.code,
          providedMm2PerMetre: weaker,
          thicknessMm: f.thicknessMm,
          mainSteelMm2PerMetre: main,
        ),
      ));
    }
  }

  return out;
}
