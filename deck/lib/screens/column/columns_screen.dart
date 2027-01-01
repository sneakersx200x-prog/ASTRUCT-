// The columns screen: one page, two questions, the same rows.
//
// It used to be two files. `lib/screens/column/columns_screen.dart` was the one
// routes.dart imports and the nav opens: every column of the open project,
// designed by the column engine from the project's own grades, floors and
// effective-length factor. `lib/screens/columns_screen.dart` was the other one:
// not imported by lib at all, opened by nothing, and driven by two tests - and
// it held the one question the live page did not ask.
//
// The engine designs, and a design's own rows all pass because it grows the
// section until they do - a page of green says nothing about a section somebody
// drew. An engineer arrives with a 300 square and asks whether it holds. That is
// the second mode here, on the same page, on the same rows: the section comes
// from the engine in one mode and from him in the other, and the clauses below
// are the same clauses either way.
//
// The page holds no numbers of its own. The design is `modelColumnDesign(model,
// config)` in the engine mode and `checkSection` in his, the config is read from
// the project, and a value the project does not hold stops the design with the
// sentence that names it rather than being filled in with a default. The three
// states are printed apart, as on the footings page:
//   the design did not run - the sentence that says which input stopped it;
//   columns the frame never reached - named, not designed on a zero moment;
//   rows - one per column group, each carrying its own section and steel.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../engine/design/column/column_checks.dart';
import '../../engine/design/column/column_engine.dart';
import '../../engine/design/misc/frame3_for_model.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/design/column/effective_length.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/results/check.dart';
import '../../l10n/l10n.dart';
import '../../painters/column_section_painter.dart';
import '../../painters/column_sketch_painter.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/check_row.dart';
import '../../widgets/section_card.dart';
import '../../widgets/gap_name.dart';
import '../../engine/input/tools/number_input.dart';

/// Which question the page is answering.
enum _Mode { engine, section }

class ColumnsScreen extends StatefulWidget {
  const ColumnsScreen({super.key, this.design, this.gaps, this.config});

  /// The design, when a test gives it. Null builds it from the open project.
  final ColumnsDesign? design;

  /// The model inputs the project is missing, when a test gives them.
  final List<String>? gaps;

  /// The config, when a test gives it instead of a project.
  final ColumnsConfig? config;

  @override
  State<ColumnsScreen> createState() => _ColumnsScreenState();
}

