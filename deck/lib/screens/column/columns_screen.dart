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
import 'package:flutter/material.dart';

import '../../engine/design/column/column_checks.dart';
import '../../engine/design/column/column_engine.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/misc/frame3_for_model.dart';
import '../../engine/design/column/effective_length.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/results/check.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/check_row.dart';
import '../../widgets/section_card.dart';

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

class _ColumnsScreenState extends State<ColumnsScreen> {
  _Mode _mode = _Mode.engine;

  /// The engineer's own section: the grades and the two dimensions he states.
  /// They are the project's, not the page's - see [didChangeDependencies].
  late final TextEditingController _fcu = TextEditingController();
  late final TextEditingController _fy = TextEditingController();
  late final TextEditingController _b = TextEditingController(text: '300');
  late final TextEditingController _h = TextEditingController(text: '300');

  /// The project module the four numbers live in.
  static const String _module = 'columns';

  /// The column's ends, from the project. One cell for the building, read by
  /// both modes; nothing is defaulted, because the case decides the effective
  /// length and the effective length decides the section.
  ColumnEndCase? get _projectEndCase {
    final int? n =
        context.app.project?.maybeNumber('model', 'columnEndCase')?.round();
    if (n == null) return null;
    for (final ColumnEndCase c in ColumnEndCase.values) {
      if (c.number == n) return c;
    }
    return null;
  }

