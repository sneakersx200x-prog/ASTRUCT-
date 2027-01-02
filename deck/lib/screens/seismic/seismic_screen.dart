import 'dart:isolate';

import 'package:flutter/material.dart';

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/design/misc/frame3_for_model.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/seismic/seismic_detailing.dart';
import 'footing_detailing_clause.dart';
import '../../engine/design/seismic/seismic_engine.dart';
import '../../engine/design/seismic/seismic_gates.dart';
import '../../engine/input/project/climate_project.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/site/site_gate.dart';
import '../../engine/input/site/place_table.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/results/footing_seismic.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/model/model_from_project.dart';
import '../../engine/design/quantities/storey_weights.dart';
import '../../engine/results/project_reading.dart';
import '../../engine/results/wind_base.dart';
import '../../engine/input/project/seismic_project.dart';
import '../../engine/results/seismic_base_shear.dart';
import '../../engine/input/tools/number_input.dart';
import '../../design/sheet_value.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../state/app_state.dart';
import '../../theme/field_text.dart';
import '../../widgets/check_row.dart';
import '../../widgets/storey_weight_notes.dart';
import '../../painters/seismic_elevation_painter.dart';
import '../../widgets/section_card.dart';
import '../../widgets/site_gate_card.dart';
import '../../painters/drawing_words.dart';

/// The seismic module, end to end: the questions, the base shear, and every
/// reason the number is the number.
///
/// The page prints all sixteen gates and all four checks, not a summary. That is
/// the difference between this page and a spreadsheet: the sheet says R = 5.00
/// because table (8-8) says so, and this page says R = 4.25 because twelve
/// requirements of the grade are not met, and names them.
class SeismicScreen extends StatefulWidget {
  const SeismicScreen({super.key, this.initial});

  /// Given in a test, so a render can be a stated building.
  final SeismicInput? initial;

  @override
  State<SeismicScreen> createState() => _SeismicScreenState();
}

class _SeismicScreenState extends State<SeismicScreen> {
  static const String _module = kSeismicModule;

  final TextEditingController _place = TextEditingController();

  /// The line under the place field when the place came from the site page.
  String? _siteNote;
  final TextEditingController _ag = TextEditingController();
  final TextEditingController _planL = TextEditingController();
  /// How many frames resist lateral load in this direction. Required by the
  /// frame, which divides the base shear by it: a count of none is no lateral
  /// load, not one frame carrying the building.
  final TextEditingController _framesX = TextEditingController();

  /// The building's own grid, for the two frame counts to be read against.
  /// Null when no project is open, and the field then says '?' rather than a
  /// number the app made up.
  LateralGrid? get _grid {
    final BuildingModel? m = context.app.model;
    return m == null ? null : lateralGridOf(m);
  }
  final TextEditingController _framesY = TextEditingController();
  final TextEditingController _planB = TextEditingController();
  final TextEditingController _analysisPeriod = TextEditingController();
  final TextEditingController _massRatio = TextEditingController();
  final TextEditingController _friction = TextEditingController();

  /// The two factors the equilibrium checks are held to. They are the
  /// engineer's, not the code's: the code asks for the check and prints no
  /// factor, so a project without them prints "not computed" for sliding and
  /// overturning on every footing - and until these two fields existed there
  /// was nowhere to put them, so no project this app could produce ever
  /// computed either check.
  final TextEditingController _reqOverturning = TextEditingController();
  final TextEditingController _reqSliding = TextEditingController();

  /// The storey rows, each its own four controllers so a rebuild never loses
  /// what was typed.
  final List<_StoreyRow> _storeys = <_StoreyRow>[];

  SpectralType? _type;
  SoilClass? _soil;
  ImportanceGroup? _importance;
  BuildingUse? _use;
  StructuralSystem? _system;
  DuctilityLevel? _ductility;
  StructuralMaterial _material = StructuralMaterial.reinforcedConcrete;
  PeriodSource? _periodSource;
  bool? _regularPlan;
  bool? _regularElevation;

  /// A page handed its inputs by the caller is already loaded: the
  /// project must not overwrite what the caller gave it.
  bool _appliedInitial = false;

  /// The project this page last read its fields from: the identity, not a
  /// flag, so a page opened before the project exists loads when it arrives.
  Project? _loadedFor;

  /// The storey weights the model gives this building, or null when the model
  /// cannot give them. The page asked for these numbers as typed input, and a
  /// weight typed from the slab alone is a weight 30% short of the building -
  /// the beams, the columns and the stair were never in it.
  StoreyWeights? _weights;

  /// The storey numbers whose dead or live weight was typed over the model's
  /// number. The line under the table names them, so a weight that is not the
  /// model's is a weight the reader can see is not the model's.
  final Set<int> _overridden = <int>{};