/// One end case, as a row the reader can read from its first word.
class _CaseRow extends StatelessWidget {
  const _CaseRow({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? t.blue.withValues(alpha: 0.14) : t.surfaceAlt,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: selected ? t.blue : t.borderStrong),
          borderRadius: BorderRadius.circular(8),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(selected ? Icons.check_circle : Icons.circle_outlined,
                    size: 18, color: selected ? t.blue : t.faint),
                const SizedBox(width: 8),
                Expanded(
                  child: BidiText(label,
                      style: ts(context, size: 12, height: 1.45)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColumnsScreenState extends State<ColumnsScreen> {

  /// The section check the page last drew, and the key it was made under.
  int _checkKey = -1;
  SectionCheck? _check;
  String? _pickedBarGroup;
  int? _pickedBar;

  _Mode _mode = _Mode.engine;

  /// The engineer's own section: the grades and the two dimensions he states.
  /// They are the project's, not the page's - see [didChangeDependencies].
  late final TextEditingController _fcu = TextEditingController();
  late final TextEditingController _fy = TextEditingController();
  late final TextEditingController _b = TextEditingController(text: '300');
  late final TextEditingController _h = TextEditingController(text: '300');

  /// The project module the four numbers live in.
  static const String _module = 'columns';

  /// True once the fields have been read back from the project.
  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void dispose() {
    _fcu.dispose();
    _fy.dispose();
    _b.dispose();
    _h.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final Project? p = context.app.project;
    // A config given by a test carries its own grades, and the boxes have to
    // say which numbers the rows are judged on: a box that is empty over a
    // page of verdicts reads as a check made on nothing.
    final ColumnsConfig? given = widget.config;
    if (given != null) {
      if (_fcu.text.isEmpty && given.fcu != null) _fcu.text = _spell(given.fcu!);
      if (_fy.text.isEmpty && given.fy != null) _fy.text = _spell(given.fy!);
    }
    if (p == null) return;
    // The grades are this page's when he stated them here, and the building's
    // own when he did not - so the check opens on this project's concrete and
    // not on a 30 the app chose. Nothing is written on open: a field that opens
    // on a number nobody typed must not put that number in the project. It used
    // to, and 30/420 reached the project before anyone had read the page.
    final double? fcu =
        p.maybeNumber(_module, 'fcu') ?? p.value<num>('slab', 'fcu')?.toDouble();
    final double? fy =
        p.maybeNumber(_module, 'fy') ?? p.value<num>('slab', 'fy')?.toDouble();
    if (fcu != null) _fcu.text = _spell(fcu);
    if (fy != null) _fy.text = _spell(fy);
    final double? b = p.maybeNumber(_module, 'b');
    final double? h = p.maybeNumber(_module, 'h');
    if (b != null) _b.text = _spell(b);
    if (h != null) _h.text = _spell(h);
    // The mode the page opens on is the project's, like the four numbers above
    // it. It used to live in the page's own state: a reader who chose "I have a
    // section" and came back found the page on the engine's mode again, with
    // the section he stated judged by a design he did not ask for.
    final num? mode = p.maybeNumber(_module, 'mode');
    if (mode != null) {
      _mode = mode.round() == 1 ? _Mode.section : _Mode.engine;
    }
  }

  static String _spell(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  double? _v(TextEditingController c) =>
      parseFieldNumber(c.text.trim().replaceAll(',', '.'));


  /// The column as the inputs describe it, before the design runs.
  ///
  /// The page drew nothing at all until the design existed, so a project with a
  /// grid and no materials opened on a card and no shape: the reader could not
  /// tell a page waiting for him from a page with nothing on it. The sketch is
  /// the size the model holds, with the bars and the cover left to the design
  /// and said so under the section.
  Widget? _sketch(BuildContext context, AppTokens t, Project? project) {
    final double? sideM = project?.maybeNumber('model', 'columnSideM');
    if (sideM == null || sideM <= 0) return null;
    final double sideMm = sideM * 1000;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        // Tall enough for the section, its two dimensions and the line under
        // them: at 190 the call ran into the dimension.
        height: 235,
        child: CustomPaint(
          painter: ColumnSketchPainter(
            bMm: sideMm,
            hMm: sideMm,
            coverMm: null,
            callLabel:
                '${tr('from the inputs')} · ${tr('the size')} '
                '${sideMm.round()} · ${tr('the bars and the cover come with the design')}',
            tokens: t,
            fontFamily: DefaultTextStyle.of(context).style.fontFamily ??
                Theme.of(context).textTheme.bodyMedium?.fontFamily ??
                'Inter',
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  /// How many columns the design holds, or why it holds none.
  ///
  /// The subtitle printed `0 columns` for every state that was not a design
  /// with rows - not asked for yet, being computed, and a design that came back
  /// empty - and a reader takes a zero as a fact about the building. The design
  /// already knows why it is empty: [ColumnsDesign.whyEmptyReasons] names the
  /// exit, in order, as dictionary keys with their slots. This page prints that
  /// and does not keep a second list of its own.
  String _columnsLine(ColumnsDesign? design, AppState app) {
    if (design == null) {
      return app.computingColumns
          ? tr('Computing')
          : tr('the column design did not run');
    }
    if (design.activeColumns > 0) {
      return '${design.activeColumns} ${tr('columns')}';
    }
    final List<({String key, List<String> args})> reasons =
        design.whyEmptyReasons;
    if (reasons.isEmpty) return tr('0 columns');
    return reasons
        .map((({String key, List<String> args}) r) => trf(r.key, r.args))
        .join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;
    final List<String> missing = widget.gaps ?? app.modelGaps;

    final ProjectInputs inputs = ProjectInputs(
      project: project,
      beamWidthMm: (model?.beamWidthM ?? 0.25) * 1000,
      columnLeastDimensionMm: (model?.columnSideM ?? 0.3) * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);

    // The building's own config, in both modes: one set of grades, one cover,
    // one floor count, one pair of heights. The two modes differ in where the
    // section comes from, not in which building it is for.
    ColumnsConfig building({double? fcu, double? fy}) => columnsConfigOf(
      model: model,
      project: project,
      fcu: fcu,
      fy: fy,
    );

    final ColumnsConfig engineConfig = widget.config ?? building(
      fcu: grades.fcu,
      fy: grades.fy,
    );

    // The design the engine mode shows: what a test gave, else the project's
    // model, else - with a config but no project - the sheet's own building.
    // No project, no design. The screen used to fall back to the workbook's
    // frozen cells here, which is a design of another building shown as this
    // one's. Null reaches the "No project open" card below, which names it.
    // The project's own lateral cases, from the one place that builds them.
    final List<LateralCase> lateralCases = lateralCasesOf(project, model: model).cases;
    final ColumnsDesign? design = widget.design ??
        (model != null
            ? app.columnsDesignFor(engineConfig)
            : null);

    final bool section = _mode == _Mode.section;
    // A config given by a test is the whole config, grades and ends included:
    // it stands in for the project, so the four fields do not also decide it.
    final ColumnsConfig sectionConfig = widget.config ??
        building(fcu: _v(_fcu), fy: _v(_fy));
    // Null is a field nobody wrote, and it is handed on as null: a 0 by 0
    // section is a section somebody entered, and the refusal must not blame
    // the engineer for a number he never typed.
    // The section is checked against the project's own design: the reactions
    // and moments come from its frame, not from the workbook's frozen cells.
    // No project, no check - the refusal names it.
    // The check designs the building twice - once plain, once with the section
    // he typed - and a rebuild that changed nothing used to design it twice
    // again. It is kept against everything it depends on, so a rebuild with no
    // change costs nothing and a change costs the two passes once.
    final int checkKey = Object.hash(
      app.revision.value,
      app.valueRevision.value,
      _b.text,
      _h.text,
      _fcu.text,
      _fy.text,
      _mode.index,
    );
    if (checkKey != _checkKey) {
      _checkKey = checkKey;
      _check = null;
    }
    final SectionCheck check = _check ??= checkSection(
      bMm: _v(_b),
      hMm: _v(_h),
      config: sectionConfig,
      // The section is checked against the project's own design, and that
      // design may still be running off the main isolate: until it lands there
      // is nothing to check the section against, and asking here would run the
      // whole chain on the frame that is drawing the page.
      designWith: (model == null || design == null)
          ? null
          // The settled door, the same one the table above is printed from: a
          // section the engineer types is checked against the design the page
          // shows, not against one pass of a frame that was never re-solved.
          : (Map<String, double> overrides) => modelColumnDesignSettled(
                model,
                lateralCases,
                sectionConfig,
                overrides: overrides,
              ),
    );

    final List<Widget> body = <Widget>[];
    if (!section) {
      // The end case, before anything the design prints.
      //
      // Without it the engine has no effective length, so it refuses - and the
      // refusal was the whole page: no columns, and every page below it (the
      // footings, the checks, the quantities) waiting on a design that never
      // ran. The key it writes is the one `columnsConfigOf` and the footings
      // page already read; what was missing was a door to it.
      body.add(_endCaseCard(context, t));
      // One key for the pair of directions: the card asks cl 6-4-2's question
      // for X and for Y, and an answer to one of them is not the answer.
      body.add(KeyedSubtree(
        key: const ValueKey<String>('column-bracing'),
        child: _braceCard(context, t, engineConfig),
      ));
      if (design == null) {
        final Widget? sketch = _sketch(context, t, project);
        if (sketch != null) body.add(sketch);
        body.add(project == null
            ? _card(context, t, tr('No project open'),
                tr('Open a project to see its columns'),
                onTap: () => context.app.setNav('projects'))
            : context.app.computingColumns
                ? _card(
                    context,
                    t,
                    tr('Computing'),
                    tr('the columns are being designed; the page fills itself '
                        'when the run finishes'),
                  )
                : _card(
                    context,
                    t,
                    tr('Not computed'),
                    '${tr('the project has no grid yet')}: ${missing.map(gapName).join(' · ')}',
                  ));
      } else if (design.groups.isEmpty && design.refusal != null) {
        // An empty page with no reason reads as "the building has no columns".
        // The design knows why it produced nothing; the card says it.
        final Widget? sketch = _sketch(context, t, project);
        if (sketch != null) body.add(sketch);
        // The reason is a key and its values, so the page says it in its own
        // language. Printed through `tr` alone, a sentence the engine had
        // already filled in came out in English in a red box on an Arabic page.
        body.add(_card(
          context,
          t,
          tr('Not computed'),
          design.refusalArgs.isEmpty
              ? tr(design.refusal!)
              : trf(design.refusal!, design.refusalArgs),
        ));
      } else {
        body.addAll(_engineBody(context, t, design));
      }
    } else if (!check.buildable) {
      body.add(_card(
        context,
        t,
        tr('CHECKS'),
        check.refusalArgs.isEmpty
            ? tr(check.refusal!)
            : trf(check.refusal!, check.refusalArgs),
      ));
    } else {
      final List<ColumnGroupResult> groups =
          check.groups.where((ColumnGroupResult g) => g.active).toList();
      if (groups.isEmpty) {
        // An empty group list is not the same sentence as missing grades. The
        // card printed "the grades are not stated" whatever the reason, so a
        // project whose grades were entered and whose design was refused for
        // the exposure section was told its grades were missing - a wrong
        // sentence about a right number. The design's own list of what it is
        // missing is the sentence; the grades line is only for the case it
        // names.
        final List<({ColumnConfigGap field, String message})> designGaps =
            design?.config.gaps ??
                const <({ColumnConfigGap field, String message})>[];
        body.add(_card(
          context,
          t,
          tr('CHECKS'),
          designGaps.isNotEmpty
              ? designGaps.map((g) => tr(g.message)).join('; ')
              : tr('No design: the grades are not stated'),
        ));
      } else {
        body.addAll(<Widget>[
          _sectionVerdictCard(context, check),
          const SizedBox(height: 12),
          for (final ColumnGroupResult g in groups) ...<Widget>[
            _groupCard(context, sectionConfig, g,
                engineSection: check.engineSections[g.code]),
            const SizedBox(height: 12),
          ],
        ]);
      }
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The columns'),
          subtitle: section
              ? tr('The engine sizes the section, or you do and the rows judge it')
              : '${engineConfig.nFloors} ${tr('floors')} · '
                  '${_columnsLine(design, app)}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _modeButton('The engine picks the section', _Mode.engine),
                  const SizedBox(width: 8),
                  _modeButton('I have a section', _Mode.section),
                ],
              ),
              const SizedBox(height: 12),
              if (!section) ...<Widget>[
                _line(context, t, tr('Concrete fcu'),
                    engineConfig.fcu == null
                        ? tr('not entered')
                        : '${engineConfig.fcu} MPa'),
                _line(context, t, tr('Steel fy'),
                    engineConfig.fy == null
                        ? tr('not entered')
                        : '${engineConfig.fy} MPa'),
                _line(
                  context,
                  t,
                  tr('Effective length factor ke'),
                  engineConfig.keManual == null
                      ? tr('from the end-case tables')
                      : engineConfig.keManual!.toStringAsFixed(2),
                ),
              ] else ...<Widget>[
                Row(
                  children: <Widget>[
                    _field(_fcu, 'fcu (MPa)', 'fcu'),
                    const SizedBox(width: 12),
                    _field(_fy, 'fy (MPa)', 'fy'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    _field(_b, 'Width B (mm)', 'b'),
                    const SizedBox(width: 12),
                    _field(_h, 'Depth H (mm)', 'h'),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...body,
      ],
    );
  }

  /// The engine mode's cards: what stopped it, what it could not reach, the
  /// project's table and totals, and then the clauses of every group.
  List<Widget> _engineBody(BuildContext context, AppTokens t, ColumnsDesign d) {
    final ColumnsConfig c = d.config;
    return <Widget>[
      // Whether the frame was solved until the sections stopped moving. A
      // section from a frame that was never re-solved is a number, not a
      // design: the page says which of the two it is showing, and how many
      // times it solved the frame to get there.
      _card(
        context,
        t,
        d.frameSettled ? tr('Settled') : tr('Not settled'),
        d.frameSettled
            ? trf('the frame was solved {0} time(s) and the sections stopped '
                'moving: these are a fixed point', <String>['${d.framePasses}'])
            : trf('the frame was solved {0} time(s) and the sections were '
                'still moving: the last pass is not a fixed point',
                <String>['${d.framePasses}']),
      ),
      const SizedBox(height: 14),
      if (c.keMarkTemplate != null) ...<Widget>[
        _card(
          context,
          t,
          tr('Review'),
          // Through the dictionary, with the numbers as arguments: the sentence
          // is a key with three placeholders, and the engine's own copy of it
          // has the numbers substituted in, which is a key the dictionary does
          // not hold - that was an English paragraph on an Arabic page.
          trf(c.keMarkTemplate!, c.keMarkArgs ?? const <String>[]),
        ),
        const SizedBox(height: 14),
      ],
      // The bracing the design was read on: which direction was not stated, or
      // which of the two directions the one H0 came from. The engine has
      // carried the sentence since the bracing was made a question; nothing
      // printed it, so a column designed on the unbraced table said nothing
      // about it on the page the engineer reads.
      if (c.braceNoteKey != null) ...<Widget>[
        _card(
          context,
          t,
          // Not «Bracing» again: this card is the answer the design could not
          // read, and a page with two cards of one name reads as a card
          // printed twice.
          tr('Bracing, and what it could not read'),
          trf(
            c.braceNoteKey!,
            <String>[for (final String a in c.braceNoteArgs) tr(a)],
          ),
        ),
        const SizedBox(height: 14),
      ],
      // The card is the route's own answer, and a route that could not run
      // says what it is waiting for: a card that vanishes when alpha is
      // missing reads as a screen that does nothing.
      if (c.effectiveLength.ratio != null) ...<Widget>[
        _card(
          context,
          t,
          tr('Effective length'),
          c.effectiveLengthGeneralComparison == null
              ? tr('not computed: the general route needs alpha at the base '
                  'and at the top, Eq 6-35')
              // Both routes, and which one the design is on, with the reason.
              // The two are alternatives, not two halves of one answer: the
              // page permits the tables for ordinary buildings (item 3 on
              // p.6-45) and gives the equations of 6-33 and 6-34 for the pairs
              // they do not print. Nothing on the page says take the smaller of
              // the two, and taking it would be a choice for the lighter column
              // dressed up as the code's.
              : trf('the table {0} · the general route {1} · the design is on '
                  'the {2}', <String>[
                  c.effectiveLength.ratio!.toStringAsFixed(2),
                  c.effectiveLengthGeneralComparison!.ratio!.toStringAsFixed(2),
                  tr(c.effectiveLength.source == kEffectiveLengthTableBraced ||
                          c.effectiveLength.source == kEffectiveLengthTableUnbraced
                      ? 'table, which the page permits for ordinary buildings '
                          '(item 3, p.6-45)'
                      : 'general route, because the table prints no cell for '
                          'this pair of ends'),
                ]),
        ),
        const SizedBox(height: 14),
      ],
      if (d.effectiveLengthRefused) ...<Widget>[
        _card(context, t, tr('Not computed'),
            tr(c.effectiveLength.refusalKey ?? kEffectiveLengthUnstated)),
        const SizedBox(height: 14),
      ],
      // The bracing is not stated: the slenderness cap is the table's, the
      // table needs the answer, and no group is designed on a guessed one.
      if (d.slendernessCapUnstated && !d.effectiveLengthRefused) ...<Widget>[
        _card(
          context,
          t,
          tr('Not computed'),
          trf(kEffectiveLengthBracingUnstated,
              <String>[c.braceNoteArgs.join(' و ')]),
        ),
        const SizedBox(height: 14),
      ],
      if (d.unanalysed.isNotEmpty) ...<Widget>[
        _card(
          context,
          t,
          tr('No design for these columns'),
          '${tr('the frame analysis did not reach them')}: ${d.unanalysed.join(' · ')}',
        ),
        const SizedBox(height: 14),
      ],
      if (d.groups.isNotEmpty) ...<Widget>[
        // The verdict belongs above the table, because the table is what the
        // page opens on: the check page had the card and the design page - the
        // one an engineer actually lands on - printed a table of rows and left
        // the sum to the reader. A red row under a heading that says the
        // section was designed is the defect the card exists to stop.
        _sectionVerdictCard(context, SectionCheck(design: d)),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('The design'),
          subtitle: '${d.groups.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _header(context, t),
              for (final ColumnGroupResult g in d.groups) _tableRow(context, t, g, c),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: tr('Totals'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _line(context, t, tr('Concrete'),
                  '${d.concreteM3.toStringAsFixed(2)} m³'),
              _line(context, t, tr('Steel'), '${d.steelT.toStringAsFixed(3)} t'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final ColumnGroupResult g in d.groups) ...<Widget>[
          _groupCard(context, c, g),
          const SizedBox(height: 12),
        ],
      ],
    ];
  }

  /// The four cases of p.6-45, as chips, written to the project's own key, and
  /// under them the page's item ب asked as its own question: a base not designed
  /// for moment puts alpha at 10 at that end whatever case the end carries.
  ///
  /// The footing is not a fifth case. A case says what the members at the end
  /// are; the footing question says what the thing under the column was designed
  /// for, and the page gives it a number of its own. A chip that mixed the two
  /// gave alpha = 1 - the shortest effective length and the lightest column - to
  /// an engineer who read "base not designed to resist moments" as the worst end
  /// and picked it for that.
  Widget _endCaseCard(BuildContext context, AppTokens t) {
    final Project? p = context.app.project;
    final int? current = p?.maybeNumber('model', 'columnEndCase')?.round();
    final bool? base = p?.maybeBool('column', 'baseMomentDesigned');
    Widget chip(String key, String label, bool selected, Future<void> Function() onPick,
            {double maxWidth = 240}) =>
        ChoiceChip(
          key: ValueKey<String>(key),
          // Two lines, never an ellipsis: the four cases are read to be chosen
          // between, and a chip cut at "resist mo…" is a chip the engineer
          // cannot choose from. A constrained width lets the label wrap inside
          // the chip instead of running off it.
          // BidiText, because the head's rule is that a clause number stays on
          // the side of the sentence it belongs to - and a case label carries
          // numbers ("6-10-1", "0.05"). The width lets it wrap instead of being
          // cut: a chip cut at "resist mo…" is a chip nobody can choose from.
          // The chip is as wide as the card, never wider: a label that runs
          // past it is clipped at its start in RTL, and a case cut at its first
          // word cannot be chosen between. The width is the card's, less the
          // chip's own padding.
          // A SizedBox, not a ConstrainedBox: a chip sizes to its label's
          // INTRINSIC width, and an intrinsic width ignores a max constraint -
          // which is why the label stayed on one line and was clipped at its
          // start in RTL. A fixed width is the width the chip measures.
          label: SizedBox(
            width: maxWidth,
            child: BidiText(
              tr(label),
              maxLines: 6,
              overflow: TextOverflow.visible,
              style: ts(context, size: 11.5),
            ),
          ),
          selected: selected,
          onSelected: (_) async {
            await onPick();
            if (mounted) setState(() {});
          },
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        title: tr('Column end case'),
        subtitle: tr(
            'tables 6-10-1-a and 6-10-1-b, p.6-45: the ratio follows the two ends, the top end in the rows and the bottom end in the columns'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Four rows, not four chips. A chip sizes to its label's
            // intrinsic width, and the label of a case is a sentence: the chip
            // measured it on one line and clipped the first words off in RTL,
            // whatever constraint the label was given. A row is as wide as the
            // card, so the sentence wraps and is read from its first word.
            for (final ColumnEndCase c in ColumnEndCase.values)
              _CaseRow(
                key: ValueKey<String>('end-case-${c.number}'),
                label: tr(c.label),
                selected: current == c.number,
                onTap: () async {
                  await context.app.writeValue(
                      'model', 'columnEndCase', c.number.toDouble());
                  if (mounted) setState(() {});
                },
              ),
            const SizedBox(height: 10),
            // The question and its two answers on one line. A Wrap gave the
            // sentence the whole row and pushed both answers onto a line of
            // their own - one under the other in Arabic, side by side in
            // English, which reads as a layout fault rather than a question.
            Text(tr('footing designed for moments?'),
                style: ts(context, size: 12)),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                chip('base-moment-yes', 'yes', base == true,
                    () => context.app.writeValue(
                        'column', 'baseMomentDesigned', true),
                    maxWidth: 80),
                const SizedBox(width: 6),
                chip('base-moment-no', 'no', base == false,
                    () => context.app.writeValue(
                        'column', 'baseMomentDesigned', false),
                    maxWidth: 80),
              ],
            ),
            const SizedBox(height: 6),
            // Which assumption governed, in the answer's own words. The frame
            // reads this cell and the effective length reads it too, and an
            // unanswered cell is not a third answer: the frame takes it as no
            // while the effective length takes the end case, so the sentence
            // has to say that the two do not agree until it is answered.
            Text(
              tr(base == true
                  ? 'the frame holds the base against rotation: the ground '
                      'column takes a share of V h at the base, and the '
                      'effective length reads the tables'
                  : base == false
                      ? 'the frame leaves the base free to rotate: the ground '
                          'column takes the whole V h at its top, and the '
                          'effective length takes alpha 10 at the base'
                      : 'not answered: the frame reads this as no, so the '
                          'base is free to rotate and the ground column takes '
                          'the whole V h, while the effective length reads the '
                          'end case. Answer it so the two agree'),
              style: ts(context, size: 11),
            ),
          ],
        ),
      ),
    );
  }

  /// The bracing, asked per direction, because cl 6-4-2 is a question about the
  /// walls that carry the horizontal force in a direction - and a building can
  /// have them in X and not in Y. The answer is the project's, in two keys of
  /// its own; a direction nobody answered leaves the state unknown, and the
  /// column is not read from a table on a guess.
  ///
  /// 'Braced' is a claim about the five conditions the clause prints, so the
  /// card carries them: the walls that carry every horizontal force and the
  /// five conditions. Ticking that line is the engineer saying he has looked at
  /// them; the engine will not take the word 'braced' without it.
  Widget _braceCard(BuildContext context, AppTokens t, ColumnsConfig config) {
    final Project? p = context.app.project;
    final int? x = p?.maybeNumber('model', 'columnBraceX')?.round();
    final int? y = p?.maybeNumber('model', 'columnBraceY')?.round();
    final bool conditions = p?.maybeBool('model', 'braceConditions') ?? false;
    // A Wrap, not a Row: a Row with two chips and their label overflows the
    // card on a narrow phone by 17 px, and a chip pushed past the edge is a
    // chip the engineer cannot press. The row takes what is in it instead.
    Widget row(String axis, int? current, String key) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 84,
                child: Text(
                  '${tr('direction')} $axis',
                  style: ts(context, size: 12),
                ),
              ),
              // The row is a Wrap, so the two chips go to the next line rather
              // than run off the card: the Arabic «غير مقيد» is wider than
              // «unbraced», and a Row of fixed parts overflowed it by 17 px at
              // 420 wide. They are direct children - an Expanded inside a Wrap
              // is the ParentDataWidget error this test caught.
              ChoiceChip(
                key: ValueKey<String>('brace-$axis-braced'),
                label: Text(tr('braced')),
                selected: current == 1,
                onSelected: (_) async {
                  await context.app.writeValue('model', key, 1);
                  if (mounted) setState(() {});
                },
              ),
              ChoiceChip(
                key: ValueKey<String>('brace-$axis-unbraced'),
                label: Text(tr('unbraced')),
                selected: current == 2,
                onSelected: (_) async {
                  await context.app.writeValue('model', key, 2);
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        title: tr('Bracing'),
        subtitle: tr(
            'cl 6-4-2, p.6-41: braced is a claim about the walls and five conditions, asked for each direction'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            row('X', x, 'columnBraceX'),
            row('Y', y, 'columnBraceY'),
            // The five conditions cl 6-4-2's 'braced' stands on. The card has
            // always said 'braced is a claim about the walls and five
            // conditions' and never asked for the claim: the flag was read here
            // and written by no control on any screen, so a project that
            // answered both directions was still refused, and the engineer had
            // nowhere to say he had looked.
            InkWell(
              key: const ValueKey<String>('brace-conditions'),
              onTap: () async {
                await context.app
                    .writeValue('model', 'braceConditions', !conditions);
                if (mounted) setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: Checkbox(
                        value: conditions,
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (bool? v) async {
                          await context.app
                              .writeValue('model', 'braceConditions', v ?? false);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tr('the walls carry every horizontal force, and the '
                            'five conditions of cl 6-4-2 hold'),
                        style: ts(context, size: 11.5, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // alpha at each end: Eq [6-35]'s joint stiffness, the number the
            // general route of p.6-44 needs for the pairs of ends the printed
            // tables do not carry. It is written on submit rather than on every
            // keystroke, so a half-typed 1 is not stored as the joint's ratio.
            for (final (String label, String key, double? current) in <
                (String, String, double?)>[
              ('alpha at the base (Eq 6-35)', 'alphaBottom',
                  p?.maybeNumber('column', 'alphaBottom')),
              ('alpha at the top (Eq 6-35)', 'alphaTop',
                  p?.maybeNumber('column', 'alphaTop')),
            ])
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _AlphaField(
                  fieldKey: 'alpha-$key',
                  label: tr(label),
                  stated: current,
                  onCommit: (double? n) async {
                    await context.app.writeValue('column', key, n);
                    if (mounted) setState(() {});
                  },
                ),
              ),
            // The effective length factor the engineer states by hand, or
            // nothing: the sheet carries this number itself (`Inputs!C106`) and
            // the engine designs on it instead of the end-case pair. Empty is
            // "the tables decide", so the field is nullable and never a 1.00.
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _AlphaField(
                fieldKey: 'column-ke',
                label: tr('Effective length factor, stated'),
                stated: p?.maybeNumber('column', 'ke'),
                onCommit: (double? n) async {
                  await context.app.writeValue('column', 'ke', n);
                  if (mounted) setState(() {});
                },
              ),
            ),
            // A number typed outside the page's range is replaced, and the card
            // says so: an alpha of 0.80 entered and 1.00 used is a column
            // designed on a different joint than the engineer asked for.
            if (config.alphaClampNote != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  trf(config.alphaClampNote!.key, config.alphaClampNote!.args),
                  style: ts(context, size: 11.5, color: t.amber),
                ),
              ),
            // A plain row, not a ListTile. A ListTile inside the card's
            // coloured DecoratedBox asserts on every frame - its ink is painted
            // on a surface the card covers, so Flutter warns that the splash is
            // invisible - and a transparent Material above it does not answer
            // the warning, because that Material paints nothing either. The
            // tick needs no ink: a Checkbox and the sentence beside it, with the
            // sentence tappable so the whole line is the target.
            // Five conditions, five ticks, each carrying the clause's own
            // wording and its item number. One tick for five claims was a
            // signature nobody could read back: the engineer confirmed a
            // sentence that named the walls and "the five conditions" without
            // ever saying which one he had looked at.
            for (final BraceCondition condition in config.braceChecklist)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Checkbox(
                      key: ValueKey<String>('brace-${condition.key}'),
                      value: condition.confirmed,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onChanged: (bool? v) async {
                        await context.app
                            .writeValue('model', condition.key, v ?? false);
                        if (mounted) setState(() {});
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () async {
                          await context.app.writeValue(
                              'model', condition.key, !condition.confirmed);
                          if (mounted) setState(() {});
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${condition.code} · ${tr(condition.clauseEn)}',
                            style: ts(context, size: 11.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _groupCard(
    BuildContext context,
    ColumnsConfig c,
    ColumnGroupResult g, {
    (double, double)? engineSection,
  }) =>
      SectionCard(
        title: '${g.code} · ${g.bMm.toStringAsFixed(0)}×'
            '${g.hMm.toStringAsFixed(0)} mm',
        child: Column(
          children: <Widget>[
            // The two loads, side by side and labelled. They are different
            // numbers and neither stands for the other: the group carries the
            // floors above it, and the floor reaction is one floor's share of
            // that line. One of them alone is a number that reads as the other.
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                trf(
                  'group load {0} kN · floor reaction {1} kN',
                  <String>[
                    g.groupLoadKN.toStringAsFixed(1),
                    g.reactionKN.toStringAsFixed(1),
                  ],
                ),
                style: ts(
                  context,
                  size: 11,
                  color: context.tokens.faint,
                ),
              ),
            ),
            _section(context, c, g),
            // A group exists only when the bracing was answered: a design with
            // no cap carries no groups.
            for (final ColumnCheck row in columnChecks(
              g,
              lambdaLimit: c.lambdaLimit!,
              engineSection: engineSection,
            ))
              _checkRow(context, row),
          ],
        ),
      );

  /// The section, drawn with the painter the column's own sheet uses: the bars
  /// where the engine put them, the tie round them, the cover it was designed
  /// to. A group with no section yet says so instead of drawing an empty box.
  Widget _section(BuildContext context, ColumnsConfig c, ColumnGroupResult g) {
    final AppTokens t = context.tokens;
    // The sentence under a group the page could not draw says which column it
    // is about: nine identical 450 squares, and "the section is too small" with
    // no name over it is a reason that belongs to nobody.
    final Widget caption = Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        g.code,
        style: ts(context, size: 12, weight: FontWeight.w600, tnum: true),
      ),
    );
    if (g.bMm <= 0 || g.hMm <= 0 || g.barCount <= 0) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            caption,
            Text(
              '${tr('Not drawn')}: ${tr('the column has no section yet')}',
              style: TextStyle(color: t.amber, fontSize: 12),
            ),
          ],
        ),
      );
    }
    // A section that cannot hold what the design put in it is not drawn. The
    // picture of 66 bars in a 300 square is a drawing of a column that cannot
    // be built, and a reader takes the picture for the design: the row says the
    // section is too small and the space where the picture was says why.
    if (g.sectionTooSmall) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            caption,
            Text(
              '${tr('Not drawn')}: ${tr('the section is too small: make the column bigger')}',
              style: TextStyle(color: t.rose, fontSize: 12),
            ),
          ],
        ),
      );
    }
    final int? picked = _pickedBarGroup == g.code ? _pickedBar : null;
    final ColumnSectionPainter painter = ColumnSectionPainter(
      bMm: g.bMm,
      hMm: g.hMm,
      barCount: g.barCount,
      coverMm: c.coverMm,
      barDiaMm: g.barDiaMm,
      tieDiaMm: c.stirrupDiaMm,
      t: t,
      // The ties the design carries: the call prints them, and a section that
      // prints only "8 Ø16" leaves the spacing to the site.
      tieEndMm: g.stirrupEndMm,
      tieMidMm: g.stirrupMidMm,
      confineLengthMm: g.confineLengthMm,
      // Where the two numbers a reader cannot check came from.
      sourceNote: _mode == _Mode.engine
          ? 'the section chosen by the engine · the cover from the project, table 4-13'
          : 'the section stated on this page · the cover from the project, table 4-13',
      selectedBar: picked,
      // The drawing carries the column's name, so the picture says which
      // column it is wherever it is read - the title above it says it too, and
      // that is the card, not the drawing.
      code: g.code,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AspectRatio(
            aspectRatio: g.bMm / g.hMm,
            child: SizedBox.expand(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints cons) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (TapDownDetails d) {
                      final int? i = painter.barIndexAt(
                        d.localPosition,
                        Size(cons.maxWidth, cons.maxHeight),
                      );
                      if (i == null) return;
                      setState(() {
                        _pickedBarGroup = g.code;
                        _pickedBar = i;
                      });
                    },
                    child: CustomPaint(painter: painter),
                  );
                },
              ),
            ),
          ),
          if (picked != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: BidiText(
                '${tr('bar')} ${picked + 1} ${tr('of')} ${g.barCount}',
                style: TextStyle(fontSize: 11, color: t.amber),
              ),
            ),
        ],
      ),
    );
  }

  Widget _modeButton(String key, _Mode mode) {
    final bool on = _mode == mode;
    return Expanded(
      child: TextButton(
        onPressed: () {
          setState(() => _mode = mode);
          // Written with the rest of the page's numbers: a choice the reader
          // made is the project's answer, not the page's memory.
          context.app.writeValue(
            _module,
            'mode',
            mode == _Mode.section ? 1 : 0,
          );
        },
        child: Text(
          tr(key),
          style: TextStyle(
            fontWeight: on ? FontWeight.w700 : FontWeight.w400,
            color: on ? null : Theme.of(context).hintColor,
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, String key) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr(label), isDense: true),
          onChanged: (String raw) {
            // Written as it is typed, so the number the design reads is the
            // number on the page. An emptied field is cleared, not read as zero.
            final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
            context.app.writeValue(_module, key, v);
            setState(() {});
          },
        ),
      );

  /// One verdict for the whole section, above the rows.
  ///
  /// The rows were the only place a verdict lived: the page printed one card
  /// per group and left the sum to the reader, so a failing row could sit under
  /// a heading that said the section was checked and nothing on the page
  /// disagreed with it. The aggregate is the worst row the section carries, and
  /// the rows that are not a pass are named under it.
  Widget _sectionVerdictCard(BuildContext context, SectionCheck check) {
    final AppTokens t = context.tokens;
    final CheckVerdict verdict = check.verdict;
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
        open = check.rowsNotPassing;
    final String headline = verdict == CheckVerdict.pass
        ? tr('every row of the section passes')
        : trf('the section is {0}: {1} rows are not a pass', <String>[
            '\u2066${verdict.label()}\u2069',
            '\u2066${open.length}\u2069',
          ]);
    return SectionCard(
      title: '${verdict.mark}  ${tr('The section as a whole')}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          BidiText(headline, style: ts(context, size: 13, color: t.amber)),
          if (open.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final ({
              String group,
              String id,
              String name,
              CheckVerdict verdict,
              double ratio,
              double? value,
              double? limit,
              String unit
            }) r in open)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: CheckRow(
                  name: '${r.group} · ${tr(r.name)}',
                  // The two numbers the row compared, in its own unit. The
                  // ratio is what the check computed; on its own it lies about
                  // the size of the number.
                  value: r.value == null || r.limit == null
                      ? ''
                      : '${r.value!.toStringAsFixed(2)} / '
                          '${r.limit!.toStringAsFixed(2)} ${r.unit}',
                  verdict: r.verdict.label(),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _checkRow(BuildContext context, ColumnCheck row) {
    // The order is the reader's and it is one order: what is asked for, then
    // what is available. A ceiling row (the spacing must not exceed its limit)
    // has the two the other way round in its fields, and the same rule puts
    // them back: required <= available is what a pass means, on every row.
    final bool ceiling = row.atMost;
    final double? required = ceiling ? row.value : row.limit;
    final double? available = ceiling ? row.limit : row.value;
    final bool computed = row.verdict != CheckVerdict.notComputed;
    // How much is left, in the row's own unit, beside the two numbers.
    //
    // A ratio says 0.966 and leaves the reader to work out what that is in
    // kN. The margin is the number an engineer signs on: 100.6 kN spare on a
    // column carrying 2897 kN is a decision, and 0.966 is arithmetic. Shown on
    // the rows where the question is live - a review or a failure - and not on
    // the hundred and thirty-eight that are comfortably inside.
    String spare = '';
    if (computed && required != null && available != null) {
      final double margin = available - required;
      final bool close = row.verdict == CheckVerdict.review ||
          row.verdict == CheckVerdict.fail;
      if (close) {
        spare = margin >= 0
            ? ' · ${trf('spare {0} {1}', <String>[margin.toStringAsFixed(1), row.unit])}'
            : ' · ${trf('over by {0} {1}', <String>[(-margin).toStringAsFixed(1), row.unit])}';
      }
    }
    final String value = !computed || required == null || available == null
        ? ''
        : '${required.toStringAsFixed(1)} / ${available.toStringAsFixed(1)} '
            '${row.unit}$spare';
    return CheckRow(
      name: tr(row.nameEn),
      value: value,
      verdict: row.verdict.label(),
      note: row.note(),
    );
  }

  Widget _card(BuildContext context, AppTokens t, String title, String body,
          {VoidCallback? onTap}) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SectionCard(
          title: title,
          child: BidiText(body, style: ts(context, size: 13, color: t.amber)),
          trailing: onTap == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(tr('Projects'),
                        style: ts(context,
                            size: 12.5, weight: FontWeight.w700, color: t.blue)),
                    Icon(Icons.chevron_right, size: 18, color: t.blue),
                  ],
                ),
        ),
      );

  Widget _line(BuildContext context, AppTokens t, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: ts(context, size: 13))),
            Flexible(
              child: Text(
                value,
                style: ts(context, size: 13, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );

  Widget _header(BuildContext context, AppTokens t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: <Widget>[
            for (final (String label, int flex) in <(String, int)>[
              ('Code', 3),
              // The page's own word for it: «المقطع», the word the summary
              // card above uses. «القطاع» is the dictionary's, and one page
              // saying the same thing two ways is the smaller version of the
              // defect.
              ('Section of the column', 4),
              ('As', 3),
              ('Pu', 3),
              ('Md', 3),
              ('Uti', 2),
            ])
              Expanded(
                flex: flex,
                child: Text(
                  tr(label),
                  style: ts(context, size: 10, color: t.faint, weight: FontWeight.w700),
                ),
              ),
          ],
        ),
      );

  Widget _tableRow(
    BuildContext context,
    AppTokens t,
    ColumnGroupResult g,
    ColumnsConfig c,
  ) {
    final double util = g.axialUtil > g.bendingUtil ? g.axialUtil : g.bendingUtil;
    // The margin, in the governing row's own unit, on the rows that are at the
    // limit: a ratio says 0.97 and leaves the reader to work out what that is
    // in kN. The governing row is the one the ratio came from, so the margin
    // and the ratio are the same check and cannot disagree.
    String margin = '';
    if (util >= 0.95) {
      final List<ColumnCheck> rows = columnChecks(
        g,
        lambdaLimit: c.lambdaLimit!,
      );
      ColumnCheck? governing;
      double governingRatio = 0;
      for (final ColumnCheck r in rows) {
        final double? v = r.value;
        final double? l = r.limit;
        if (v == null || l == null || l == 0) continue;
        final double ratio = r.atMost ? v / l : l / v;
        if (governing == null || ratio > governingRatio) {
          governing = r;
          governingRatio = ratio;
        }
      }
      if (governing != null && governing.value != null && governing.limit != null) {
        final double required =
            governing.atMost ? governing.value! : governing.limit!;
        final double available =
            governing.atMost ? governing.limit! : governing.value!;
        final double left = available - required;
        margin = left >= 0
            ? trf('spare {0} {1}', <String>[left.toStringAsFixed(1), governing.unit])
            : trf('over by {0} {1}', <String>[(-left).toStringAsFixed(1), governing.unit]);
      }
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border, width: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (final (String text, int flex) in <(String, int)>[
                (g.code, 3),
                ('${g.bMm.toStringAsFixed(0)}×${g.hMm.toStringAsFixed(0)}', 4),
                (g.asProvidedMm2.toStringAsFixed(0), 3),
                (g.puKN.toStringAsFixed(0), 3),
                ('${g.mdXKNm.toStringAsFixed(0)}/${g.mdYKNm.toStringAsFixed(0)}', 3),
                (util.toStringAsFixed(2), 2),
              ])
                Expanded(
                  flex: flex,
                  child: Text(
                    text,
                    style: ts(
                      context,
                      size: 12,
                      // A utilisation printed like every other number is a
                      // number nobody reads: 1.00 at the limit and 0.56 with
                      // room to spare were the same grey. Above one is over
                      // the section; from 0.95 it is at the limit, and the row
                      // says so before the check rows do.
                      color: text == util.toStringAsFixed(2)
                          ? (util > 1.0
                              ? t.rose
                              : util >= 0.95
                                  ? t.amber
                                  : t.text)
                          : t.text,
                      weight: text == util.toStringAsFixed(2)
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ),
            ],
          ),
          if (margin.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              // Its own line, in the page's direction: the row's cells are
              // numbers, and an Arabic sentence inside a numeric cell is the
              // one language split this page does not do.
              child: BidiText(
                margin,
                style: ts(
                  context,
                  size: 11,
                  color: util > 1.0 ? t.rose : t.amber,
                ),
              ),
            ),
          if (g.keMarkTemplate != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                trf(g.keMarkTemplate!, g.keMarkArgs ?? const <String>[]),
                style: ts(context, size: 10.5, color: t.amber),
              ),
            ),
        ],
      ),
    );
  }
}

