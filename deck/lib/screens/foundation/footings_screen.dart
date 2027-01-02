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
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/input/project/crack_section.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/design/column/effective_length.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../painters/footing_plan_painter.dart';
import '../../painters/footings_grid_painter.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/foundation/footing_from_columns.dart';
import '../../engine/design/foundation/pile_cap_from_model.dart';
import '../../engine/design/foundation/footing_seismic.dart';
import '../../engine/results/bill_blockers.dart';
import '../../engine/results/check.dart';
import '../../engine/results/project_reading.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/footings_for_3d.dart';
import '../../engine/results/footing_seismic.dart';
import '../../engine/input/project/combined_footing_project.dart';
import '../../engine/design/foundation/combined_footing_engine.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/geotech_project.dart';
import '../../engine/input/project/soil_inputs.dart'
    show
        kSoilFoundingDepthKey,
        kSoilUnitWeightKey,
        oldFieldNote,
        soilNumberOf;
import '../../engine/input/project/footings_inputs.dart'
    show kServiceRatioKey;
import '../../engine/results/service_ratio_read.dart'
    show ServiceRatioRead, serviceRatioReadOf;
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../widgets/pressable.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/section_card.dart';
import '../../widgets/source_mark.dart';
import '../../widgets/gap_name.dart';
import '../../engine/input/tools/number_input.dart';

/// One field the engineer sets on this screen.
class FootingField {
  const FootingField(
    this.key,
    this.labelEn,
    this.unit,
    this.start, {
    this.soilKey,
  });

  final String key;
  final String labelEn;
  final String unit;

  /// The number the field opens on, or null when it must be entered. A field
  /// that opens on a value the app chose says `default` beside it; a field that
  /// opens empty is the engineer's, and nothing is designed until it is filled.
  final double? start;

  /// The key in the soil card's module, when this field shows a number that
  /// lives there.
  ///
  /// The field keeps its place on this page and keeps typing into the project,
  /// but it types into the soil card's key: the founding level and the soil
  /// density used to have a copy each here (`footings/foundingDepth`,
  /// `footings/soilDensity`), the engine read those copies, and the number the
  /// engineer saw on the soil card reached nothing. One key, two screens that
  /// show the same number, so the two cannot disagree.
  final String? soilKey;

  bool get hasDefault => start != null;

  /// True when the number is the soil card's, and this page is one of the two
  /// places that show it.
  bool get inSoilCard => soilKey != null;
}

/// The bearing capacity, which this card reads and does not write.
///
/// It used to be the first field of [kFootingFields], written under
/// `footings/qAllow` while the soil card wrote `soil/bearing`: one number with
/// two homes, and the design read the one the engineer was not looking at. It
/// is the soil card's value now (or the lowest q_all the boreholes give at the
/// founding level), shown here with where it came from, and the soil card is
/// its only writer.
const FootingField kFootingBearing =
    FootingField('bearing', 'Allowable bearing', 'kN/m2', null);