  @override
  void initState() {
    super.initState();
    final SeismicInput? i = widget.initial;
    if (i != null) {
      _apply(i);
      _appliedInitial = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppState app0 = context.app;
    if (!identical(app0, _app)) {
      _app?.valueRevision.removeListener(_valuesChanged);
      _app = app0..valueRevision.addListener(_valuesChanged);
    }
    if (_appliedInitial) return;
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final Project? p = context.app.project;
    if (p == null) return;
    final String? raw = p.modules[_module]?[kSeismicInputKey] as String?;
    final SeismicInput? saved = decodeSeismicInput(raw);
    if (saved != null) _apply(saved);
    _refreshWeights();
    _seedFromModel();
    // The site page is the one record of the place, so this page does not ask
    // the same question a second time: a project whose site was read there
    // opens here on that place, and the line under the field says where it
    // came from. A field the engineer already filled is left as he left it.
    final ClimateInput? climate = decodeClimateInput(
      p.value<String>(kClimateModule, kClimateInputKey),
    );
    final CodePlace? place = codePlaceById(climate?.placeId);
    if (place != null) {
      if (_place.text.trim().isEmpty) _place.text = place.labelAr;
      if (_ag.text.trim().isEmpty && climate?.agManual != null) {
        _ag.text = '${climate!.agManual}';
      }
      _siteNote = trf('the site page holds this place: {0}', <String>[
        place.labelAr,
      ]);
    }
    final int? framesX = framesInDirectionOf(p, alongX: true);
    final int? framesY = framesInDirectionOf(p, alongX: false);
    if (framesX != null) _framesX.text = '$framesX';
    if (framesY != null) _framesY.text = '$framesY';
  }

  void _apply(SeismicInput i) {
    _place.text = i.place ?? '';
    _ag.text = i.agG == null ? '' : '${i.agG}';
    _planL.text = i.planLengthM == null ? '' : '${i.planLengthM}';
    _planB.text = i.planWidthM == null ? '' : '${i.planWidthM}';
    _analysisPeriod.text = i.analysisPeriodS == null
        ? ''
        : '${i.analysisPeriodS}';
    _massRatio.text = i.participatingMassRatio == null
        ? ''
        : '${i.participatingMassRatio}';
    _friction.text = i.frictionCoefficient == null
        ? ''
        : '${i.frictionCoefficient}';
    _reqOverturning.text = i.requiredOverturningFactor == null
        ? ''
        : '${i.requiredOverturningFactor}';
    _reqSliding.text = i.requiredSlidingFactor == null
        ? ''
        : '${i.requiredSlidingFactor}';
    _type = i.spectralType;
    _soil = i.soil;
    _importance = i.importance;
    _use = i.use;
    _system = i.system;
    _ductility = i.ductility;
    _material = i.material;
    _periodSource = i.periodSource;
    _regularPlan = i.regularInPlan;
    _regularElevation = i.regularInElevation;
    _storeys
      ..clear()
      ..addAll(i.storeys.map(_StoreyRow.fromStorey));
    // The rows the reader could not use come back as short rows, with what was
    // typed still in them: the refusal names a row he can see and finish.
    for (final List<double?> r in i.storeysDropped) {
      final _StoreyRow row = _StoreyRow();
      for (int k = 0; k < r.length && k < 4; k++) {
        final double? v = r[k];
        if (v == null) continue;
        <TextEditingController>[
          row.height,
          row.dead,
          row.live,
          row.drift,
        ][k].text = fieldText(v);
      }
      _storeys.add(row);
    }
    if (_storeys.isEmpty) _storeys.add(_StoreyRow());
  }

  /// The app whose values this page follows, so a value written on another
  /// page - a bearing pressure, a density, a grade - brings the bases listed
  /// here back to design on it.
  AppState? _app;

  void _valuesChanged() {
    _refreshWeights();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _app?.valueRevision.removeListener(_valuesChanged);
    for (final TextEditingController c in <TextEditingController>[
      _place,
      _ag,
      _planL,
      _planB,
      _analysisPeriod,
      _massRatio,
      _friction,
      _reqOverturning,
      _reqSliding,
    ]) {
      c.dispose();
    }
    for (final _StoreyRow r in _storeys) {
      r.dispose();
    }
    super.dispose();
  }

  double? _n(TextEditingController c) => parseNumber(c.text);

  /// The model's numbers, from the state's own reading.
  ///
  /// This called `ProjectReading.read(project: p, model: m)` here, which walks
  /// the whole bill - the pads included - inside `didChangeDependencies`, so
  /// the page's first frame waited for it: measured at 4,528 ms on the
  /// reference project. The state already reads the project, off the main
  /// isolate, and hands out the same object; a second copy built here was both
  /// the cost and a second answer to one question. While it is in flight the
  /// reading is the previous one and the weights wait for it - the storey
  /// table already prints its own not-computed state for a project with no
  /// model, so nothing new appears on the page.
  void _refreshWeights() {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) {
      _weights = null;
      return;
    }
    final BuildingModel? m = modelFor3D(p);
    if (m == null) {
      _weights = null;
      return;
    }
    final ProjectReading? reading = app.reading();
    if (reading == null) {
      _weights = null;
      return;
    }
    _weights = storeyWeightsOf(project: p, model: m, reading: reading);
  }

  /// A project that has never held a storey weight opens with the model's: the
  /// page asks the engineer to overrule a number, not to invent one.
  void _seedFromModel() {
    final StoreyWeights? w = _weights;
    if (w == null || w.storeys.isEmpty) return;
    final bool typed = _storeys.any(
      (_StoreyRow r) =>
          parseNumber(r.dead.text) != null || parseNumber(r.live.text) != null,
    );
    final Project? p = context.app.project;
    final BuildingModel? m = p == null ? null : modelFor3D(p);
    final List<StoreySeed> seeds = storeySeedsFrom(
      w,
      storeyHeights: m?.storeyHeights,
      alreadyTyped: typed,
    );
    if (seeds.isEmpty) return;
    for (final _StoreyRow r in _storeys) {
      r.dispose();
    }
    _storeys.clear();
    for (final StoreySeed s in seeds) {
      final _StoreyRow r = _StoreyRow();
      if (s.heightM != null) r.height.text = fieldText(s.heightM);
      r.dead.text = fieldText(s.deadKN);
      r.live.text = fieldText(s.liveKN);
      _storeys.add(r);
    }
  }

  SeismicInput get _input {
    final _StoreysRead rows = _readStoreys(_storeys);
    return SeismicInput(
      place: _place.text.trim().isEmpty ? null : _place.text.trim(),
      agG: _n(_ag),
      spectralType: _type,
      soil: _soil,
      importance: _importance,
      use: _use,
      system: _system,
      ductility: _ductility,
      material: _material,
      storeys: rows.storeys,
      storeyRowsGap: rows.gap,
      storeyRowsGapEn: rows.gapEn,
      storeysDropped: rows.dropped,
      planLengthM: _n(_planL),
      planWidthM: _n(_planB),
      regularInPlan: _regularPlan,
      regularInElevation: _regularElevation,
      periodSource: _periodSource ?? PeriodSource.codeFormula,
      analysisPeriodS: _n(_analysisPeriod),
      participatingMassRatio: _n(_massRatio),
      frictionCoefficient: _n(_friction),
      requiredOverturningFactor: _n(_reqOverturning),
      requiredSlidingFactor: _n(_reqSliding),
    );
  }