/// A number field that keeps what was typed, not what was submitted.
///
/// The alpha fields wrote on submit only, so a number typed into the box and
/// left there - the normal way anyone fills a form - was never stored: the
/// engine saw no alpha and the card said "the general route needs alpha at the
/// base and at the top" while the two numbers sat in the boxes in front of it.
/// The field now commits when it is submitted, when it loses focus, and when
/// the engineer taps anywhere else. A half-typed number is not stored: only a
/// value that parses is written, and an emptied box clears the key.
///
/// It also commits a third of a second after the last keystroke, the way the
/// plan editor does, and for the same reason: a field that waited for the done
/// key held the number in a widget and the design printed beside it was the
/// design of the number before it. The wait is what keeps the reason the field
/// was written on submit in the first place - a `1` on the way to `1.5` is never
/// stored, because the timer has not run yet when the second keystroke lands.
class _AlphaField extends StatefulWidget {
  const _AlphaField({
    required this.fieldKey,
    required this.label,
    required this.stated,
    required this.onCommit,
  });

  final String fieldKey;
  final String label;
  final double? stated;
  final Future<void> Function(double? value) onCommit;

  @override
  State<_AlphaField> createState() => _AlphaFieldState();
}

class _AlphaFieldState extends State<_AlphaField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.stated == null ? '' : widget.stated!.toStringAsFixed(2),
  );
  final FocusNode _focus = FocusNode();
  double? _lastCommitted;

  /// The wait after the last keystroke. Cancelled by every keystroke and by
  /// every commit, so one number is written once.
  Timer? _debounce;

  static const Duration _pause = Duration(milliseconds: 350);

  @override
  void initState() {
    super.initState();
    _lastCommitted = widget.stated;
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.dispose();
    _c.dispose();
    super.dispose();
  }

  Future<void> _commit() async {
    _debounce?.cancel();
    _debounce = null;
    final String text = _c.text.trim().replaceAll(',', '.');
    final double? n = text.isEmpty ? null : parseFieldNumber(text);
    if (text.isNotEmpty && n == null) return;
    if (n == _lastCommitted) return;
    _lastCommitted = n;
    await widget.onCommit(n);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: ValueKey<String>(widget.fieldKey),
      controller: _c,
      focusNode: _focus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      // A field with nothing in it and nothing said about it reads as a
      // screen that forgot the row. The dash says the field is here and empty,
      // and the line under it says why: the value is the engineer's to state,
      // and the page does not carry a default for it.
      decoration: InputDecoration(
        isDense: true,
        labelText: widget.label,
        hintText: '—',
        hintStyle: TextStyle(color: context.tokens.muted),
        helperText: widget.stated == null ? tr('not stated') : null,
        helperStyle: TextStyle(color: context.tokens.faint, fontSize: 11),
        border: const OutlineInputBorder(),
      ),
      onSubmitted: (_) => _commit(),
      onEditingComplete: _commit,
      onChanged: (_) {
        // A third of a second after the last keystroke, not on every one: the
        // number is in the project while he types, and a half-typed `1` on the
        // way to `1.5` is still never stored.
        _debounce?.cancel();
        _debounce = Timer(_pause, () {
          _commit();
        });
      },
      onTapOutside: (_) => _focus.unfocus(),
    );
  }
}