  /// True once the fields have been read back from the project.
  bool _loaded = false;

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
    if (_loaded) return;
    _loaded = true;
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
  }

  static String _spell(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  double? _v(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  /// The difference from the sheet's value, as the row prints it.
  ///
  /// It is the frame's number against the sheet's, not a verdict: the sheet
  /// takes half the joint moment and the frame takes all of it, and a reader
  /// who is told only that the frame governs cannot see what the difference
  /// cost him.
  static String _pct(double frameKNm, double sheetKNm) => sheetKNm == 0
      ? '-'
      : '${((frameKNm - sheetKNm) / sheetKNm * 100).toStringAsFixed(0)}%';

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
    final double? ke = columnKeManual(inputs);

    // The building's own config, in both modes: one set of grades, one cover,
    // one floor count, one pair of heights. The two modes differ in where the
    // section comes from, not in which building it is for.
    ColumnsConfig building({double? fcu, double? fy}) {
      final List<double>? heights = model?.storeyHeights;
      return ColumnsConfig(
        fcu: fcu,
        fy: fy,
        keManual: ke,
        coverMm: coverInputs(inputs).columnMm,
        nFloors: model?.floors ?? 5,
        hGroundM: heights != null && heights.isNotEmpty
            ? heights.first
            : 3.5,
        hTypicalM: heights != null && heights.length > 1 ? heights[1] : 3.0,
        beamMaxDepthMm: model == null || model.beamDepthPerLine.isEmpty
            ? 0
            : model.beamDepthPerLine.values
                    .reduce((double a, double b) => a > b ? a : b) *
                1000,
        // The ends are the project's, and only the project's. The check mode
        // used to hand every column case 1 from itself - the workbook's own
        // cell - so a section was checked against a column whose base was
        // assumed designed for moment. One cell for the building today, and
        // null when the project does not hold it: a column whose ends nobody
        // stated is refused, not designed on a guessed slenderness.
        topEndCase: _projectEndCase,
        bottomEndCase: _projectEndCase,
      );
    }

    final ColumnsConfig engineConfig = widget.config ?? building(
      fcu: grades.fcu,
      fy: grades.fy,
    );

    // The design the engine mode shows: what a test gave, else the project's
    // model, else - with a config but no project - the sheet's own building.
    // No project, no design. The screen used to fall back to the workbook's
    // frozen cells here, which is a design of another building shown as this
    // one's. Null reaches the "No project open" card below, which names it.
    // The lateral cases, on the design path. This screen designed every column
    // on gravity alone: a column in a seismic building was sized without the
    // moment the seismic case puts on it, and its rows still read PASS. The
    // cases are the project's own - wind in each direction, seismic where the
    // project is seismic - and a project that has none says so through the
    // envelope rather than designing as if the moment were zero.
    final List<LateralCase> lateralCases =
        project == null ? const <LateralCase>[] : lateralCasesOf(project).cases;
    final ColumnsDesign? design = widget.design ??
        (model != null
            ? modelColumnDesign(
                model,
                engineConfig,
                const <String, double>{},
                null,
                null,
                const <String, int>{},
                null,
                lateralCases,
              )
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
    final SectionCheck check = checkSection(
      bMm: _v(_b),
      hMm: _v(_h),
      config: sectionConfig,
      designWith: model == null
          ? null
          : (Map<String, double> overrides) =>
              modelColumnDesign(model, sectionConfig, overrides),
    );

    final List<Widget> body = <Widget>[];
    if (!section) {
      if (design == null) {
        body.add(project == null
            ? _card(context, t, tr('No project open'),
                tr('Open a project to see its columns'))
            : _card(
                context,
                t,
                tr('Not computed'),
                '${tr('the project has no grid yet')}: ${missing.map(tr).join(' · ')}',
              ));
      } else if (design.groups.isEmpty && design.refusal != null) {
        // An empty page with no reason reads as "the building has no columns".
        // The design knows why it produced nothing; the card says it.
        body.add(_card(context, t, tr('Not computed'), tr(design.refusal!)));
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
        body.add(_card(context, t, tr('CHECKS'),
            tr('No design: the grades are not stated')));
      } else {
        body.addAll(<Widget>[
          for (final ColumnGroupResult g in groups) ...<Widget>[
            _groupCard(context, sectionConfig, g),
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
                  '${design?.activeColumns ?? 0} ${tr('columns')}',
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
    // The buckling length at the base, with what the choice costs. The workbook
    // states ke by hand and that is used as entered; with nothing stated the
    // base end takes alpha = 10, and the engineer taking that is taking a
    // number, so the number is measured here and put beside it.
    final BuildingModel? m = context.app.model;
    final ColumnsDesign? otherBase = m == null || c.keManual != null
        ? null
        : modelColumnDesign(
            m.copyWith(
              foundationsDesignedForMoment: !m.foundationsDesignedForMoment,
            ),
            c,
          );
    return <Widget>[
      if (c.keMark != null) ...<Widget>[
        _card(context, t, tr('Review'), tr(c.keMark!)),
        const SizedBox(height: 14),
      ],
      if (d.effectiveLengthRefused) ...<Widget>[
        _card(context, t, tr('Not computed'),
            tr(c.effectiveLength.refusalKey ?? kEffectiveLengthUnstated)),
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
      if (d.groups.isNotEmpty && c.keManual != null)
        SectionCard(
          title: tr('The buckling length at the base'),
          subtitle: tr('stated by hand'),
          child: Text(
            '${tr('ke')} = ${c.keManual!.toStringAsFixed(2)} '
            '${tr('from Inputs!C106 - the workbook\'s own route, used as '
                'entered. Nothing here is computed over it.')}',
            style: ts(context, size: 12),
          ),
        ),
      if (d.groups.isNotEmpty && c.keManual == null) ...<Widget>[
        SectionCard(
          title: tr('The buckling length at the base'),
          subtitle: tr('nothing is stated, so the base end takes alpha = 10'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _line(
                context,
                t,
                tr('Base not designed for moment (p.6-45, ب)'),
                _baseLengthLine(d, otherBase),
              ),
              Text(
                tr('With nothing stated the pinned base is the safe reading, '
                    'and the number beside it is what that reading costs in '
                    'column steel. If your workbook states ke, the app takes '
                    'it from Inputs!C106 and this choice does not apply.'),
                style: ts(context, size: 11, color: t.muted),
              ),
              Text(
                tr('Both figures are the gravity design this screen holds. The '
                    'lateral cases are not in this path yet, and the '
                    'difference under the full combinations is not this '
                    'number.'),
                style: ts(context, size: 11, color: t.amber),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
      if (d.groups.isNotEmpty) ...<Widget>[
        SectionCard(
          title: tr('The design'),
          subtitle: '${d.groups.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _header(context, t),
              for (final ColumnGroupResult g in d.groups) _tableRow(context, t, g),
            ],
          ),
        ),
        // The sheet's own number beside the frame's, on the same row: the sheet
        // halves every group's joint moment except the top one, and a reader
        // who is told only "the frame governs" cannot see what that cost him.
        if (d.groups.any((ColumnGroupResult g) =>
            (g.sheetMxKNm - g.mxKNm).abs() > 1e-6 ||
            (g.sheetMyKNm - g.myKNm).abs() > 1e-6)) ...<Widget>[
          SectionCard(
            title: tr('Sheet against the frame'),
            subtitle: tr('the sheet halves the joint moment; the frame does not'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final ColumnGroupResult g in d.groups) ...<Widget>[
                  // Both planes. A group whose only difference is about the
                  // other axis was a difference the reader could not see, and
                  // the column still grew for it.
                  if ((g.sheetMxKNm - g.mxKNm).abs() > 1e-6)
                    _line(
                      context,
                      t,
                      '${g.code} · ${tr('Moment')} x',
                      '${g.sheetMxKNm.toStringAsFixed(1)} → '
                          '${g.mxKNm.toStringAsFixed(1)} kN·m '
                          '(${_pct(g.mxKNm, g.sheetMxKNm)})',
                    ),
                  if ((g.sheetMyKNm - g.myKNm).abs() > 1e-6)
                    _line(
                      context,
                      t,
                      '${g.code} · ${tr('Moment')} y',
                      '${g.sheetMyKNm.toStringAsFixed(1)} → '
                          '${g.myKNm.toStringAsFixed(1)} kN·m '
                          '(${_pct(g.myKNm, g.sheetMyKNm)})',
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        SectionCard(
          title: tr('Totals'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _line(context, t, tr('Concrete'),
                  '${d.concreteM3.toStringAsFixed(2)} m³'),
              _line(context, t, tr('Steel'), '${d.steelT.toStringAsFixed(3)} t'),
              // The number moved, and the reason travels with it. A reader who
              // sees the steel grow with no sentence beside it assumes a bug;
              // the sentence is the count of groups whose moment is now the
              // frame's rather than half of it.
              if (d.groups.any((ColumnGroupResult g) =>
                  (g.sheetMxKNm - g.mxKNm).abs() > 1e-6 ||
                  (g.sheetMyKNm - g.myKNm).abs() > 1e-6))
                _line(
                  context,
                  t,
                  tr('Why the steel is what it is'),
                  '${tr('the moment is the frame\'s, not half of it')} · '
                      '${d.groups.where((ColumnGroupResult g) => (g.sheetMxKNm - g.mxKNm).abs() > 1e-6 || (g.sheetMyKNm - g.myKNm).abs() > 1e-6).length} '
                      '${tr('groups differ from the sheet')}',
                ),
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

  /// One group's clauses: the same card, the same rows, the same order in both
  /// modes. A row's section came from the engine in one and from the engineer
  /// in the other, and the clauses are held to the section on the row.
  Widget _groupCard(BuildContext context, ColumnsConfig c, ColumnGroupResult g) {
    final AppTokens t = context.tokens;
    return SectionCard(
      title: '${g.code} · ${g.bMm.toStringAsFixed(0)}×'
          '${g.hMm.toStringAsFixed(0)} mm',
      child: Column(
        children: <Widget>[
          // Which storey decided this row, and the pair it decided it on. The
          // envelope keeps one storey's two moments whole, so a column governed
          // about its other axis reads Mx = 0 here and is bigger than the column
          // beside it: without the storey named, that reads as a column sized on
          // nothing.
          if (g.governingStorey != null)
            _line(
              context,
              t,
              tr('Governing storey'),
              '${g.governingStorey} · '
                  'Mx ${g.mxKNm.toStringAsFixed(1)} · '
                  'My ${g.myKNm.toStringAsFixed(1)} kN·m',
            ),
          for (final ColumnCheck row
              in columnChecks(g, lambdaLimit: c.lambdaLimit))
            _checkRow(context, row),
        ],
      ),
    );
  }

  Widget _modeButton(String key, _Mode mode) {
    final bool on = _mode == mode;
    return Expanded(
      child: TextButton(
        onPressed: () => setState(() => _mode = mode),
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
            final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
            context.app.writeValue(_module, key, v);
            setState(() {});
          },
        ),
      );

  Widget _checkRow(BuildContext context, ColumnCheck row) {
    // The order is the reader's and it is one order: what is asked for, then
    // what is available. A ceiling row (the spacing must not exceed its limit)
    // has the two the other way round in its fields, and the same rule puts
    // them back: required <= available is what a pass means, on every row.
    final bool ceiling = row.atMost;
    final double? required = ceiling ? row.value : row.limit;
    final double? available = ceiling ? row.limit : row.value;
    final bool computed = row.verdict != CheckVerdict.notComputed;
    final String value = !computed || required == null || available == null
        ? ''
        : '${required.toStringAsFixed(1)} / ${available.toStringAsFixed(1)} '
            '${row.unit}';
    return CheckRow(
      name: tr(row.nameEn),
      value: value,
      verdict: row.verdict.label(),
      note: row.note(),
    );
  }

  Widget _card(BuildContext context, AppTokens t, String title, String body) =>
      SectionCard(
        title: title,
        child: Text(body, style: ts(context, size: 13, color: t.amber)),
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
              ('Section', 4),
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

  Widget _tableRow(BuildContext context, AppTokens t, ColumnGroupResult g) {
    final double util = g.axialUtil > g.bendingUtil ? g.axialUtil : g.bendingUtil;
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
                  child: Text(text, style: ts(context, size: 12)),
                ),
            ],
          ),
          if (g.keMark != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr(g.keMark!),
                style: ts(context, size: 10.5, color: t.amber),
              ),
            ),
        ],
      ),
    );
  }
}

/// "H_e = 6.50 m; with a moment-resisting base 3.60 m, and 5810 kg against
/// 3957 kg of steel (+46.8%)".
String _baseLengthLine(ColumnsDesign pinned, ColumnsDesign? resisting) {
  final ColumnGroupResult g = pinned.groups.first;
  final double he = (g.designedLengthRatio ?? 1) * g.clearHeightM;
  final String head = 'H_e = ${he.toStringAsFixed(2)} m';
  if (resisting == null || resisting.groups.isEmpty) return head;
  final ColumnGroupResult r = resisting.groups.first;
  final double re = (r.designedLengthRatio ?? 1) * r.clearHeightM;
  final double sPinned =
      pinned.groups.fold<double>(0, (double a, ColumnGroupResult x) => a + x.steelKg);
  final double sResisting =
      resisting.groups.fold<double>(0, (double a, ColumnGroupResult x) => a + x.steelKg);
  final double pct = sResisting == 0 ? 0 : (sPinned - sResisting) / sResisting * 100;
  return '$head · ${tr('with a moment-resisting base')} '
      '${re.toStringAsFixed(2)} m, ${sPinned.toStringAsFixed(0)} kg '
      '${tr('against')} ${sResisting.toStringAsFixed(0)} kg '
      '(+${pct.toStringAsFixed(1)}%)';
}