  void _changed() {
    setState(() {});
    final AppState app = context.app;
    app.writeValue(_module, kSeismicInputKey, encodeSeismicInput(_input));
    // Two counts, one per direction: a building braced in X and not in Y says
    // so, and the two rows on the checks tab read their own direction's count.
    app.writeValue(_module, kFramesInDirectionXKey, _n(_framesX)?.round());
    app.writeValue(_module, kFramesInDirectionYKey, _n(_framesY)?.round());
    // A weight that is not the model's is recorded as one, storey by storey,
    // in the project the report is read from.
    for (final int k in _overridden) {
      if (k >= _storeys.length) continue;
      app.writeValue(
        _module,
        'storeyOverride/${k + 1}',
        '${parseNumber(_storeys[k].dead.text) ?? ''}|${parseNumber(_storeys[k].live.text) ?? ''}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    // The place first: the zone and the ground acceleration are the place's
    // readings, and a page that designed without one would be designing on a
    // number nobody located.
    final SiteGate gate = siteGateOf(context.app.project);
    if (!gate.isOpen) {
      return Material(
        type: MaterialType.transparency,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            SiteGateCard(gate: gate, page: tr('SEISMIC')),
          ],
        ),
      );
    }
    final SeismicInput input = _input;
    final SeismicReport report = SeismicActions.run(input);
    final SeismicValues? v = report.values;

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('SEISMIC'),
            subtitle: tr('Every number below names its clause and its page'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _answerStrip(context, v, report),
                const SizedBox(height: 12),
                _field(context, tr('The place'), _place),
                if (_siteNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '$_siteNote · ${ltrIsolate('table (8-2-b) p.119, a_g table (8-2-a) p.116')}',
                      style: ts(context, size: 10.5, color: t.faint),
                    ),
                  ),
                const SizedBox(height: 8),
                _field(context, tr('a_g from the map, figure 8-1'), _ag),
                const SizedBox(height: 12),
                _choices<SpectralType>(
                  context,
                  tr('The spectrum type'),
                  SpectralType.values,
                  _type,
                  (SpectralType x) => setState(() => _type = x),
                  (SpectralType x) => x == SpectralType.type1
                      ? tr('Type 1, the whole country')
                      : tr('Type 2, the coast'),
                ),
                const SizedBox(height: 8),
                _choices<SoilClass>(
                  context,
                  tr('The soil class, table (8-3)'),
                  SoilClass.values,
                  _soil,
                  (SoilClass x) => setState(() => _soil = x),
                  (SoilClass x) => x.name.toUpperCase(),
                ),
                const SizedBox(height: 8),
                _choices<ImportanceGroup>(
                  context,
                  tr('Importance group, table (8-9)'),
                  ImportanceGroup.values,
                  _importance,
                  (ImportanceGroup x) => setState(() => _importance = x),
                  (ImportanceGroup x) => x.name.toUpperCase(),
                ),
                const SizedBox(height: 8),
                _choices<BuildingUse>(
                  context,
                  tr('The use, table (8-7)'),
                  BuildingUse.values,
                  _use,
                  (BuildingUse x) => setState(() => _use = x),
                  (BuildingUse x) => switch (x) {
                    BuildingUse.residential => tr('Residential'),
                    BuildingUse.general => tr('General'),
                    BuildingUse.longTerm => tr('Long-term loads'),
                  },
                ),
                const SizedBox(height: 8),
                _choices<StructuralSystem>(
                  context,
                  tr('The system, table (8-8)'),
                  StructuralSystem.values,
                  _system,
                  (StructuralSystem x) => setState(() => _system = x),
                  (StructuralSystem x) => x.label,
                ),
                if (_system?.hasDuctilityLevels ?? false) ...<Widget>[
                  const SizedBox(height: 8),
                  _choices<DuctilityLevel>(
                    context,
                    tr('Ductility, 6-8-2-1'),
                    DuctilityLevel.values,
                    _ductility,
                    (DuctilityLevel x) => setState(() => _ductility = x),
                    (DuctilityLevel x) => switch (x) {
                      DuctilityLevel.adequate => tr('Adequate'),
                      DuctilityLevel.limited => tr('Limited'),
                      DuctilityLevel.belowLimited => tr('Below the limited rules'),
                    },
                  ),
                ],
                const SizedBox(height: 8),
                _choices<StructuralMaterial>(
                  context,
                  tr('The construction type, table (8-4)'),
                  StructuralMaterial.values,
                  _material,
                  (StructuralMaterial x) => setState(() => _material = x),
                  (StructuralMaterial x) => switch (x) {
                    StructuralMaterial.steelWelded => tr('Steel, welded'),
                    StructuralMaterial.steelBolted =>
                      tr('Steel, riveted or bolted'),
                    StructuralMaterial.reinforcedConcrete =>
                      tr('Reinforced concrete'),
                    StructuralMaterial.prestressedConcrete =>
                      tr('Prestressed concrete'),
                    StructuralMaterial.reinforcedMasonryWalls =>
                      tr('Reinforced masonry walls'),
                  },
                ),
                const SizedBox(height: 12),
                _storeyTable(context),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(child: _field(context, tr('Plan length'), _planL)),
                    const SizedBox(width: 12),
                    Expanded(child: _field(context, tr('Plan width'), _planB)),
                  ],
                ),
                const SizedBox(height: 8),
                // One count per direction, each beside the number of lines the
                // building draws in it: "3" is not a count a reader can judge
                // until he knows whether the grid has three lines or four.
                _field(
                  context,
                  trf('Frames resisting in X, of {0} lines',
                      <String>['${_grid?.framesAlongX ?? '?'}']),
                  _framesX,
                ),
                const SizedBox(height: 8),
                _field(
                  context,
                  trf('Frames resisting in Y, of {0} lines',
                      <String>['${_grid?.framesAlongY ?? '?'}']),
                  _framesY,
                ),
                const SizedBox(height: 8),
                _triState(
                  context,
                  tr('Regular in plan, 8-6-3-2'),
                  _regularPlan,
                  (bool? x) => setState(() => _regularPlan = x),
                ),
                _triState(
                  context,
                  tr('Regular in elevation, 8-6-3-3'),
                  _regularElevation,
                  (bool? x) => setState(() => _regularElevation = x),
                ),
                const SizedBox(height: 12),
                _choices<PeriodSource>(
                  context,
                  tr('Where the period comes from'),
                  PeriodSource.values,
                  _periodSource,
                  (PeriodSource x) => setState(() => _periodSource = x),
                  (PeriodSource x) => x == PeriodSource.codeFormula
                      ? tr('The code formula (B-1)')
                      : tr('An analysis'),
                ),
                if (_periodSource == PeriodSource.analysis) ...<Widget>[
                  const SizedBox(height: 8),
                  _field(
                    context,
                    tr('The period from the analysis'),
                    _analysisPeriod,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    context,
                    tr('The participating mass ratio'),
                    _massRatio,
                  ),
                ],
                const SizedBox(height: 8),
                _field(
                  context,
                  tr('Friction coefficient, mu'),
                  _friction,
                ),
                const SizedBox(height: 8),
                _field(
                  context,
                  tr('Required factor against overturning'),
                  _reqOverturning,
                ),
                const SizedBox(height: 8),
                _field(
                  context,
                  tr('Required factor against sliding'),
                  _reqSliding,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('WIND AGAINST THE EARTHQUAKE'),
            subtitle: tr('ECP 203 3-2-1-1 item 4: the two are never added, and the larger governs'),
            child: _lateralComparison(context, t, v),
          ),
          // The building the numbers above are for: the storeys and the force
          // on each. The page printed the forces as rows, and the one thing the
          // chapter is about - a force that grows with height and sums into a
          // base shear - was read as arithmetic in a table.
          if (v != null && v.forces.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            SectionCard(
              title: tr('THE FORCE ON EACH STOREY'),
              subtitle: tr(
                'the force grows with the height, and the base carries their sum',
              ),
              child: SizedBox(
                height: 240,
                child: CustomPaint(
                  painter: SeismicElevationPainter(
                    levels: <SeismicLevel>[
                      for (final SeismicStoreyForce f in v.forces)
                        SeismicLevel(
                          level: f.level,
                          heightM: f.heightM,
                          forceKN: f.forceKN,
                          shearKN: f.shearKN,
                        ),
                    ],
                    baseShearKN: v.designBaseShearKN > 0
                        ? v.designBaseShearKN
                        : v.baseShearKN,
                    // Each number and its unit in one Latin isolate: a bare
                    // «kN» after a number inside an Arabic sentence moves, and
                    // the line read «1091 · kN الوزن» - the unit on the wrong
                    // side of the number it belongs to. The sentence is not
                    // rearranged to hide it; the run is isolated.
                    callLabel: '${tr('Base shear')} '
                        '${ltrIsolate('${(v.designBaseShearKN > 0 ? v.designBaseShearKN : v.baseShearKN).toStringAsFixed(0)} kN')}'
                        ' · ${tr('Weight')} ${ltrIsolate('${v.weightKN.toStringAsFixed(0)} kN')}'
                        ' · ${ltrIsolate('T ${v.periodS.toStringAsFixed(2)} s')}',
                    tokens: t,
                    fontFamily: DefaultTextStyle.of(context).style.fontFamily ??
                        Theme.of(context).textTheme.bodyMedium?.fontFamily ??
                        'Inter',
                  ),
                ),
              ),
            ),
          ],
          SectionCard(
            // Every gate, not the one that fired. The run stops at the first
            // open gate and hands back only that one, so a page that printed
            // `report.gates` printed one row and a count: the reader could not
            // see what else the chapter asks. The register is the whole list,
            // in the order the run asks it, and each row says which of three
            // things happened to it.
            title: tr('THE GATES'),
            trailing: Text('${seismicGateRegister.length}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final SeismicGateSpec spec in seismicGateRegister)
                  _gateRow(context, spec, report),
              ],
            ),
          ),
          if (report.checks.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            SectionCard(
              title: tr('THE CHECKS'),
              trailing: Text('${report.checks.length}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final SeismicCheck c in report.checks)
                    CheckRow(
                      name: '${c.clause} · ${c.page}',
                      value: _numberPair(c),
                      verdict: c.pass
                          ? tr('pass')
                          : tr('fail'),
                      verdictColor: c.pass == false
                          ? Theme.of(context).colorScheme.error
                          : null,
                      note: c.textIn(arabic: isArabic),
                    ),
                ],
              ),
            ),
          ],
          if (report.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            SectionCard(
              title: tr('NOTES'),
              trailing: Text('${report.notes.length}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final SeismicNote n in report.notes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(n.textIn(arabic: isArabic)),
                    ),
                ],
              ),
            ),
          ],
          // The trace the engine already built and nothing read.
          //
          // `SeismicReport.steps` carries one sentence per step with the clause
          // and the page behind it, and `computed` for the step that did not
          // run. The page printed the numbers and hid how they were made, and
          // the one thing this engineer asks of every number is where it came
          // from. A step that did not compute stays in the list with its state:
          // a list that drops it makes the run look more finished than it is.
          if (report.steps.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            SectionCard(
              title: tr('HOW EACH NUMBER WAS MADE'),
              subtitle: tr(
                'every step the run took, with the clause and the page behind it',
              ),
              trailing: Text('${report.steps.length}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final SeismicStep st in report.steps)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(st.textIn(arabic: isArabic)),
                          Row(
                            children: <Widget>[
                              if (st.clause != null)
                                Text(
                                  '${st.clause} · ${st.page ?? ''}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall,
                                ),
                              // The claim is a badge, not a sentence inside the
                              // line: the engineer is told which numbers were
                              // read off the page and which only had their page
                              // visited, in his own language and in one phrase.
                              if (st.claimOnly) ...<Widget>[
                                const SizedBox(width: 6),
                                _claimBadge(context),
                              ],
                              const SizedBox(width: 8),
                              if (!st.computed)
                                Text(
                                  tr('not computed'),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .error,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SectionCard(
            title: tr('THE SHARE OF EACH ELEMENT'),
            subtitle: tr(
              '8-7-3-2-3 item 5, p.137: the storey force over the elements by '
              'their own stiffness, not equally',
            ),
            child: _elementShares(context, t),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('THE DETAILING THE GRADE ASKS FOR'),
            subtitle: tr('R, and why it is this number'),
            child: _detailing(context, _ductility, _footings()),
          ),
        ],
      ),
    );
  }

  /// The footings the open project's own model gives, or null when it has none.
  ///
  /// The detailing of a base belongs in the same list as the beams' and the
  /// columns': the engineer asking whether 6-7-5-1 is met looks in one place,
  /// not one for the frame and one under the pad table. The design is read once
  /// per write stamp, like the pad page and the bill, so a rebuild of this page
  /// (a theme, a language, a scroll) does not solve the building again.
  FootingsDesign? _footingsCache;
  int _footingsKey = 0;

  FootingsDesign? _footings() {
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;
    if (project == null || model == null) return null;
    final _FootingJob? job = _footingJob(project, model);
    if (job == null) return null;
    // A key that does not move between rebuilds. It was Object.hash of the
    // two revisions, and every notification moved it: the state's cache was
    // asked for a new design each time, so the row never landed.
    final int key = Object.hash(
      project.writeCount,
      model.beamWidthM,
      model.columnSideM,
      job.config.fcu,
      job.config.fy,
    );
    if (_footingsCache != null && _footingsKey == key) return _footingsCache;
    // The pads are the state's design, computed once off the main isolate and
    // handed to every page that asks. The screen used to call
    // `footingsForModel` itself inside `build`: the building was solved twice,
    // and the copy on the UI thread cost the first frame 3,832 ms.
    if (app.columnsDesignFor(job.columnsConfig) == null) return null;
    final FootingsDesign? pads = app.footingsFor(
      key,
      model: job.model,
      config: job.config,
      columnsConfig: job.columnsConfig,
      endCase: null,
      lateralCases: job.lateralCases,
      seismic: job.seismic,
    );
    if (pads == null) return null;
    _footingsKey = key;
    _footingsCache = pads;
    return pads;
  }

  /// Everything the design needs, read on the frame that asks for it: these
  /// are the project's own numbers, and building them is cheap - it is the
  /// chain itself that is not.
  _FootingJob? _footingJob(Project project, BuildingModel model) {
    final MaterialsReadiness grades = materialsReadiness(
      ProjectInputs(
        project: project,
        beamWidthMm: model.beamWidthM * 1000,
        columnLeastDimensionMm: model.columnSideM * 1000,
      ),
    );
    if (!grades.complete) return null;
    final ({FootingsConfig config, List<String> assumed}) inputs =
        footingsConfigOf(project, grades);
    return _FootingJob(
      model: model,
      config: inputs.config,
      seismic: footingSeismicOf(project),
      columnsConfig: footingsColumnsConfigOf(
        model: model,
        project: project,
        fcu: grades.fcu,
        fy: grades.fy,
      ),
      lateralCases: lateralCasesOf(project, model: model).cases,
    );
  }

  /// The footing the clause is read on: the one under the least axial, because
  /// a base in tension is the case 6-7-5-1 asks about. A design whose footings
  /// carry no equilibrium falls back to the first by code.
  FootingResult _worstFooting(FootingsDesign design) {
    final List<FootingResult> results = design.results;
    FootingResult worst = results.first;
    double lowest = worst.equilibrium?.axialKN ?? double.infinity;
    for (final FootingResult r in results.skip(1)) {
      final double a = r.equilibrium?.axialKN ?? double.infinity;
      if (a < lowest) {
        lowest = a;
        worst = r;
      }
    }
    return worst;
  }

  /// 6-7-5-1 with the footing it was read on in its title: a verdict on a
  /// clause for a set of bases has to say which base carried it.
  DetailingClause _footingClause(FootingResult r) {
    final DetailingClause c = footingSeismicClause(r);
    return DetailingClause(
      clause: c.clause,
      page: c.page,
      title: '${c.title} - ${r.code}',
      items: c.items,
    );
  }

  /// Every item of the grade's clauses, with its state: this is the list the
  /// page owes the engineer who asks why R is not the table's value.
  /// 6-7-5-1 when the bases it asks about were not designed: the clause is
  /// printed as not computed, with the input that is missing named. A clause
  /// left off the list reads as a clause that does not apply.
  /// 6-7-5-1 when the bases it asks about were not designed: the clause is
  /// printed as not computed, with the input that is missing named.
  ///
  /// The words are the dictionary's, not this page's: a sentence typed into a
  /// page is a sentence the other language never gets, and `no_inline_pair` is
  /// the guard that says so.
  DetailingClause _footingNotComputed(
    String? refusal, [
    List<String> args = const <String>[],
  ]) {
    // The key carries its slots and they are filled here: a refusal printed
    // with the holes in it tells the reader something is missing and not what,
    // which is worse than a shorter sentence.
    final String reason = refusal == null
        ? tr('there is no footing design')
        : (args.isEmpty ? tr(refusal) : trf(refusal, args));
    return DetailingClause(
      clause: '6-7-5-1',
      page: 'p.6-77',
      title: tr('Footings, raft foundations and pile heads under seismic loads'),
      items: <DetailingItem>[
        DetailingItem(
          item: 'أ',
          text: tr('a column or a wall: its bars extend into the footing for '
              'the bond length'),
          state: DetailingState.missing,
          where: 'footing_engine.dart: FootingsDesign.refusal',
          note: trf('not computed: {0}', <String>[reason]),
        ),
        DetailingItem(
          item: 'ج',
          text: tr('a footing under a column that may see seismic tension: top '
              'steel for the tension moment'),
          state: DetailingState.missing,
          where: 'footing_engine.dart: FootingsDesign.refusal',
          note: tr('not computed: there is no designed footing to read a '
              'tension state off'),
        ),
      ],
    );
  }

  Widget _detailing(
    BuildContext context,
    DuctilityLevel? level,
    FootingsDesign? footings,
  ) {
    final List<DetailingClause> clauses = <DetailingClause>[
      ...detailingClauses(level),
      if (footings != null && footings.results.isNotEmpty)
        _footingClause(_worstFooting(footings))
      else if (footings != null)
        _footingNotComputed(footings.refusal, footings.refusalArgs)
      else if (context.app.computingFootings)
        // The app's own sentence for a design that is still being solved, the
        // same one the results panel and the verification page print: a page
        // that said it its own way would read as a different state.
        DetailingClause(
          clause: '6-7-5-1',
          page: 'p.6-77',
          title: tr('Footings, raft foundations and pile heads under seismic loads'),
          items: <DetailingItem>[
            DetailingItem(
              item: 'أ',
              text: tr('a column or a wall: its bars extend into the footing for '
                  'the bond length'),
              state: DetailingState.missing,
              where: 'app_state.dart: computingFootings',
              note: tr('the design is being computed'),
            ),
          ],
        ),
    ];
    final ({int applied, int all}) count = detailingCount(level ?? DuctilityLevel.limited);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          trf('{0} of {1} items are still open.', <String>[
            '${count.all - count.applied}',
            '${count.all}',
          ]),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        // The count is out of the clause's printed items. Say how many of those
        // have no row below, so a list shorter than the number is not read as a
        // clause that asks for less than it does.
        if (detailingNotTranscribed(level ?? DuctilityLevel.limited) > 0)
          Text(
            trf(
              '{0} of these items are printed in the clause and not transcribed yet.',
              <String>[
                '${detailingNotTranscribed(level ?? DuctilityLevel.limited)}',
              ],
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        const SizedBox(height: 8),
        for (final DetailingClause c in clauses) ...<Widget>[
          Text(
            '${c.clause} · ${c.page}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          // What the clause is about, and - for a base - which footing the
          // verdict was read on: a clause number alone leaves the reader to
          // guess which of the two lists he is looking at.
          if (c.title.isNotEmpty)
            Text(c.titleIn(arabic: isArabic),
                style: Theme.of(context).textTheme.bodySmall),
          for (final DetailingItem i in c.items)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '(${latinItem(i.item)}) ${i.textIn(arabic: isArabic)} — '
                    '${_stateWord(i.state)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (i.note.isNotEmpty)
                    Text(
                      i.noteIn(arabic: isArabic),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  String _stateWord(DetailingState s) => switch (s) {
    DetailingState.applied => tr('applied'),
    DetailingState.partial => tr('partly implemented'),
    DetailingState.missing => tr('missing'),
  };

  /// One gate of the register, with the state this run gave it.
  ///
  /// Three states and no fourth: the run stopped on it, the run asked it and
  /// went past, or the run stopped above it and never got here. "Not asked" is
  /// not a pass and is not drawn as one.
  Widget _gateRow(
    BuildContext context,
    SeismicGateSpec spec,
    SeismicReport report,
  ) {
    final int firedAt = report.gates.isEmpty
        ? -1
        : seismicGateRegister.indexWhere(
            (SeismicGateSpec s) => s.key == report.gates.first.key,
          );
    final int mine = seismicGateRegister.indexWhere(
      (SeismicGateSpec s) => s.key == spec.key,
    );
    SeismicGate? fired;
    for (final SeismicGate g in report.gates) {
      if (g.key == spec.key) fired = g;
    }
    final bool answered = fired == null && (firedAt < 0 || mine < firedAt);
    final bool notReached = fired == null && firedAt >= 0 && mine > firedAt;
    final String verdict = fired != null
        ? (spec.codeRefusal ? tr('the code refuses') : tr('not entered yet'))
        : answered
        ? tr('asked, and it did not stop the run')
        : notReached
        ? tr('the run stopped above it, so it was not asked')
        : tr('not read');
    // The numbers the gate compared, whether it fired or not. A green row that
    // printed only its clause was a tick on a comparison nobody could see, and
    // the numbers were already in the engine - they were only written into the
    // sentence the row prints when it fails.
    final String? numbers = report.compared[spec.key];
    return CheckRow(
      name: rtlSentence(tr(spec.printed)),
      value: numbers ?? '${spec.clause} · ${spec.page}',
      verdict: verdict,
      verdictColor: fired != null && spec.codeRefusal
          ? Theme.of(context).colorScheme.error
          : null,
      // The note is why the run stopped. A gate the run went past has no
      // reason to give, and printing the register's "missing input" sentence
      // under a gate that was answered is a row that contradicts itself.
      note: fired == null
          ? (numbers == null ? null : '${spec.clause} · ${spec.page}')
          : '${rtlSentence(fired.messageIn(arabic: isArabic))}'
              '${fired.claimOnly ? '  ·  ${tr('page visited, text not copied')}' : ''}',
    );
  }

  /// The badge a step or a gate wears when its clause was visited and its text
  /// was never copied off the page.
  Widget _claimBadge(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      tr('page visited, text not copied'),
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    ),
  );

  String _numberPair(SeismicCheck c) {
    final String a = c.value.toStringAsFixed(2);
    final String b = c.limit.toStringAsFixed(2);
    return '${sym(a)} ${c.atLeast ? '≥' : '≤'} ${sym(b)}';
  }

  /// The wind the project carries against the earthquake it carries.
  ///
  /// ECP 203 §3-2-1-1 (ب) item 4, p. 3-3 closes «ولا يجوز الجمع بين حالتي أحمال
  /// الرياح والزلازل»: the wind combination (3-4) and the seismic one (3-5) are
  /// alternatives, and the larger of the two effects governs. So the wind is not
  /// added to the seismic weight - it is not mass - and it is not added to the
  /// base shear. What it does is set the floor the lateral design must not fall
  /// under, and that comparison is what this card prints.
  ///
  /// Both numbers are the project's own: the base shear from the run above, the
  /// wind force from the wind page's blob. A page that printed the larger of a
  /// number and a zero would print the earthquake every time and call it a
  /// comparison, so a missing wind design says so instead.
  Widget _lateralComparison(
    BuildContext context,
    AppTokens t,
    SeismicValues? v,
  ) {
    final Project? project = context.app.project;
    final WindRun wind = windRunOf(project);
    final double? seismic = v?.designBaseShearKN;
    final double? windKN = wind.totalForceKn;
    final String dash = '—';

    String windState() {
      if (wind.neverOpened) return tr('no wind design for this project');
      if (!wind.hasNumbers) return tr('the wind page has no numbers yet');
      return windKN!.toStringAsFixed(1);
    }

    final bool both = seismic != null && windKN != null;
    final double? governing =
        both ? SeismicActions.governingLateral(seismicKN: seismic, windKN: windKN) : null;
    final String verdict = !both
        ? tr('not computed')
        : (seismic - windKN).abs() < 1e-9
            ? tr('the two are equal')
            : governing == seismic
                ? tr('the earthquake governs')
                : tr('the wind governs');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SheetValue(
          label: tr('The design base shear, 203 3-5'),
          value: seismic == null ? dash : seismic.toStringAsFixed(1),
          unit: 'kN',
          source: tr('the run above, after the P-Delta amplification'),
        ),
        SheetValue(
          label: tr('The wind total force, 201 chapter 7'),
          value: windState(),
          unit: windKN == null ? '' : 'kN',
          source: tr('the wind page\'s own total, the two external faces'),
          valueColor: windKN == null ? t.amber : null,
        ),
        SheetValue(
          label: tr('The governing lateral load, 203 3-2-1-1 item 4'),
          value: governing == null ? dash : governing.toStringAsFixed(1),
          unit: governing == null ? '' : 'kN',
          source: verdict,
        ),
        const SizedBox(height: 8),
        Text(
          tr('The seismic weight is the dead load and the live share, and the wind is not mass: the clause never adds the two, it takes the larger. A design that added them would design for a storm and an earthquake at the same moment.'),
          style: ts(context, size: 11.5, color: t.muted),
        ),
      ],
    );
  }

  Widget _answerStrip(
    BuildContext context,
    SeismicValues? v,
    SeismicReport report,
  ) {
    final TextStyle? style =
        arabicReady(Theme.of(context).textTheme.titleMedium);
    Widget cell(String label, String symbol, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          Text('$value  $symbol', style: style),
        ],
      ),
    );
    final String dash = '—';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            cell(tr('Base shear'), 'F_b', v == null ? dash : sym('${v.baseShearKN.toStringAsFixed(1)} kN')),
            cell(tr('The design base shear'), 'F_bd', v == null ? dash : sym('${v.designBaseShearKN.toStringAsFixed(1)} kN')),
            cell(tr('Spectrum'), 'S_d', v == null ? dash : sym('${v.sdG.toStringAsFixed(4)} g')),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            cell(tr('Period'), 'T₁', v == null ? dash : sym('${v.periodS.toStringAsFixed(3)} s')),
            // θ has no number when no storey carries a drift: the cell says
            // so in words rather than printing a zero nobody measured.
            cell(
              tr('Stability'),
              'θ',
              v == null
                  ? dash
                  : (v.thetaMax == null
                        ? tr('not computed - needs d_r')
                        : sym(v.thetaMax!.toStringAsFixed(3))),
            ),
            cell(tr('Response factor'), 'R', v == null ? dash : sym(v.r.toStringAsFixed(2))),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            cell(tr('Foundation factor'), 'R_f', v == null ? dash : sym(v.foundationR.toStringAsFixed(2))),
            const Expanded(child: SizedBox()),
            const Expanded(child: SizedBox()),
          ],
        ),
      ],
    );
  }

  Widget _field(
    BuildContext context,
    String label,
    TextEditingController c,
  ) => TextField(
    controller: c,
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => _changed(),
  );

  Widget _choices<T>(
    BuildContext context,
    String label,
    List<T> values,
    T? chosen,
    void Function(T) onPick,
    String Function(T) name,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final T v in values)
            ChoiceChip(
              label: Text(name(v)),
              selected: chosen == v,
              onSelected: (_) {
                onPick(v);
                _changed();
              },
            ),
        ],
      ),
    ],
  );

  Widget _triState(
    BuildContext context,
    String label,
    bool? value,
    void Function(bool?) onPick,
  ) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: <Widget>[
        Expanded(child: Text(label)),
        ChoiceChip(
          label: Text(tr('yes')),
          selected: value == true,
          onSelected: (_) {
            onPick(true);
            _changed();
          },
        ),
        const SizedBox(width: 6),
        ChoiceChip(
          label: Text(tr('no')),
          selected: value == false,
          onSelected: (_) {
            onPick(false);
            _changed();
          },
        ),
      ],
    ),
  );

  /// The storey force over the elements that resist it, by their own
  /// stiffness: 8-7-3-2-3 item 5, printed p.138.
  ///
  /// The stiffness is printed beside the share because a share with no
  /// stiffness behind it cannot be checked, and the row names the element that
  /// takes the most and the one that takes the least - an equal share is what
  /// this page exists to show is not the answer.
  Widget _elementShares(BuildContext context, AppTokens t) {
    final Project? project = context.app.project;
    final BuildingModel? model = context.app.model;
    if (project == null || model == null) {
      return Text(
        tr('No building is open'),
        style: ts(context, size: 13, color: t.amber),
      );
    }
    final MaterialsReadiness grades = materialsReadiness(
      ProjectInputs(
        project: project,
        beamWidthMm: model.beamWidthM * 1000,
        columnLeastDimensionMm: model.columnSideM * 1000,
      ),
    );
    if (!grades.complete) {
      return Text(
        tr('The concrete and steel grades are not entered'),
        style: ts(context, size: 13, color: t.amber),
      );
    }
    final LateralCases cases = lateralCasesOf(project, model: model);
    if (cases.cases.isEmpty) {
      return Text(
        cases.reason ?? tr('The seismic run produced no case'),
        style: ts(context, size: 13, color: t.amber),
      );
    }
    final LateralCase c = cases.cases.first;
    // The frame or the reason. A model whose beam lines are not designed is a
    // step short of a design, not a crash: the engine's sentence names the
    // lines, and this page prints it instead of dying with `Bad state`.
    final Frame3Attempt attempt = attemptFrame3ForModel(
      model,
      fcuMpa: grades.fcu!,
    );
    final ModelFrame3? maybeFrame = attempt.frame;
    if (maybeFrame == null) {
      return Text(
        attempt.refusal ?? tr('The frame cannot be solved for this building'),
        style: ts(context, size: 13, color: t.amber),
      );
    }
    final ModelFrame3 probe = maybeFrame;
    final List<LateralElementShare> shares = lateralShares(model, probe, c);
    final LateralSplit division = lateralSplitOf(model, probe, c);
    if (shares.isEmpty) {
      return Text(
        tr('No element resists a push in this direction'),
        style: ts(context, size: 13, color: t.amber),
      );
    }
    final Map<int, List<LateralElementShare>> byStorey =
        <int, List<LateralElementShare>>{};
    for (final LateralElementShare e in shares) {
      byStorey.putIfAbsent(e.storey, () => <LateralElementShare>[]).add(e);
    }
    final List<int> levels = byStorey.keys.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // The division, in the numbers it was made with: the engineer has to be
        // able to read who carries the push before the rows, and a page that
        // prints the rows and not their split leaves the sum to be guessed.
        Text(
          division.wallCount == 0
              ? tr(kNoMarkedWallNote)
              : '${tr('Walls')} ${division.wallCount} · '
                  '${division.wallKN.toStringAsFixed(1)} kN · '
                  '${tr('Columns')} ${division.columnCount} · '
                  '${division.columnKN.toStringAsFixed(1)} kN',
          style: ts(
            context,
            size: 12,
            weight: FontWeight.w700,
            color: division.wallCount == 0 ? t.amber : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr(kWallNotInTheFrameNote),
          style: ts(context, size: 11.5, color: t.amber),
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            'delta = 1 + 0.6 [x/Le] is not applied: the space frame adds the '
            'accidental torsion M_ti = e_ai F_i of 8-7-3-2-4 item 1, and item 2 '
            'offers delta only where no more accurate method is available',
          ),
          style: ts(context, size: 11.5, color: t.muted),
        ),
        const SizedBox(height: 10),
        for (final int level in levels) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              '${tr('Storey')} $level · '
              '${byStorey[level]!.first.totalKN.toStringAsFixed(1)} kN',
              style: ts(context, size: 12, weight: FontWeight.w700),
            ),
          ),
          for (final LateralElementShare e in byStorey[level]!)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: Text(e.columnId, style: ts(context, size: 12)),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      e.stiffness.toStringAsExponential(3),
                      style: ts(context, size: 12),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      '${e.shareKN.toStringAsFixed(3)} kN',
                      style: ts(context, size: 12),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      '${(100 * e.shareKN / (e.totalKN <= 0 ? 1 : e.totalKN)).toStringAsFixed(2)} %',
                      style: ts(context, size: 12),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _storeyTable(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(
        tr('The storeys and their loads'),
        style: Theme.of(context).textTheme.labelMedium,
      ),
      const SizedBox(height: 6),
      // The four headings, once. They used to be the label of every field, so a
      // table of ten storeys printed them ten times, each cut to
      // "الحمل الدائم ...": a heading that needs an ellipsis is a heading the
      // reader cannot read, and repeating it does not make it readable.
      Row(
        children: <Widget>[
          for (final String h in <String>[
            tr('height'),
            tr('dead'),
            tr('live'),
            tr('drift'),
          ])
            Expanded(
              child: Text(
                h,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          const SizedBox(width: 42),
        ],
      ),
      const SizedBox(height: 2),
      for (int k = 0; k < _storeys.length; k++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _storeys[k].height,
                  decoration: const InputDecoration(isDense: true),
                  onChanged: (_) => _changed(),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _storeys[k].dead,
                  decoration: const InputDecoration(isDense: true),
                  onChanged: (_) {
                    _overridden.add(k);
                    _changed();
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _storeys[k].live,
                  decoration: const InputDecoration(isDense: true),
                  onChanged: (_) {
                    _overridden.add(k);
                    _changed();
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _storeys[k].drift,
                  decoration: const InputDecoration(isDense: true),
                  onChanged: (_) => _changed(),
                ),
              ),
              IconButton(
                tooltip: trf('remove {0}', <String>['${k + 1}']),
                onPressed: _storeys.length == 1
                    ? null
                    : () {
                        setState(() {
                          _storeys.removeAt(k).dispose();
                        });
                        _changed();
                      },
                icon: const Icon(Icons.remove_circle_outline, size: 18),
              ),
            ],
          ),
        ),
      StoreyWeightNotes(weights: _weights, overridden: _overridden),
      TextButton.icon(
        onPressed: () {
          setState(() => _storeys.add(_StoreyRow()));
          _changed();
        },
        icon: const Icon(Icons.add, size: 16),
        label: Text(tr('Another storey')),
      ),
    ],
  );
}