const List<FootingField> kFootingFields = <FootingField>[
  FootingField('foundingDepth', 'Founding depth', 'm', null,
      soilKey: kSoilFoundingDepthKey),
  FootingField('cover', 'Cover', 'mm', null),
  FootingField('fcu', 'Concrete fcu', 'MPa', 30),
  FootingField('fy', 'Steel fy', 'MPa', 400),
  FootingField('serviceRatio', 'Service / factored', '', null),
  // The two densities are the project's, and they open empty: the net
  // pressure and the two weights the equilibrium checks resist with both
  // come from them, and 18 / 25 were standing in for a soil report. The soil
  // density is the soil card's unit weight, in the same key.
  FootingField('soilDensity', 'Soil density', 'kN/m3', null,
      soilKey: kSoilUnitWeightKey),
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

  /// The three equilibrium numbers' fields, by key. They are the project's and
  /// not the card's, so the controller is built from the project on first
  /// build and written back as it is typed.
  final Map<String, TextEditingController> _eq =
      <String, TextEditingController>{};


  @override
  void dispose() {
    _app?.valueRevision.removeListener(_valuesChanged);
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  /// The project the fields were read back from, or null before the first
  /// read.
  ///
  /// It used to be a `bool`, and a page whose first build happened before the
  /// project was open set it and never read the project again: the footings
  /// page then showed seven empty fields for the life of the screen. A flag
  /// that says "loaded" has to say what it loaded from, or a project that
  /// arrives late is a project this page never sees.
  Project? _loadedFor;

  /// How many lines of the bill wait on the footings design, for the sentence
  /// under the bearing pressure. Read once, when the page opens: it is a
  /// property of the bill, not of the keystroke.
  int _blockedLines = 0;

  /// The app whose values this page follows, so a value written on another
  /// page - a live load, a span, a cover - brings this one back to design on it.
  AppState? _app;

  void _valuesChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppState app0 = context.app;
    if (!identical(app0, _app)) {
      _app?.valueRevision.removeListener(_valuesChanged);
      _app = app0..valueRevision.addListener(_valuesChanged);
    }
    // The numbers are the project's, not this screen's: the 3D and the sheets
    // size the pads on the same six values, and a screen that held them in a
    // controller alone handed nothing on. A field the project has not got is
    // left on the field's own start, which is either null (his to enter) or the
    // table value the app states.
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null || identical(_loadedFor, p)) return;
    _loadedFor = p;
    if (!bearingKpaOf(p).known) {
      // The page says what the missing number costs, in lines of the bill, so
      // the engineer knows what he is unblocking before he finds the number.
      // The reading the app already computes off the UI thread, not a second
      // one on it: this call was a whole design inside didChangeDependencies,
      // 6.9 s of a blocked frame on the reference building. Null means the
      // reading is still in flight, and the page says what is missing rather
      // than printing a bill it has not read.
      final ProjectReading? reading = app.reading();
      if (reading != null) {
        _blockedLines = footingBlockedLines(reading.board);
      }
    }
    for (int i = 0; i < kFootingFields.length; i++) {
      final FootingField f = kFootingFields[i];
      final double? v = _storedIn(p, f);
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
      parseFieldNumber(_c[i].text.trim().replaceAll(',', '.'));

  /// The number the project holds for this field, wherever it lives now: the
  /// soil card's key for the two numbers that moved there, this module's key
  /// for the rest, and for the ratio only the engineer's own number - the field
  /// is an override, and an empty field means the loads decide.
  static double? _storedIn(Project p, FootingField f) {
    if (f.inSoilCard) return soilNumberOf(p, f.soilKey!).value;
    if (f.key == kServiceRatioKey) {
      final ServiceRatioRead r = serviceRatioReadOf(p);
      return r.isOverride ? r.ratio : null;
    }
    return p.maybeNumber(kFootingsModule, f.key);
  }

  /// The sentence this field prints when the number it shows came from a key an
  /// older build wrote, or null when the soil card's own key answered.
  static String? _oldFieldNote(Project? p, FootingField f) =>
      f.inSoilCard ? oldFieldNote(soilNumberOf(p, f.soilKey!)) : null;

  /// The ratio row's second line: the number the loads give, and - when the
  /// engineer's own number is what the design divides by - the fact that it is
  /// his and what he is passing up. A stored number that beats a computed one
  /// without this line is the defect, not the fix.
  static String? _ratioNote(Project? p, FootingField f) {
    if (f.key != kServiceRatioKey) return null;
    final ServiceRatioRead r = serviceRatioReadOf(p);
    if (r.computed == null) {
      return 'not computed: the loads are not all entered';
    }
    if (r.isOverride) {
      return tr('your ratio {0} is what the design divides by · the loads give {1}')
          .replaceAll('{0}', fieldText(r.ratio!))
          .replaceAll('{1}', fieldText(r.computed!));
    }
    return tr('from the loads: {0}').replaceAll('{0}', fieldText(r.computed!));
  }

  /// The same field, found by its key rather than by its place in the list: an
  /// index is a fact about the order of a list, and the numbers on this page
  /// are not.
  double? _valueOf(String key) {
    for (int i = 0; i < kFootingFields.length; i++) {
      if (kFootingFields[i].key == key) return _value(i);
    }
    return null;
  }

  /// The bearing pressure the design runs on, and where it came from.
  BearingRead get _bearing => bearingKpaOf(context.app.project);

  List<FootingField> get _missing => <FootingField>[
        // The bearing capacity is missing from the design even though it is
        // not one of this card's fields: a page that left it out of the list
        // would say every field is filled while the design refused.
        if (!_bearing.known) kFootingBearing,
        for (int i = 0; i < kFootingFields.length; i++)
          // The ratio is computed from the loads now, so an empty field is not
          // a missing input: the design is short of a ratio only when the loads
          // cannot give one and nobody overrode it.
          if (kFootingFields[i].key == kServiceRatioKey
              ? !serviceRatioReadOf(_app?.project).known
              : _value(i) == null)
            kFootingFields[i],
      ];

  /// The config the engine is asked to design on, or null while a field it
  /// needs is empty: a footing designed on a bearing pressure nobody entered is
  /// a footing for another site.
  FootingsConfig? get _config {
    if (_missing.isNotEmpty) return null;
    return FootingsConfig(
      // The soil card's number, the same one the engine reads through
      // `bearingKpaOf`: this page cannot design on a second bearing capacity.
      qAllow: _bearing.known ? _bearing.kpa : null,
      foundingDepth: _valueOf('foundingDepth'),
      // The cover he types is the cover: it is taken over the table, and the
      // screen is where he sees it.
      coverOverrideMm: _valueOf('cover'),
      correctedCover: true,
      // The cover typed above is a floor, and جدول (٤-١٣) is the other: the
      // pad is built at the greater of the two for the project's section.
      exposureSection: projectExposureSection(_app?.project),
      fcu: _valueOf('fcu'),
      fy: _valueOf('fy'),
      // Not the field's text: the ratio the design divides by comes from the
      // project's loads, and the field is an override the engineer has to state.
      serviceRatio: serviceRatioReadOf(_app?.project).ratio,
      soilDensity: _valueOf('soilDensity'),
      concreteDensity: _valueOf('concreteDensity'),
      // The equilibrium check's three inputs, read from the project the way
      // `footingsConfigOf` reads them: they are footing inputs, and a page that
      // built its own config without them left the sliding and overturning rows
      // not computed on a building whose lateral case was already there.
      frictionCoefficient:
          _app?.project?.maybeNumber(kFootingsModule, 'frictionCoefficient'),
      requiredSlidingFactor:
          _app?.project?.maybeNumber(kFootingsModule, 'requiredSlidingFactor'),
      requiredOverturningFactor: _app?.project
          ?.maybeNumber(kFootingsModule, 'requiredOverturningFactor'),
    );
  }

  FootingsDesign? _padsCache;
  int _padsKey = 0;

  /// The pile caps, cached on the same stamp as the pads: the two read one
  /// project, so a value written on another page brings both back.
  PileCapsFromModel? _capsCache;
  int _capsKey = 0;

  /// The design, read once per set of values.
  ///
  /// This page designed the whole building inside its own build method: every
  /// rebuild - a theme, a language, a scroll, a keystroke in another field -
  /// solved the columns and sized every pad again. The values it reads are the
  /// project's, and the project carries its own write stamp, so the cache is
  /// keyed on that and on the fields this page owns: the same shape the bill
  /// uses, so the two cannot disagree about which design is current.
  FootingsFromColumns? _fromColumnsCache;
  ColumnsDesign? _fromColumnsDesign;

  /// The pads, from a column design. The design object is the input and it is
  /// replaced, not mutated, so the same object is the same answer: a scroll or
  /// a keystroke on another field used to run this chain again for a design
  /// that had not changed.
  FootingsFromColumns _fromColumnsOf(ColumnsDesign design) {
    if (identical(_fromColumnsDesign, design) && _fromColumnsCache != null) {
      return _fromColumnsCache!;
    }
    _fromColumnsDesign = design;
    _fromColumnsCache = footingsFromColumns(design);
    return _fromColumnsCache!;
  }

  FootingsDesign? _padsFor(
    AppState app,
    Project? project,
    BuildingModel? model,
    FootingsConfig? config,
    ColumnEndCase? endCase,
  ) {
    if (config == null || model == null) return null;
    final int key = Object.hash(
      app.revision.value,
      app.valueRevision.value,
      project?.writeCount ?? 0,
      Object.hashAll(<String>[for (final TextEditingController c in _c) c.text]),
      endCase,
    );
    if (_padsCache == null || _padsKey != key) {
      final ColumnsConfig columnsConfig = widget.design?.config ??
          footingsColumnsConfigOf(
            model: model,
            project: project,
            fcu: config.fcu,
            fy: config.fy,
            topEndCase: endCase,
            bottomEndCase: endCase,
          );
      // The pad's load is the column's base load, so the column design has to
      // exist before the pads can: while it is still running off the main
      // isolate there is nothing to size a pad from, and the page says so.
      if (app.columnsDesignFor(columnsConfig) == null) return null;
      final FootingsDesign? pads = app.footingsFor(
        key,
        model: model,
        config: config,
        columnsConfig: columnsConfig,
        endCase: endCase,
        seismic: project == null ? null : footingSeismicOf(project),
        lateralCases: lateralCasesOf(project, model: model).cases,
      );
      if (pads == null) return null;
      _padsCache = pads;
      _padsKey = key;
    }
    return _padsCache;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;
    // The design the page reads: what a test handed it, else the project's own
    // columns, computed here with the same call the columns page makes
    // (`columns_screen.dart:210`). The route opens this page with no design at
    // all (`routes.dart`), so before this the footings page told every reader
    // "the column design did not run" and drew nothing - a page whose only
    // input was a screen he had to open first. A design is a fact about the
    // open project, not something one page passes to another.
    // The column design this page sizes its pads from, from the shared cache:
    // the same design the columns page shows, and not a second run of the whole
    // chain on the frame that is opening this one.
    final ColumnsDesign? design = widget.design ??
        (model != null
            ? app.columnsDesignFor(
                columnsConfigOf(
                  model: model,
                  project: project,
                  fcu: materialsReadiness(model.inputs).fcu,
                  fy: materialsReadiness(model.inputs).fy,
                ),
              )
            : null);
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
    final FootingsDesign? modelPads =
        _padsFor(app, project, model, config, endCase);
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
              : _fromColumnsOf(design));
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
        // The plan first: the question a reader opens this page with is how big
        // the pad is and where the column sits on it, and the page answered it
        // at the bottom, under the soil card and the checks. With no pad sized
        // yet, the grid plan says where the columns are instead of leaving the
        // page with no drawing at all.
        if (pads == null || pads.results.isEmpty)
          _gridPlan(context, t)
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '${tr('Footing plan')} — ${tr('from the design')}',
                  style: ts(context, size: 12.5).copyWith(
                    color: t.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 230,
                  child: _plan(context, t, pads.results.first, withCall: false),
                ),
                if (_config?.coverOverrideMm != null)
                  Text(
                    _planCall(pads.results.first, _config!.coverOverrideMm!),
                    textAlign: TextAlign.center,
                    style: ts(context, size: 12, color: t.muted),
                  ),
              ],
            ),
          ),
        SectionCard(
          title: tr('The soil and the materials'),
          subtitle: tr('From the report and the project'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _bearingRow(context, t),
              for (int i = 0; i < kFootingFields.length; i++)
                _field(context, i, t),
              // The three numbers the sliding and overturning rows are
              // compared with. They are the project's, so the card prints where
              // they came from: a value with no mark is read as the app's, and
              // a value the engineer wrote read as the app's is the same defect
              // as a default that never leaves.
              _equilibriumInput(
                context,
                t,
                label: 'Friction coefficient',
                key: 'frictionCoefficient',
                value: project?.maybeNumber(kFootingsModule, 'frictionCoefficient'),
              ),
              _equilibriumInput(
                context,
                t,
                label: 'Required sliding factor',
                key: 'requiredSlidingFactor',
                value: project?.maybeNumber(kFootingsModule, 'requiredSlidingFactor'),
              ),
              _equilibriumInput(
                context,
                t,
                label: 'Required overturning factor',
                key: 'requiredOverturningFactor',
                value: project?.maybeNumber(kFootingsModule, 'requiredOverturningFactor'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _combinedSection(context, t),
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
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (out?.notComputed != null && config != null)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('The footings are not measured from the columns'),
            child: BidiText(
              model == null && modelGaps.isNotEmpty
                  ? '${tr('The building model is not entered')}: '
                        '${modelGaps.map(gapName).join(' · ')}'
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
                _header(context, t),
                // The engine refused to wire the lateral cases to the columns,
                // and it used to say so to nobody: the row printed "not
                // computed" over a horizontal load the engineer had already
                // entered, and he went back and entered it again. The sentence
                // is the engine's, printed where the table it belongs to is.
                if (pads.lateralRefusalKey != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 2),
                    child: Text(
                      trf(pads.lateralRefusalKey!, pads.lateralRefusalArgs),
                      key: const ValueKey<String>('footings-lateral-refusal'),
                      style: ts(context, size: 12, color: t.amber),
                    ),
                  ),
                // A table with no row says why it has none. The count in the
                // card's subtitle was "0" and the reason lived in the engine's
                // own lists, which the page never printed: an empty table under
                // a heading reads as a broken app, not as a design waiting on a
                // number.
                if (pads.results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 2),
                    child: BidiText(
                      '${tr('no footing is designed')}: '
                      '${<String>[
                        ...pads.missing.map((String k) => tr(k)),
                        ...pads.skipped.map(
                          (FootingSkipped s) => '${s.column}: '
                              '${s.reasons.map((FootingReason r) => trf(r.key, r.args)).join(' · ')}',
                        ),
                        if (pads.missing.isEmpty && pads.skipped.isEmpty)
                          tr('the columns carry no base load the footings can '
                              'size a pad on'),
                      ].join(' · ')}',
                      style: ts(context, size: 12, color: t.amber),
                    ),
                  ),
                // The sentence names the field; the step is a page, and a page
                // he has to find is the same as no answer. The end condition is
                // entered on the columns page, and a new project does not carry
                // one: the store seeds a stair's landing support and not this.
                if (pads.results.isEmpty &&
                    project?.maybeNumber('model', 'columnEndCase') == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: TextButton.icon(
                      key: const ValueKey<String>('footings-open-columns'),
                      onPressed: () => context.app.setNav('columns'),
                      icon: const Icon(Icons.straighten, size: 18),
                      label: Text(tr('Enter the column end condition')),
                    ),
                  ),
                for (int i = 0; i < pads.results.length; i++)
                  _row(
                    context,
                    t,
                    pads.results[i],
                    pads.inputs[i],
                    shareTheReason: allShareTheReason,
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
            child: BidiText(
              '${tr('missing')}: '
              '${_missing.map((FootingField f) => tr(f.labelEn)).join(' · ')}',
              style: ts(context, size: 12.5, color: t.amber),
            ),
          ),
        if (project != null)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: _pileCaps(context, t, app, project, model, design),
          ),
      ],
    );
  }

  /// The pile caps: one per column, on the column's own load and the ground's
  /// own capacity.
  ///
  /// It is a section of this page and not a page of its own because a cap is
  /// the same decision as a pad: the same columns, the same loads, the same
  /// ground. The page shows both, and the engineer sees which column went to
  /// piles without opening a second screen.
  Widget _pileCaps(
    BuildContext context,
    AppTokens t,
    AppState app,
    Project project,
    BuildingModel? model,
    ColumnsDesign? design,
  ) {
    final int key = Object.hash(
      app.valueRevision.value,
      project.writeCount,
      design?.groups.length,
    );
    if (_capsCache == null || _capsKey != key) {
      _capsCache = design == null
          ? const PileCapsFromModel(
              refusal: 'the column design did not run, so there is no load to '
                  'put on a pile',
            )
          : pileCapsFromColumns(
              design,
              config: pileDesignConfigOf(project),
              model: model,
            );
      _capsKey = key;
    }
    final PileCapsFromModel caps = _capsCache!;
    return SectionCard(
      title: tr('Pile caps'),
      subtitle: tr('under each column, on its own load'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (caps.missing.isNotEmpty)
            BidiText(
              '${tr('missing')}: '
              '${caps.missing.map((String k) => tr(k)).join(' · ')}',
              style: ts(context, size: 12.5, color: t.amber),
            )
          else if (caps.refusal != null)
            BidiText(
              tr(caps.refusal!),
              style: ts(context, size: 12.5, color: t.amber),
            )
          else ...<Widget>[
            for (final PileCapAtColumn c in caps.caps) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 46,
                      child: Text(
                        c.column,
                        style: ts(context, size: 13, weight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${c.count} \u00d7 \u03c6${c.input.pileDiameterMm.toStringAsFixed(0)} mm'
                            ' \u00b7 '
                            '${(c.lengthMm / 1000).toStringAsFixed(2)} \u00d7 '
                            '${(c.widthMm / 1000).toStringAsFixed(2)} \u00d7 '
                            '${(c.thicknessMm / 1000).toStringAsFixed(2)} m',
                            textDirection: TextDirection.ltr,
                            style: ts(context, size: 12.5),
                          ),
                          Text(
                            c.result?.overall ?? tr('Not computed'),
                            style: ts(
                              context,
                              size: 10.5,
                              color: (c.result?.overLimit ?? 0) > 0
                                  ? t.rose
                                  : t.faint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            for (final (String code, String why) in caps.refused)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: BidiText(
                  '$code \u00b7 ${tr('No pile cap')}: ${tr(why)}',
                  style: ts(context, size: 11, color: t.rose),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _field(BuildContext context, int i, AppTokens t) {
    final FootingField f = kFootingFields[i];
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr(f.labelEn), style: ts(context, size: 13)),
                if (_oldFieldNote(context.app.project, f) != null)
                  Text(
                    tr(_oldFieldNote(context.app.project, f)!),
                    style: ts(
                      context,
                      size: 9.5,
                      color: t.warn,
                      height: 1.3,
                    ),
                  ),
                if (_ratioNote(context.app.project, f) != null)
                  Text(
                    // Through the dictionary: the note is composed in English
                    // and printed here, so without tr() the one line that says
                    // why the ratio is a dash was the line an Arabic reader
                    // could not read. The dictionary has both sentences.
                    tr(_ratioNote(context.app.project, f)!),
                    style: ts(
                      context,
                      size: 9.5,
                      color: t.faint,
                      height: 1.3,
                    ),
                  ),
              ],
            ),
          ),
          // The mark says "the engine's number, not yours", so it may not
          // outlive the number: a field the engineer typed reads `default`
          // while it holds 35, and the next reader takes 35 for a value the
          // app chose. It shows only while the field still holds the number the
          // engine started it on.
          if (f.hasDefault && _value(i) == f.start)
            const SourceMark(source: ValueSource.engineDefault),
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
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\u0660-\u0669\-]')),
              ],
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (String text) {
                // Written into the project as it is typed, so the pad the 3D
                // draws is the pad this screen designed. An emptied field is
                // cleared, not set to zero.
                final double? v =
                    parseFieldNumber(text.trim().replaceAll(',', '.'));
                // The two numbers that live on the soil card are written where
                // they live, and an older copy in this module goes out with the
                // write: one key, so this page and the soil card cannot show
                // two numbers for one value.
                if (f.inSoilCard) {
                  context.app.writeSoilNumber(f.soilKey!, v);
                } else if (f.key == kServiceRatioKey) {
                  // An override, stated: the number and the flag that makes it
                  // win over the loads are written together, and clearing the
                  // field takes the flag out so the loads decide again.
                  context.app.writeServiceRatioOverride(v);
                } else {
                  context.app.writeValue(kFootingsModule, f.key, v);
                }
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
    return row;
  }

  /// The allowable bearing capacity: read from the soil card (or the boreholes
  /// at the founding level), printed with where it came from, and not editable
  /// here.
  ///
  /// It is the one number in this card the app will never stand in for - a
  /// geotechnical reading, and a pad designed on a guess is a pad for another
  /// site - and it is also the one number this card must not own: an engineer
  /// who typed it here and a soil card that typed it there is one value with
  /// two homes, and the design read the one he was not looking at.
  Widget _bearingRow(BuildContext context, AppTokens t) {
    final BearingRead b = _bearing;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      tr(kFootingBearing.labelEn),
                      style: ts(context, size: 13),
                    ),
                    Text(
                      b.known
                          ? tr(b.note)
                          : tr('not entered: the soil card holds no bearing '
                                'pressure'),
                      style: ts(
                        context,
                        size: 9.5,
                        color: b.known ? t.faint : t.warn,
                        height: 1.3,
                      ),
                    ),
                    // The row above is read-only, and this is the line that says
                    // so and says where to go: the number is the soil card's,
                    // and a row that shows it without a door reads as a field
                    // that ignores what is typed into it.
                    Pressable(
                      onTap: () => context.app.setNav('inputs'),
                      tooltip: tr('open the soil card'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              // The number above this chip is the layers'
                              // when the boreholes carry a q_all at the founding
                              // level, and the typed number only when they do
                              // not. A chip that said "from the soil card" over
                              // a layer's number is the label contradicting the
                              // note beside it.
                              tr(b.fromLayers
                                  ? 'from the boreholes'
                                  : 'from the soil card'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(context, size: 9.5, color: t.muted),
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            Icons.arrow_outward,
                            size: 11,
                            color: t.muted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 96,
                child: Text(
                  b.known ? fieldText(b.kpa) : '\u2014',
                  key: const ValueKey<String>('bearing-read-only'),
                  textAlign: TextAlign.center,
                  style: ts(context, size: 14, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 46,
                child: Text(
                  kFootingBearing.unit,
                  style: ts(context, size: 11, color: t.muted),
                ),
              ),
            ],
          ),
          if (!b.known)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                trf(
                  'without it the footings are not designed, and {0} lines of the bill stay without a number',
                  <String>['$_blockedLines'],
                ),
                style: ts(context, size: 10.5, color: t.warn, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, AppTokens t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: <Widget>[
            for (final (String label, int flex) in <(String, int)>[
              ('Code', 2),
              ('Pu', 3),
              ('Mx', 3),
              ('My', 3),
              ('Size', 4),
              ('q max', 3),
              ('Uti', 3),
              ('Ns', 2),
              // Two, not one: `Eq` at one column-width broke into `E` over
              // `q` on a 360-wide phone, and a header read as two letters is
              // a header nobody reads.
              ('Eq', 2),
              ('B', 1),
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

  /// The footing's plan, drawn by the painter the report already uses: one
  /// drawing of one footing, so the page and the sheet cannot disagree.
  ///
  /// A footing with no plan says which number is missing instead of showing an
  /// empty box: the cover it was designed with is the one number the plan
  /// needs and the result does not carry, and an empty rectangle reads as a
  /// footing with nothing in it rather than as a page that could not draw.
  /// The call a fixer reads off the plan: the cover, the bar and its two
  /// spacings, and the depth the footing was designed at, in words.
  String _planCall(FootingResult r, double cover) =>
      '${tr('Cover')} ${cover.toStringAsFixed(0)} · '
      'Ø${r.barDiaMm.toStringAsFixed(0)}@'
      '${r.spacingB.round()}'
      '${r.spacingB.round() == r.spacingL.round() ? ' ${tr('each way')}' : ' / ${r.spacingL.round()}'}'
      ' · ${tr('Thickness')} ${r.thicknessMm.toStringAsFixed(0)}';

  /// The plan of the grid, for a project whose footings are not sized yet.
  ///
  /// Without it the page opened on a soil card and a list of checks and drew
  /// nothing at all, so a reader could not tell a page waiting for him from a
  /// page with nothing on it. The columns are drawn where the grid puts them;
  /// the pads are not, because no pad has been sized.
  Widget _gridPlan(BuildContext context, AppTokens t) {
    final BuildingModel? m = context.app.model;
    final List<double> xs = m?.xSpans ?? const <double>[];
    final List<double> ys = m?.ySpans ?? const <double>[];
    if (xs.isEmpty || ys.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(
          '${tr('Not drawn')}: ${tr('the grid has no spans yet')}',
          style: ts(context, size: 11.5, color: t.amber),
        ),
      );
    }
    final double sideMm = (m?.columnSideM ?? 0) * 1000;
    final double totalX = xs.fold(0.0, (double a, double b) => a + b);
    final double totalY = ys.fold(0.0, (double a, double b) => a + b);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '${tr('Footing plan')} — ${tr('from the inputs')}',
            style: ts(context, size: 12.5).copyWith(
              color: t.text,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 230,
            child: CustomPaint(
              painter: FootingsGridPainter(
                xSpansM: xs,
                ySpansM: ys,
                columnMm: sideMm,
                callLabel: '${tr('from the inputs')} · '
                    '${tr('the grid')} ${_gridNum(totalX)} × ${_gridNum(totalY)} '
                    '${tr('m')} · ${tr('the column')} ${sideMm.round()}',
                tokens: t,
                fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily ??
                    'Inter',
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }

  static String _gridNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  Widget _plan(BuildContext context, AppTokens t, FootingResult r,
      {bool withCall = true}) {
    final double? cover = _config?.coverOverrideMm;
    if (cover == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          '${tr('Not drawn')}: ${tr('the footing plan needs the cover it was designed with')}',
          style: ts(context, size: 11.5, color: t.amber),
        ),
      );
    }
    if (r.sizeBM <= 0 || r.sizeLM <= 0 || r.barsB <= 0 || r.barsL <= 0) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          '${tr('Not drawn')}: ${tr('the footing has no size or no mesh to draw')}',
          style: ts(context, size: 11.5, color: t.amber),
        ),
      );
    }
    final FootingPlanPainter plan = FootingPlanPainter(
      sizeBM: r.sizeBM * 1000,
      sizeLM: r.sizeLM * 1000,
      columnBMm: r.columnBMm,
      columnHMm: r.columnHMm,
      barsB: r.barsB,
      barsL: r.barsL,
      spacingBMm: r.spacingB,
      spacingLMm: r.spacingL,
      coverMm: cover,
      // The bar the design used, not a page setting: nothing on this page ever
      // wrote `footingBarMm`, so the fallback was the only value this line
      // could read and the plan would have stayed Ø16 the day the design used
      // another bar. The result carries the one the engine counted on.
      barDiaMm: r.barDiaMm,
      bandWidthMm: r.bandWidthBMm,
      // The call a fixer reads off the plan: the cover, the bar and its two
      // spacings, and the depth the footing was designed at. The same four
      // numbers the table prints - on the drawing they are read while looking
      // at the mesh, which is where they are needed.
      // The call in words, not with a slash: `Ø16@200/200` reads as "200 in
      // both directions" and as "200 in two layers", and a man reading a
      // bar call off a drawing does not stop to ask which.
      callLabel: withCall ? _planCall(r, cover) : '',
      t: t,
    );
    if (plan.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          '${tr('Not drawn')}: ${tr('the footing has no size or no mesh to draw')}',
          style: ts(context, size: 11.5, color: t.amber),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AspectRatio(
        aspectRatio: r.sizeBM / r.sizeLM,
        child: SizedBox.expand(child: CustomPaint(painter: plan)),
      ),
    );
  }

  /// The combined footings the project holds.
  ///
  /// A combined footing is not in the building model: it is designed on its own
  /// page and the project keeps it, so this section is the one place on the
  /// footings page that shows what the project holds. It carries the six
  /// numbers a man checks before he prints the sheet - the two columns, the
  /// spacing, the width, the length and the thickness - and it names what the
  /// design is still waiting for instead of printing a size that was never
  /// designed. The length is the designed length, because the footing's length
  /// is an answer and not an input.
  Widget _combinedSection(BuildContext context, AppTokens t) {
    final Project? project = context.app.project;
    final CombinedFootingProject cf = CombinedFootingProject.read(project);
    final CombinedFootingInput i = cf.input;
    final CombinedFootingDesign? design = CombinedFootingDesign.tryFrom(i);
    String mm(double v) => '${v.round()} mm';

    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 130,
            child: Text(label, style: ts(context, size: 12.5, color: t.muted)),
          ),
          Expanded(
            child: Text(value, style: ts(context, size: 12.5)),
          ),
        ],
      ),
    );

    return SectionCard(
      title: tr('Combined footings'),
      // No count here. The card is about one footing, so "1" and "0" are the
      // same fact the body already prints as a state, and a number beside a
      // state reads as a contradiction: a zero above "not entered" looks like a
      // computed nought. The body says which state it is.
      subtitle: null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!cf.edited)
            BidiText(
              '${tr('Combined footings')} · ${tr('not entered')}',
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            line(
              tr('Columns'),
              '${mm(i.c1xMm)} × ${mm(i.c1yMm)}  ·  ${mm(i.c2xMm)} × ${mm(i.c2yMm)}',
            ),
            line(tr('spacing'), mm(i.spacingMm)),
            line(tr('Width'), mm(i.widthMm)),
            line('L', design == null ? '—' : mm(design.lengthMm)),
            line(tr('Thickness'), mm(i.thicknessMm)),
            if (design == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: BidiText(
                  '${tr('not entered')}: ${i.missing.join(' · ')}',
                  style: ts(context, size: 12, color: t.rose),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// One of the equilibrium check's three inputs, with where it came from.
  ///
  /// A row, not a field: these are the project's numbers and this page does not
  /// edit them yet. `not entered` is the state that matters - the check says
  /// which input it is waiting for, and the card says the same thing in the
  /// place the reader looks first.
  /// One of the three numbers the sliding and overturning rows are compared
  /// with. It was a read-only line: the engine read `footings/<key>`, this card
  /// printed it, and nothing in the app wrote it - so a project that was not the
  /// reference building could not make the two checks at all, and 24 rows said
  /// "not computed" with no door to the input.
  ///
  /// An empty field is `null`, which is "not entered" and not zero: the factor
  /// is the engineer's decision about the ground, and a number written here
  /// would be the app choosing it.
  Widget _equilibriumInput(
    BuildContext context,
    AppTokens t, {
    required String label,
    required String key,
    required double? value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(tr(label), style: ts(context, size: 13))),
          if (value != null)
            // The number is the project's now that the field exists.
            const SourceMark(source: ValueSource.project),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: TextField(
              key: ValueKey<String>(key),
              controller: _eq[key] ??= TextEditingController(
                text: value == null ? '' : fieldText(value),
              ),
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
              ],
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: InputDecoration(isDense: true, hintText: tr('not entered')),
              onChanged: (String text) {
                // Written as it is typed; an emptied field is cleared, not set
                // to zero, so the check refuses instead of comparing with 0.
                final double? v =
                    parseFinite(text.trim().replaceAll(',', '.'));
                context.app.writeValue(kFootingsModule, key, v);
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }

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
    // The cell carries the first of the two checks that is not a pass. The
    // two are built from their own missing lists, so `overturning` can be not
    // computed while `sliding` is: `fail ? cross : tick` printed a green tick
    // over a check nobody made, and a tick is the verdict the reader takes.
    final String eqCell = !eqComputed
        ? '—'
        : (eq.sliding.verdict != CheckVerdict.pass
                ? eq.sliding.verdict
                : eq.overturning.verdict)
            .mark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border, width: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _plan(context, t, r),
          // The footing's own line: its code and its size, whole. Ten columns
          // in one row on a 360-wide phone printed "C..." and "2...243": the
          // code and the size cut in half are the two numbers this row exists
          // for, and a table that hides them is a table nobody can read.
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(r.code,
                  style: ts(context, size: 12.5, weight: FontWeight.w700)),
              const SizedBox(width: 8),
              Text(
                '${r.sizeBM.toStringAsFixed(2)}\u00d7'
                '${r.sizeLM.toStringAsFixed(2)} m',
                style: ts(context, size: 11.5, color: t.muted),
              ),
              const Spacer(),
              // The engine's own glyph for the state, not a two-way choice:
              // the ternary sent every state that was not a failure to a green
              // tick, and a bearing that was never computed is not a pass.
              Text(
                r.bearing.verdict.mark,
                style: ts(context,
                    size: 12,
                    color: r.bearing.verdict.isFailure
                        ? t.rose
                        : r.bearing.verdict == CheckVerdict.pass
                            ? t.green
                            : t.amber),
              ),
            ],
          ),
          const SizedBox(height: 3),
          // The numbers under it, wrapped: a narrow page pushes the last one to
          // a second line instead of cutting any of them, and each is set in
          // its own left-to-right run so "Pu 977 kN" is not reordered by the
          // Arabic paragraph it sits in.
          Wrap(
            spacing: 10,
            runSpacing: 2,
            children: <Widget>[
              for (final (String k, String v) in <(String, String)>[
                ('Pu', '${n(r.puKN)} kN'),
                ('Mx', f.momentsEntered ? '${n(f.mxKNm)} kN\u00b7m' : '\u2014'),
                ('My', f.momentsEntered ? '${n(f.myKNm)} kN\u00b7m' : '\u2014'),
                (
                  'q',
                  r.momentsNotComputed != null || r.maxGrossPressure == null
                      ? '\u2014'
                      : '${n(r.maxGrossPressure!)} kN/m\u00b2',
                ),
                (
                  'u',
                  r.momentsNotComputed == null && r.utilisation != null
                      ? r.utilisation!.toStringAsFixed(2)
                      : '\u2014',
                ),
                ('N',
                    f.seismicAxialKN == null
                        ? '\u2014'
                        : '${n(f.seismicAxialKN!)} kN'),
                ('EQ', eqCell),
              ])
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('$k $v', style: ts(context, size: 11)),
                ),
            ],
          ),
          // A row whose moments were never entered is not a design: the
          // sentence is printed where the utilisation would be.
          if (r.kernRefusal != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: BidiText(tr(r.kernRefusal!), style: ts(context, size: 11)),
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
                child: BidiText(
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
                  child: BidiText(
                    '${tr(c.nameKey)}: '
                    '${c.value?.toStringAsFixed(1)} < '
                    '${c.limit?.toStringAsFixed(1)} ${c.unit}',
                    style: ts(context, size: 10.5, color: t.rose),
                  ),
                ),
          // The bearing under the column, 4-2-4-1 p.4-49, with its own numbers:
          // a tick in the B column and nothing else leaves the reader to trust
          // a verdict instead of reading the division.
          // A check with no number says so in the engine's own word. It cannot
          // happen today - bearingCheck states both cells on every path - but
          // the `?? 0` here would print `0 kN <= 0 kN`, and that division reads
          // as a pass on a check nobody made. The guard is what stops the zero
          // from ever standing in for an answer.
          // The soil's own capacity, named as the soil's: the concrete bearing
          // line below it carries a number in the thousands of kN, and a reader
          // who takes that number for the ground's capacity reads a footing as
          // ten times safer than the soil it stands on. One line each, each
          // saying which check it is.
          if (r.maxGrossPressure != null && _bearing.known)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: BidiText(
                '${tr('Soil capacity')}: '
                '${trf('the pressure is {0} ≤ the allowable {1} kN/m2', <String>[
                  r.maxGrossPressure!.toStringAsFixed(0),
                  _bearing.kpa.toStringAsFixed(0),
                ])}'
                ' · ${tr('utilisation')} '
                '${r.utilisation?.toStringAsFixed(2) ?? '-'}',
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
          if (r.bearing.value != null && r.bearing.limit != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  BidiText(
                    // The demand first and named, the resistance second and
                    // named. Two bare numbers with a sign between them read
                    // backwards on an Arabic line - the capacity came first and
                    // a passing footing read as a failing one - and the
                    // engine's numbers are newtons while the row said kN, which
                    // is the same defect one digit over.
                    '${tr('Concrete bearing under the column')}: '
                    '${trf('the demand is {0} kN', <String>[((r.bearing.value ?? 0) / 1000).toStringAsFixed(0)])} '
                    '${r.bearing.verdict == CheckVerdict.fail ? '>' : '≤'} '
                    '${trf('the resistance is {0} kN', <String>[((r.bearing.limit ?? 0) / 1000).toStringAsFixed(0)])}',
                    style: ts(
                      context,
                      size: 10.5,
                      color: r.bearing.verdict == CheckVerdict.fail ? t.rose : t.faint,
                    ),
                  ),
                  // The clause on its own line and in one piece. Inside the
                  // sentence above, the line broke at the space before the
                  // number and left «4-2-4-1» alone at the right edge: a clause
                  // number split from its word is a clause the reader has to go
                  // looking for. A short line of its own does not break.
                  BidiText(
                    '${tr('clause')} ${r.bearing.source.reference}',
                    style: ts(context, size: 10.5, color: t.faint),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: BidiText(
                '${tr(r.bearing.nameKey)} 4-2-4-1: '
                '${tr(r.bearing.verdict.label())}',
                style: ts(context, size: 10.5, color: t.amber),
              ),
            ),
          // The lift-off, in its own words under the row: the table's columns
          // carry what the pad was sized on, and a footing the earthquake holds
          // down can be the one that lifts up. A row with no line here reads as
          // a footing that stays down.
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: BidiText(
              // The state, and only the state, under each pad: one pad can
              // lift while the next does not, so the line stays per row - but
              // the why is a paragraph, and nine of them is nine paragraphs
              // under nine numbers. The report carries the why.
              r.uplift.verdict == CheckVerdict.notComputed
                  ? tr('uplift is not verified')
                  : '${tr(r.uplift.nameKey)}: ${r.uplift.note()}',
              style: ts(
                context,
                size: 10.5,
                color: r.uplift.verdict == CheckVerdict.fail
                    ? t.rose
                    : (r.uplift.verdict == CheckVerdict.notComputed
                        ? t.amber
                        : t.faint),
              ),
            ),
          ),
          // Which combination the size came from. A footing the earthquake is
          // holding up is a different footing from one the gravity load holds,
          // and the row does not leave the reader to guess which it is.
          if (r.governingCombination.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: BidiText(
                '${tr('the governing combination')}: '
                '${tr(r.governingCombination)}',
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
          if (r.momentsNotComputed != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: BidiText(
                tr(r.momentsNotComputed!),
                style: ts(context, size: 10.5, color: t.rose),
              ),
            ),
        ],
      ),
    );
  }
}
