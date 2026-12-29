// The footings screen: the columns the app designed, the soil the report gives,
// and the pads the engine makes of them.
//
// It is not a calculator. Every load on it is the column design's own base load
// (`footingsFromColumns`), and a column the frame never reached is printed by
// name with its reason instead of appearing as a row on a moment of zero.
//
// Three states, and the screen never mixes them:
//   the design did not run - the sentence that says which input stopped it;
//   some columns have no footing - the list of them and why;
//   rows - one per column, each carrying its own sentence when its moments were
//   never entered, because a size on zero moment is not a design.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/column/effective_length.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/foundation/footing_from_columns.dart';
import '../../engine/design/foundation/footing_seismic.dart';
import '../../engine/results/bill_blockers.dart';
import '../../engine/results/check.dart';
import '../../engine/results/project_reading.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/footings_for_3d.dart';
import '../../engine/results/footing_seismic.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// One field the engineer sets on this screen.
class FootingField {
  const FootingField(this.key, this.labelEn, this.unit, this.start);

  final String key;
  final String labelEn;
  final String unit;

  /// The number the field opens on, or null when it must be entered. A field
  /// that opens on a value the app chose says `default` beside it; a field that
  /// opens empty is the engineer's, and nothing is designed until it is filled.
  final double? start;

  bool get hasDefault => start != null;
}

const List<FootingField> kFootingFields = <FootingField>[
  FootingField('qAllow', 'Allowable bearing', 'kN/m2', null),
  FootingField('foundingDepth', 'Founding depth', 'm', null),
  FootingField('cover', 'Cover', 'mm', null),
  FootingField('fcu', 'Concrete fcu', 'MPa', 30),
  FootingField('fy', 'Steel fy', 'MPa', 400),
  FootingField('serviceRatio', 'Service / factored', '', null),
  // The two densities are the project's, and they open empty: the net
  // pressure and the two weights the equilibrium checks resist with both
  // come from them, and 18 / 25 were standing in for a soil report.
  FootingField('soilDensity', 'Soil density', 'kN/m3', null),
  FootingField('concreteDensity', 'Concrete density', 'kN/m3', null),
];

class FootingsScreen extends StatefulWidget {
  const FootingsScreen({super.key, this.design});

  /// The column design the footings stand under. Null is a design that did not
  /// run: the screen says so rather than showing an empty table.
  final ColumnsDesign? design;

  @override
  State<FootingsScreen> createState() => _FootingsScreenState();
}

class _FootingsScreenState extends State<FootingsScreen> {
  late final List<TextEditingController> _c = <TextEditingController>[
    for (final FootingField f in kFootingFields)
      TextEditingController(text: f.start == null ? '' : fieldText(f.start!)),
  ];


  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  /// True once the fields have been read back from the project.
  bool _loaded = false;