/// One storey's four fields.
class _StoreyRow {
  _StoreyRow();

  factory _StoreyRow.fromStorey(SeismicStorey s) {
    final _StoreyRow r = _StoreyRow();
    r.height.text = fieldText(s.heightM);
    r.dead.text = fieldText(s.deadKN);
    r.live.text = fieldText(s.liveKN);
    if (s.elasticDriftM != null) r.drift.text = fieldText(s.elasticDriftM);
    return r;
  }

  final TextEditingController height = TextEditingController();
  final TextEditingController dead = TextEditingController();
  final TextEditingController live = TextEditingController();
  final TextEditingController drift = TextEditingController();

  bool get complete =>
      parseNumber(height.text) != null &&
      parseNumber(dead.text) != null &&
      parseNumber(live.text) != null;

  void dispose() {
    height.dispose();
    dead.dispose();
    live.dispose();
    drift.dispose();
  }
}

/// The rows, read the way the project decoder reads them: a row with a number
/// missing is a gap with its own name, never a zero.
class _StoreysRead {
  const _StoreysRead(this.storeys, this.gap, this.gapEn, this.dropped);
  final List<SeismicStorey> storeys;
  final String? gap;

  /// The same sentence in English. The plate prints one of the two, and it is
  /// built here so the sheet does not have to translate a sentence the screen
  /// made up.
  final String? gapEn;
  final List<List<double?>> dropped;
}

_StoreysRead _readStoreys(List<_StoreyRow> rows) {
  final List<SeismicStorey> out = <SeismicStorey>[];
  final List<String> gaps = <String>[];
  final List<String> gapsEn = <String>[];
  final List<List<double?>> dropped = <List<double?>>[];
  for (int k = 0; k < rows.length; k++) {
    final _StoreyRow r = rows[k];
    final double? h = parseNumber(r.height.text);
    final double? d = parseNumber(r.dead.text);
    final double? l = parseNumber(r.live.text);
    final bool empty =
        r.height.text.trim().isEmpty &&
        r.dead.text.trim().isEmpty &&
        r.live.text.trim().isEmpty &&
        r.drift.text.trim().isEmpty;
    if (empty) continue;
    final List<StoreyField> missing = <StoreyField>[
      if (h == null) StoreyField.level,
      if (d == null) StoreyField.dead,
      if (l == null) StoreyField.live,
    ];
    if (missing.isNotEmpty) {
      final ({String ar, String en}) line = storeyRowGap(k + 1, missing);
      gaps.add(line.ar);
      gapsEn.add(line.en);
      dropped.add(<double?>[h, d, l, parseNumber(r.drift.text)]);
      continue;
    }
    out.add(
      SeismicStorey(
        heightM: h!,
        deadKN: d!,
        liveKN: l!,
        elasticDriftM: parseNumber(r.drift.text),
      ),
    );
  }
  return _StoreysRead(
    out,
    gaps.isEmpty ? null : storeyGapReason(gaps.join(' · ')),
    gapsEn.isEmpty ? null : storeyGapReasonEn(gapsEn.join(' · ')),
    dropped,
  );
}

/// The footings chain's own inputs, carried to the isolate as one value.
class _FootingJob {
  const _FootingJob({
    required this.model,
    required this.config,
    required this.seismic,
    required this.columnsConfig,
    required this.lateralCases,
  });

  final BuildingModel model;
  final FootingsConfig config;
  final FootingSeismic? seismic;
  final ColumnsConfig columnsConfig;
  final List<LateralCase> lateralCases;
}