  /// How many lines of the bill wait on the footings design, for the sentence
  /// under the bearing pressure. Read once, when the page opens: it is a
  /// property of the bill, not of the keystroke.
  int _blockedLines = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The numbers are the project's, not this screen's: the 3D and the sheets
    // size the pads on the same six values, and a screen that held them in a
    // controller alone handed nothing on. A field the project has not got is
    // left on the field's own start, which is either null (his to enter) or the
    // table value the app states.
    if (_loaded) return;
    _loaded = true;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    if (p.maybeNumber(kFootingsModule, 'qAllow') == null) {
      // The page says what the missing number costs, in lines of the bill, so
      // the engineer knows what he is unblocking before he finds the number.
      final BuildingModel? model = app.model;
      if (model != null) {
        _blockedLines = footingBlockedLines(
          ProjectReading.read(project: p, model: model).board,
        );
      }
    }
    for (int i = 0; i < kFootingFields.length; i++) {
      final FootingField f = kFootingFields[i];
      final double? v = p.maybeNumber(kFootingsModule, f.key);
      if (v != null) {
        _c[i].text = fieldText(v);
      } else if (f.start != null) {
        // A field that opens on a number the app chose has to put that number
        // in the project, or the page shows 30 MPa while the design that reads
        // the project is told the grade was never entered. What the screen
        // shows is what the project holds.
        Future<void>.microtask(
          () => app.writeValue(kFootingsModule, f.key, f.start),
        );
      }
    }
  }

  /// The column end case the project states, from the same key the quantities
  /// board reads: one project, one end condition, one column design behind both.
  static ColumnEndCase? _endCase(Project? project) {
    final int? n = project?.maybeNumber('model', 'columnEndCase')?.round();
    if (n == null) return null;
    for (final ColumnEndCase c in ColumnEndCase.values) {
      if (c.number == n) return c;
    }
    return null;
  }

  double? _value(int i) =>
      double.tryParse(_c[i].text.trim().replaceAll(',', '.'));

  List<FootingField> get _missing => <FootingField>[
        for (int i = 0; i < kFootingFields.length; i++)
          if (_value(i) == null) kFootingFields[i],
      ];

  /// The config the engine is asked to design on, or null while a field it
  /// needs is empty: a footing designed on a bearing pressure nobody entered is
  /// a footing for another site.
  FootingsConfig? get _config {
    if (_missing.isNotEmpty) return null;
    return FootingsConfig(
      qAllow: _value(0),
      foundingDepth: _value(1),
      // The cover he types is the cover: it is taken over the table, and the
      // screen is where he sees it.
      coverOverrideMm: _value(2),
      correctedCover: true,
      fcu: _value(3),
      fy: _value(4),
      serviceRatio: _value(5),
      soilDensity: _value(6),
      concreteDensity: _value(7),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;
    final ColumnsDesign? design = widget.design;
    // Why there is no model, when the project has one that cannot be built: a
    // missing span or floor count is the reason the page has nothing to show,
    // and "the column design did not run" would send the reader to the wrong
    // page.
    final List<String> modelGaps = app.modelGaps;
    final FootingsConfig? config = _config;
    // One design for the page and for the quantities board. The page used to
    // take a column design that nobody passed it - the route opens it with none
    // - so a project with columns printed "the column design did not run"; and
    // when a caller did pass one, the numbers were gravity only while the page
    // looked finished. It now designs from the open project's own model, with
    // the project's own end cases and its own seismic run: the same chain the
    // board reads, so the two cannot show different pads for one building.
    final ColumnEndCase? endCase = _endCase(project);
    final FootingsDesign? modelPads = config == null || model == null
        ? null
        : footingsForModel(
            model,
            config: config,
            topEndCase: endCase,
            bottomEndCase: endCase,
            seismic: project == null ? null : footingSeismicOf(project),
            lateralCases: lateralCasesOf(project).cases,
          );
    // The design a caller hands in is the fallback for a page with no model
    // behind it: a render test, or a file that holds no building.
    final FootingsFromColumns? out = modelPads != null
        ? null
        : (design == null
              ? const FootingsFromColumns(
                  inputs: <FootingInput>[],
                  refused: <(String, String)>[],
                  notComputed: 'the column design did not run',
                )
              : footingsFromColumns(design));
    final FootingsDesign? pads =
        modelPads ??
        (config == null || out == null || out.inputs.isEmpty
            ? null
            : FootingsDesign(config, out.inputs));
    // The seismic page and this page must describe one building. The counts are
    // compared here with the engine's own sentence, so what the page says and
    // what the engine refuses on are the same words.
    final String? storeyMismatch = footingStoreyMismatch(
      project == null ? null : footingSeismicOf(project)?.storeyCount,
      model?.floors ?? design?.config.nFloors,
    );
    // One sentence for the whole table when every row is short of the same
    // number, and one per row when they differ.
    final bool allShareTheReason =
        pads != null &&
        pads.results.isNotEmpty &&
        pads.results.every(
          (FootingResult r) =>
              r.equilibrium != null && !r.equilibrium!.computed,
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The soil and the materials'),
          subtitle: tr('From the report and the project'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kFootingFields.length; i++)
                _field(context, i, t),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Sliding and overturning'),
          subtitle: tr('ECP 201-2012 8-8-2-4, p.151'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                tr(
                  footingEquilibriumLine(
                    pads?.results.map((FootingResult r) => r.equilibrium) ??
                        const <FootingEquilibrium?>[],
                  ),
                ),
                style: ts(context, size: 12.5, color: t.amber),
              ),
              if (storeyMismatch != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  tr(storeyMismatch),
                  style: ts(context, size: 12.5, color: t.rose),
                ),
              ],
              // Why the lateral case never reached a footing: the row says the
              // horizontal load is missing, and this says whether the load is
              // missing or the distribution stopped.
              if (pads?.lateralRefusal != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  tr(pads!.lateralRefusal!),
                  style: ts(context, size: 12.5, color: t.rose),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (out?.notComputed != null && config != null)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('The footings are not measured from the columns'),
            child: Text(
              model == null && modelGaps.isNotEmpty
                  ? '${tr('The building model is not entered')}: '
                        '${modelGaps.map(tr).join(' · ')}'
                  : out!.missing.isEmpty
                  ? tr('The column design did not run')
                  : '${tr('The column design did not run')}: '
                        '${out.missing.map(tr).join(' · ')}',
              style: ts(context, size: 13, color: t.amber),
            ),
          ),
        if (out != null && out.refused.isNotEmpty)
          SectionCard(
            title: tr('No footing for these columns'),
            subtitle: '${out.refused.length}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (String code, String why) in out.refused)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          code,
                          style: ts(context, size: 13, weight: FontWeight.w700),
                        ),
                        Text(
                          tr(why),
                          style: ts(context, size: 11.5, color: t.rose),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (pads != null)
          SectionCard(
            title: tr('The footings'),
            subtitle: '${pads.results.length}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // A table that cuts its own numbers is not a table: on a phone
                // the code read "...C2" and the state read "?...16", and a
                // truncated cell hides which footing the row is. The table
                // scrolls sideways at the width its ten columns need.
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 780,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _header(context, t),
                        for (int i = 0; i < pads.results.length; i++)
                          _row(
                            context,
                            t,
                            pads.results[i],
                            pads.inputs[i],
                            shareTheReason: allShareTheReason,
                          ),
                      ],
                    ),
                  ),
                ),
                if (allShareTheReason)
                  for (final Check c in <Check>[
                    pads.results.first.equilibrium!.sliding,
                    pads.results.first.equilibrium!.overturning,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        trf(
                          'every footing: {0}: {1}',
                          <String>[tr(c.nameKey), c.note()],
                        ),
                        style: ts(context, size: 10.5, color: t.rose),
                      ),
                    ),
                if (allShareTheReason)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      tr(
                        'both checks run as soon as the horizontal load and the '
                        'overturning moment reach the model',
                      ),
                      style: ts(context, size: 10.5, color: t.faint),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  tr('Ns is the seismic axial in kN; Uti is q max over q allow'),
                  style: ts(context, size: 10.5, color: t.faint),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    'no pile is in the model, so the bearing at the pile head '
                    'is not computed: 4-2-4-1',
                  ),
                  style: ts(context, size: 10.5, color: t.faint),
                ),
              ],
            ),
          )
        else if (config == null)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('A field the design needs is empty'),
            child: Text(
              '${tr('missing')}: '
              '${_missing.map((FootingField f) => tr(f.labelEn)).join(' · ')}',
              style: ts(context, size: 12.5, color: t.amber),
            ),
          ),
      ],
    );
  }

  Widget _field(BuildContext context, int i, AppTokens t) {
    final FootingField f = kFootingFields[i];
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(tr(f.labelEn), style: ts(context, size: 13))),
          if (f.hasDefault)
            Text(tr('default'), style: ts(context, size: 9.5, color: t.faint)),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: TextField(
              key: ValueKey<String>(f.key),
              controller: _c[i],
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
              ],
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (String text) {
                // Written into the project as it is typed, so the pad the 3D
                // draws is the pad this screen designed. An emptied field is
                // cleared, not set to zero.
                final double? v =
                    double.tryParse(text.trim().replaceAll(',', '.'));
                context.app.writeValue(kFootingsModule, f.key, v);
                setState(() {});
              },
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 46,
            child: Text(f.unit, style: ts(context, size: 11, color: t.muted)),
          ),
        ],
      ),
    );
    // The bearing pressure is the one number here the app will never stand in
    // for: it is a geotechnical reading, and a pad designed on a guess is a pad
    // for another site. What the page can do is say what the gap costs, in the
    // bill's own lines.
    if (f.key != 'qAllow' || _value(i) != null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        row,
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            trf(
              'without it the footings are not designed, and {0} lines of the bill stay without a number',
              <String>['$_blockedLines'],
            ),
            style: ts(context, size: 10.5, color: t.warn, height: 1.4),
          ),
        ),
      ],
    );
  }

  Widget _header(BuildContext context, AppTokens t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: <Widget>[
            // The state first, then the code, then the numbers: a reader opens
            // this page asking which footing is not right, not what Pu is. The
            // table scrolls, and a state behind a scroll is a state nobody
            // reads.
            for (final (String label, int flex) in <(String, int)>[
              ('Eq', 1),
              ('B', 1),
              ('Code', 2),
              ('Pu', 3),
              ('Mx', 3),
              ('My', 3),
              ('Size', 5),
              ('q max', 3),
              ('Uti', 3),
              ('Ns', 2),
            ])
              Expanded(
                flex: flex,
                child: Text(
                  tr(label),
                  style: ts(
                    context,
                    size: 10,
                    color: t.faint,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _row(
    BuildContext context,
    AppTokens t,
    FootingResult r,
    FootingInput f, {
    bool shareTheReason = false,
  }) {
    String n(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 2);
    // A row that says "not computed" may not print a number beside it. The
    // moments were never entered, so the two moments are not zeros and the
    // pressure that would follow from them does not exist.
    final FootingEquilibrium? eq = r.equilibrium;
    final bool eqComputed = eq != null && eq.computed;
    // Three states, not two: a footing whose resultant leaves the kern under
    // the lateral case is neither a pass nor a failure - the print gives no
    // rule for the lifted base - and a tick there says the base is wholly in
    // compression when it is not.
    final String eqCell = !eqComputed
        ? '—'
        : (eq.sliding.verdict == CheckVerdict.fail ||
                  eq.overturning.verdict == CheckVerdict.fail
              ? '✗'
              : eq.kern.verdict == CheckVerdict.review
              ? CheckVerdict.review.mark
              : '✓');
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
                (eqCell, 2),
                (r.bearing.verdict == CheckVerdict.fail ? '✗' : '✓', 2),
                (r.code, 2),
                (n(r.puKN), 3),
                (f.momentsEntered ? n(f.mxKNm) : '—', 3),
                (f.momentsEntered ? n(f.myKNm) : '—', 3),
                (
                  '${r.sizeBM.toStringAsFixed(2)}×${r.sizeLM.toStringAsFixed(2)}',
                  5,
                ),
                (
                  r.momentsNotComputed != null || r.maxGrossPressure == null
                      ? '—'
                      : n(r.maxGrossPressure!),
                  3,
                ),
                (
                  r.momentsNotComputed == null && r.utilisation != null
                      ? r.utilisation!.toStringAsFixed(2)
                      : '—',
                  3,
                ),
                (f.seismicAxialKN == null ? '—' : n(f.seismicAxialKN!), 2),
              ])
                Expanded(
                  flex: flex,
                  child: Text(
                    text,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: ts(context, size: 11),
                  ),
                ),
            ],
          ),
          // A row whose moments were never entered is not a design: the
          // sentence is printed where the utilisation would be.
          if (r.kernRefusal != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr(r.kernRefusal!), style: ts(context, size: 11)),
            ),
          // The equilibrium the row is judged by, in the engine's own words: a
          // dash in the Eq column with nothing under it leaves the reader to
          // guess whether the footing passed.
          // The reason is printed once under the table when every row shares
          // it: the same sentence seven times is one sentence the reader stops
          // reading, and the one row that differs is the one he then misses.
          if (eq != null && !eq.computed && !shareTheReason)
            for (final Check c in <Check>[eq.sliding, eq.overturning])
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  // The check carries its sentence in both languages and picks
                  // by the page's language: an English note on the Arabic page
                  // is the same defect as an Arabic note on the English sheet.
                  '${tr(c.nameKey)}: ${c.note()}',
                  style: ts(context, size: 10.5, color: t.rose),
                ),
              ),
          if (eqComputed)
            for (final Check c in <Check>[eq.sliding, eq.overturning])
              if (c.verdict == CheckVerdict.fail)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${tr(c.nameKey)}: '
                    '${c.value?.toStringAsFixed(1)} < '
                    '${c.limit?.toStringAsFixed(1)} ${c.unit}',
                    style: ts(context, size: 10.5, color: t.rose),
                  ),
                ),
          // The lateral case's own numbers, in the engine's own units: a
          // computed number nobody prints is a number that does not exist, and
          // e/B is the one that says whether the base is whole on the soil.
          if (eqComputed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${tr('the lateral case')}: '
                '${eq.lateralCaseName ?? '—'} · '
                'H ${eq.horizontalKN?.toStringAsFixed(1) ?? '—'} kN · '
                'M ${eq.momentKNm?.toStringAsFixed(1) ?? '—'} kN·m · '
                'N ${eq.resistingKN?.toStringAsFixed(1) ?? '—'} kN · '
                'e ${eq.eccentricityM?.toStringAsFixed(3) ?? '—'} m · '
                'e/B ${eq.eccentricityRatio?.toStringAsFixed(3) ?? '—'}',
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
          // The kern, when it is the reason the cell is a question mark: the
          // sentence carries what the print does and does not say.
          if (eqComputed && eq.kern.verdict == CheckVerdict.review)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(eq.kern.note(), style: ts(context, size: 10.5)),
            ),
          // The bearing under the column, 4-2-4-1 p.4-49, with its own numbers:
          // a tick in the B column and nothing else leaves the reader to trust
          // a verdict instead of reading the division.
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${tr(r.bearing.nameKey)} 4-2-4-1: '
              '${(r.bearing.value ?? 0).toStringAsFixed(0)} kN '
              '${r.bearing.verdict == CheckVerdict.fail ? '>' : '≤'} '
              '${(r.bearing.limit ?? 0).toStringAsFixed(0)} kN',
              style: ts(
                context,
                size: 10.5,
                color: r.bearing.verdict == CheckVerdict.fail ? t.rose : t.faint,
              ),
            ),
          ),
          // Which combination the size came from. A footing the earthquake is
          // holding up is a different footing from one the gravity load holds,
          // and the row does not leave the reader to guess which it is.
          if (r.governingCombination.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${tr('the governing combination')}: '
                '${tr(r.governingCombination)}',
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
          if (r.momentsNotComputed != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr(r.momentsNotComputed!),
                style: ts(context, size: 10.5, color: t.rose),
              ),
            ),
        ],
      ),
    );
  }
}
