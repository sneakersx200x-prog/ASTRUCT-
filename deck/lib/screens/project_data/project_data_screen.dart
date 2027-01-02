// The project's own data: the numbers every element shares.
//
// A grade that decides a column, a beam and a slab belongs to the project and
// not to one of them, so it is typed once here and read everywhere. A number
// that belongs to one element - a column side, a beam width - stays on that
// element's screen, where its result is read.
//
// Every field shows a name a person uses ('رتبة الخرسانة'), never the key it is
// stored under ('f_cu'): the reader is an engineer, and the storage key is the
// program's word for it, not his.
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/seismic/seismic_engine.dart';
import '../../engine/design/wind/wind_engine.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/input/project/soil_inputs.dart'
    show foundingDepthOf, soilDensityOf, typedBearingOf;
import '../../engine/input/project/geotech_project.dart' show bearingKpaOf;
import '../../engine/results/wind_base.dart';
import '../../design/sheet_value.dart';
import '../../engine/input/project/seismic_project.dart';
import '../../engine/input/project/wind_project.dart';
import '../../engine/results/project_reading.dart';
import '../../engine/results/service_ratio_read.dart' show serviceRatioReadOf;
import '../../l10n/l10n.dart';
import '../../report/site_report.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/pressable.dart';
import '../../widgets/section_card.dart';
import 'grid_editor.dart';
import '../../widgets/gap_name.dart';
import '../../engine/input/tools/number_input.dart';

/// The grades, in MPa.
///
/// Egypt says 250 and 300 for concrete, and those numbers are kg/cm2: 250
/// kg/cm2 is 24.5 MPa. A field declared in MPa with kg/cm2 choices is a field
/// that designs on 250 MPa - concrete that does not exist - for a reader who
/// pressed a button he read as 25. The engine reads MPa, so the choices are MPa.
const List<double> kConcreteGradesMpa = <double>[20, 25, 30, 35, 40, 45, 50];
const List<double> kSteelGradesMpa = <double>[240, 400, 420, 500];
const List<double> kBarDiametersMm = <double>[10, 12, 16, 20, 25];
const List<double> kColumnCoversMm = <double>[25, 30, 35, 40, 50];

bool _hasStoredKeys(Object? raw, List<String> keys) {
  if (raw is! String) return false;
  try {
    final Object? decoded = jsonDecode(raw);
    return decoded is Map && keys.every(decoded.containsKey);
  } on FormatException {
    return false;
  }
}

/// One project value: the common values as choices, and the field for a grade
/// that comes from the design rather than from the list.
class ProjectChoice extends StatefulWidget {
  const ProjectChoice({
    super.key,
    required this.label,
    required this.module,
    required this.keyName,
    required this.choices,
    required this.project,
    this.unit = '',
    this.onSaved,
    this.save,
  });

  final String label;
  final String module;
  final String keyName;
  final List<double> choices;
  final Project? project;
  final String unit;
  final VoidCallback? onSaved;
  final Future<SaveResult> Function(Project)? save;

  @override
  State<ProjectChoice> createState() => _ProjectChoiceState();
}

class _ProjectChoiceState extends State<ProjectChoice> {
  late final TextEditingController _c;

  /// Whether the field is drawn. The chips are the control and they are the
  /// only thing on the line until the last one, "custom", is picked: a blank
  /// field beside a lit chip reads as a field nobody filled in.
  bool _custom = false;

  @override
  void initState() {
    super.initState();
    _c = TextEditingController();
  }

  /// The field follows the project, in the same place the chips read it.
  ///
  /// It used to be seeded once in initState and never again, while build read
  /// the project live for the chip highlight: a project that changed while the
  /// page was open left the field on the old number and the chip on the new
  /// one, and the page said two different things about one value. didChangeDependencies
  /// runs again whenever the app's scope notifies, which is when the project
  /// changed under the page.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readFromProject();
  }

  @override
  void didUpdateWidget(covariant ProjectChoice oldWidget) {
    super.didUpdateWidget(oldWidget);
    _readFromProject();
  }

  void _readFromProject() {
    final double? v = widget.project?.maybeNumber(widget.module, widget.keyName);
    final bool custom = v != null && !_isOnAChip(v);
    final String text = custom ? _plain(v) : '';
    if (custom == _custom && text == _c.text) return;
    _custom = custom;
    _c.text = text;
  }

  bool _isOnAChip(double v) =>
      widget.choices.any((double c) => (c - v).abs() < 1e-9);

  /// The last chip: it does not choose a grade, it opens the field where a
  /// grade that is not on the list is typed.
  void _pickCustom(double? current) {
    setState(() {
      _custom = true;
      _c.text = current == null ? '' : _plain(current);
    });
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(double? v) {
    final Project? p = widget.project;
    setState(() {
      _custom = v != null && !_isOnAChip(v);
      _c.text = _custom ? _plain(v!) : '';
    });
    if (p == null) return;
    if (v == null) {
      p.clear(widget.module, widget.keyName);
    } else {
      p.setValue(widget.module, widget.keyName, v);
    }
    // Every page that caches a design keys on the project's write stamp, and
    // this one tells them to look again: a number typed here is a footing or a
    // slab sized again on the next page.
    AppScope.of(context).noteValueWritten();
    _save(p);
    widget.onSaved?.call();
  }

  /// Every write goes through the app's one store, the same one the project
  /// screen and the shell's banner read. A store built here would be a second
  /// writer with its own queue and an answer nobody sees.
  Future<SaveResult> _save(Project p) {
    final Future<SaveResult> Function(Project)? given = widget.save;
    if (given != null) return given(p);
    return context.app.saveProject(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    // The chosen grade lives on the project, not in the field's text: the field
    // is hidden while a chip holds the value, so the highlight is read from the
    // value the project carries.
    final double? stored =
        widget.project?.maybeNumber(widget.module, widget.keyName);
    final double? current =
        stored ?? parseFieldNumber(_c.text.trim().replaceAll(',', '.'));
    // The chips, and then the one that opens the field.
    final int total = widget.choices.length + 1;
    // Four to a row, and three when four would leave one alone on the last row:
    // a line with one chip in it reads as a field missing its other values.
    final int perRow = total % 4 == 1 ? 3 : 4;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              // The unit is part of the label, not a column of its own: in a
              // right-to-left row a trailing unit is pushed to the far left of
              // the line and reads as a stray glyph.
              Expanded(
                child: Text(
                  widget.unit.isEmpty
                      ? widget.label
                      : '${widget.label} (${ltrIsolate(widget.unit)})',
                  style: ts(context, size: 12.5),
                ),
              ),
              if (_custom)
                SizedBox(
                  width: 92,
                  child: TextField(
                    controller: _c,
                    textAlign: TextAlign.center,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: ts(
                      context,
                      size: 13.5,
                      weight: FontWeight.w600,
                      color: current == null ? t.amber : null,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: tr('not defined'),
                      hintStyle: ts(context, size: 11, color: t.amber),
                    ),
                    onChanged: (String raw) {
                      final double? v =
                          parseFieldNumber(raw.trim().replaceAll(',', '.'));
                      _set(v == null || v <= 0 ? null : v);
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Four to a row, whatever the width: a Wrap leaves one chip alone on
          // the last line, and a line with one chip in it reads as a field that
          // is missing its other values.
          for (int row = 0; row < total; row += perRow)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : 6),
              child: Row(
                children: <Widget>[
                  for (int i = row; i < row + perRow && i < total; i++)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: i == widget.choices.length
                          ? _Chip(
                              label: tr('Custom'),
                              selected: _custom,
                              onTap: () => _pickCustom(current),
                            )
                          : _Chip(
                              label: _plain(widget.choices[i]),
                              selected: !_custom &&
                                  current != null &&
                                  (current - widget.choices[i]).abs() < 1e-9,
                              onTap: () => _set(widget.choices[i]),
                            ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? t.blue.withValues(alpha: 0.18) : t.surfaceAlt,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? t.blue : t.border),
        ),
        child: Text(
          label,
          style: ts(
            context,
            size: 12,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? t.blue : t.text,
          ),
        ),
      ),
    );
  }
}

class ProjectDataScreen extends StatefulWidget {
  const ProjectDataScreen({super.key, this.project, this.save});

  final Project? project;
  final Future<SaveResult> Function(Project)? save;

  @override
  State<ProjectDataScreen> createState() => _ProjectDataScreenState();
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.unit = '',
    this.onTap,
    this.detail,
    this.labelSuffix,
  });

  final String label;
  final String? labelSuffix;
  final String? value;
  final String unit;
  final VoidCallback? onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool missing = value == null || value!.isEmpty;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${tr(label)}${labelSuffix == null ? '' : ' ${ltrIsolate(labelSuffix!)}'}',
                    style: ts(context, size: 12.5),
                  ),
                  if (detail != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      tr(detail!),
                      style: ts(
                        context,
                        size: 10.5,
                        color: onTap == null ? t.amber : t.faint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                missing
                    ? tr('missing')
                    : (unit.isEmpty ? value! : ltrIsolate('$value $unit')),
                textAlign: TextAlign.end,
                style: ts(
                  context,
                  size: missing ? 12.5 : 14,
                  weight: FontWeight.w600,
                  color: missing ? t.amber : t.text,
                  tnum: true,
                ),
              ),
            ),
            if (onTap != null) ...<Widget>[
              const SizedBox(width: 4),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Icon(Icons.chevron_left, size: 16, color: t.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProjectDataScreenState extends State<ProjectDataScreen> {
  late final TextEditingController _name;
  late final TextEditingController _client;
  final GlobalKey _columnCoverField = GlobalKey();

  /// The grid editor, the card that holds the bays, the floors and the spans.
  /// The rows above it name that card and, until now, gave no way down to it:
  /// a row that says where a number is set and does not take the reader there
  /// reads as a row that cannot be set at all.
  final GlobalKey _gridField = GlobalKey();


  /// The project the two fields were filled from, not a bool that closed on
  /// the first frame: the page could be opened before a project existed, and
  /// then it showed an empty name for ever - the project's own name never
  /// reached the field that edits it.
  Project? _filledFor;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _client = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The open project comes from the app, and the app is an inherited widget:
    // it can be read here and not in initState.
    final Project? p = widget.project ?? context.app.project;
    if (p == null || identical(_filledFor, p)) return;
    _filledFor = p;
    _name.text = p.name;
    _client.text = p.modules['meta']?['client'] as String? ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _client.dispose();
    super.dispose();
  }

  /// Every write goes through the app's one store: the name and the client are
  /// the project's, and a store built here would be a second writer whose answer
  /// nobody reads.
  Future<SaveResult> _save(Project p) {
    final Future<SaveResult> Function(Project)? given = widget.save;
    if (given != null) return given(p);
    return context.app.saveProject(p);
  }

  void _writeText(String key, String value) {
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    if (key == 'name') {
      p.name = value;
    } else {
      p.setValue('meta', key, value);
    }
    _save(p);
    setState(() {});
  }

  String? _wholeNumberText(Project p, String module, String key) {
    final double? value = p.maybeNumber(module, key);
    if (value == null || !value.isFinite || value != value.roundToDouble()) {
      return null;
    }
    return fieldText(value);
  }

  String? _spanLengthText(List<double> spans) {
    if (spans.isEmpty || spans.any((double value) => !value.isFinite)) {
      return null;
    }
    final double total =
        spans.fold<double>(0, (double sum, double value) => sum + value);
    final String bays = spans.map(fieldText).join(' + ');
    return '${fieldText(total)} ($bays)';
  }

  String? _storeyHeightsText(List<double> heights) {
    if (heights.isEmpty || heights.any((double value) => !value.isFinite)) {
      return null;
    }
    final List<String> groups = <String>[];
    double current = heights.first;
    int count = 1;
    for (final double value in heights.skip(1)) {
      if (value == current) {
        count++;
      } else {
        groups.add(
            count == 1 ? fieldText(current) : '${fieldText(current)} × $count');
        current = value;
        count = 1;
      }
    }
    groups.add(
        count == 1 ? fieldText(current) : '${fieldText(current)} × $count');
    return groups.join(' · ');
  }

  ProjectReading? _readingFor(
    Project p,
    BuildingModel? model,
    MaterialsReadiness materials,
  ) {
    if (model == null || !materials.complete) return null;
    final List<double?> footingInputs = <double?>[
      typedBearingOf(p).value,
      foundingDepthOf(p).value,
      p.maybeNumber('footings', 'cover'),
      // The ratio the design divides by: computed from this project's loads, or
      // the engineer's own number when the override flag says so. This row used
      // to read the stored key, so the page could say every input was entered
      // on a number the design no longer used.
      serviceRatioReadOf(p).ratio,
      soilDensityOf(p).value,
      p.maybeNumber('footings', 'concreteDensity'),
    ];
    if (footingInputs.any((double? value) => value == null)) return null;
    return context.app.reading();
  }

  Future<void> _showGridEditor() async {
    final BuildContext? target = _gridField.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 180),
      alignment: 0.1,
    );
  }

  Future<void> _showColumnCoverEditor() async {
    final BuildContext? target = _columnCoverField.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 180),
      alignment: 0.35,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? p = widget.project ?? app.project;

    if (p == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('Project data'),
            subtitle: tr('Not computed'),
            child: Text(
              '${tr('missing')}: ${tr('project')}',
              style: ts(context, size: 12.5, color: t.amber),
            ),
          ),
        ],
      );
    }

    final MaterialsReadiness m = materialsReadiness(ProjectInputs(project: p));
    final List<String> gaps = <String>[
      for (final String k in m.unset) k,
    ];
    final List<double> xSpans = p.numbers('model', 'xSpans', const <double>[]);
    final List<double> ySpans = p.numbers('model', 'ySpans', const <double>[]);
    final List<double> storeyHeights =
        p.numbers('model', 'storeyHeights', const <double>[]);
    final String? floorsText = _wholeNumberText(p, 'model', 'floors');
    final double? floorsValue = p.maybeNumber('model', 'floors');
    final bool hasUsableFloors = floorsValue != null &&
        floorsValue > 0 &&
        floorsValue == floorsValue.roundToDouble();
    final BuildingModel? model =
        !hasUsableFloors || !identical(app.project, p) ? null : app.model;
    final int? slabCount = model == null
        ? null
        : List<int>.generate(
                model.floors, (int i) => model.panelsOn(i + 1).length)
            .fold<int>(0, (int sum, int count) => sum + count);
    final int? beamCount = model == null
        ? null
        : List<int>.generate(
            model.floors,
            (int i) => model.beamLinesOn(i + 1).fold<int>(
                  0,
                  (int sum, BeamLine line) => sum + line.beams.length,
                ),
          ).fold<int>(0, (int sum, int count) => sum + count);
    final int? columnCount = model == null
        ? null
        : List<int>.generate(
            model.floors,
            (int i) => model.columnsOn(i + 1).length,
          ).fold<int>(0, (int sum, int count) => sum + count);
    final ProjectReading? reading = _readingFor(p, model, m);
    final int? footingCount = reading == null ||
            reading.footings == null ||
            reading.footings!.results.isEmpty ||
            reading.footings!.skipped.isNotEmpty
        ? null
        : reading.footings!.results.length;
    final Object? windRaw = p.modules[kWindModule]?[kWindInputKey];
    final String? windJson = windRaw is String ? windRaw : null;
    final WindPage? wind = decodeWindPage(windJson);
    final WindResult? windResult = wind == null ||
            !_hasStoredKeys(windJson, const <String>['separated', 'lattice'])
        ? null
        : windFor(wind.inputs);
    final Object? seismicRaw = p.modules[kSeismicModule]?[kSeismicInputKey];
    final String? seismicJson = seismicRaw is String ? seismicRaw : null;
    final SeismicInput? seismic = decodeSeismicInput(seismicJson);
    final bool seismicFlagsStored = _hasStoredKeys(
      seismicJson,
      const <String>['coast', 'safaga', 'flatSlab', 'baseIsolated'],
    );
    final SeismicValues? seismicValues = seismic == null || !seismicFlagsStored
        ? null
        : SeismicActions.run(seismic).values;
    final String? seismicRegion = seismic?.place?.trim().isNotEmpty == true
        ? seismic!.place!.trim()
        : (seismicValues == null || seismicValues.zone == '—'
            ? null
            : seismicValues.zone);
    final String? useLabel = switch (seismic?.use?.name) {
      'residential' => tr('Residential'),
      'general' => tr('General'),
      'longTerm' => tr('Long-term loads'),
      _ => null,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionCard(
            title: tr('Project'),
            subtitle: gaps.isEmpty
                ? tr('every value is entered')
                : '${tr('missing')}: ${gaps.map(gapName).join(' · ')}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _TextField(
                  label: tr('Project name'),
                  controller: _name,
                  onChanged: (String v) => _writeText('name', v),
                ),
                const SizedBox(height: 10),
                _TextField(
                  key: const ValueKey<String>('project-data-client'),
                  label: tr('Client'),
                  controller: _client,
                  onChanged: (String v) => _writeText('client', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // The site: one place, read from the tables, and the three numbers
          // the wind and the seismic chapters take from it. It sits on the
          // project's own page because that is where a reader looks for the
          // project's facts, and because a place and three readings do not
          // fill a sheet of their own.
          if (siteReportRows(p, isArabic ? 'ar' : 'en').isNotEmpty)
            SectionCard(
              title: tr('The site'),
              subtitle: tr(
                'read from tables (7-1) (8-2-a) (8-2-b) · the site page holds it',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final (String, String) row
                      in siteReportRows(p, isArabic ? 'ar' : 'en'))
                    _SummaryRow(label: row.$1, value: row.$2),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Geometry'),
            subtitle: tr('Values read from the project geometry'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SummaryRow(
                  key: const ValueKey<String>('project-data-x-length'),
                  label: 'Length X',
                  value: _spanLengthText(xSpans),
                  unit: 'm',
                  detail: tr('Set when the project is made, and on the grid editor'),
                  onTap: _showGridEditor,
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-y-length'),
                  label: 'Length Y',
                  value: _spanLengthText(ySpans),
                  unit: 'm',
                  detail: tr('Set when the project is made, and on the grid editor'),
                  onTap: _showGridEditor,
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-x-bays'),
                  label: 'X bays',
                  value: xSpans.isEmpty ? null : '${xSpans.length}',
                  detail: tr('Set when the project is made, and on the grid editor'),
                  onTap: _showGridEditor,
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-y-bays'),
                  label: 'Y bays',
                  value: ySpans.isEmpty ? null : '${ySpans.length}',
                  detail: tr('Set when the project is made, and on the grid editor'),
                  onTap: _showGridEditor,
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-storey-heights'),
                  label: 'Heights by floor',
                  value: _storeyHeightsText(storeyHeights),
                  unit: 'm',
                  onTap: () => app.setNav('inputs'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-storeys'),
                  label: 'Storeys',
                  value: floorsText,
                  detail: tr('Set when the project is made, and on the grid editor'),
                  onTap: _showGridEditor,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // The member sizes the building model refuses to be built without.
          //
          // The model gate asks for all three, and until this card existed no
          // screen wrote any of them: the gate could never be satisfied, so
          // every design page answered "no building" and every drawing had
          // nothing to draw. Three fields, on the page that already owns the
          // project's shared numbers.
          SectionCard(
            title: tr('Members'),
            subtitle: tr('The section every element is sized from'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _MemberNumber(
                  key: const ValueKey<String>('project-data-column-side'),
                  label: tr('Column side'),
                  keyName: 'columnSideM',
                  unit: 'm',
                  project: p,
                  save: widget.save,
                  onSaved: () => setState(() {}),
                ),
                const SizedBox(height: 8),
                _MemberNumber(
                  key: const ValueKey<String>('project-data-beam-width'),
                  label: tr('Beam width'),
                  keyName: 'beamWidthM',
                  unit: 'm',
                  project: p,
                  save: widget.save,
                  onSaved: () => setState(() {}),
                ),
                const SizedBox(height: 8),
                _MemberNumber(
                  key: const ValueKey<String>('project-data-slab-thickness'),
                  label: tr('Slab thickness'),
                  keyName: 'slabThicknessM',
                  unit: 'm',
                  project: p,
                  save: widget.save,
                  onSaved: () => setState(() {}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Materials'),
            subtitle: tr('the numbers every element shares'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ProjectChoice(
                  key: const ValueKey<String>('project-data-fcu'),
                  label: tr('Concrete grade'),
                  module: 'slab',
                  keyName: 'fcu',
                  choices: kConcreteGradesMpa,
                  unit: 'MPa',
                  project: p,
                  save: widget.save,
                  onSaved: () => setState(() {}),
                ),
                ProjectChoice(
                  key: const ValueKey<String>('project-data-fy'),
                  label: tr('Steel grade'),
                  module: 'slab',
                  keyName: 'fy',
                  choices: kSteelGradesMpa,
                  unit: 'MPa',
                  project: p,
                  save: widget.save,
                  onSaved: () => setState(() {}),
                ),
                ProjectChoice(
                  label: tr('Bar diameter'),
                  module: 'slab',
                  keyName: 'barDia',
                  choices: kBarDiametersMm,
                  unit: 'mm',
                  project: p,
                  save: widget.save,
                  onSaved: () => setState(() {}),
                ),
                ProjectChoice(
                  key: _columnCoverField,
                  label: tr('Column cover'),
                  module: 'cover',
                  keyName: 'column',
                  choices: kColumnCoversMm,
                  unit: 'mm',
                  project: p,
                  save: widget.save,
                  onSaved: () => setState(() {}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // The grid and the storeys, on the page that owns the project's
          // shared numbers: the bays and the floors were written once, at
          // creation, and there was no door back to them.
          KeyedSubtree(
            key: _gridField,
            child: GridEditor(project: p, save: widget.save),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Covers'),
            subtitle: tr('Current cover inputs for each member'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SummaryRow(
                  key: const ValueKey<String>('project-data-slab-cover'),
                  label: 'Slab cover',
                  // The slab's cover is `cover/slab`: the key the slab engine
                  // reads (`slab_panels_for_model.dart:108`) and the key the
                  // inputs page writes (`inputs_screen.dart:754`). This row read
                  // `slab/cover`, which no engine in the tree reads and no page
                  // writes - so the row printed a number the design never saw,
                  // and the design said the cover was missing while this page
                  // printed 25 mm.
                  value: p.maybeNumber('cover', 'slab') == null
                      ? null
                      : fieldText(p.maybeNumber('cover', 'slab')),
                  unit: 'mm',
                  // The cover is typed on the slab page, in its own field, and
                  // that field writes `cover/slab`. The row sent the reader to
                  // the inputs page's cover card, which prints the cover each
                  // member is designed with and takes no number.
                  onTap: () => app.setNav('slab'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-beam-cover'),
                  label: 'Beam cover',
                  value: p.maybeNumber('cover', 'beam') == null
                      ? null
                      : fieldText(p.maybeNumber('cover', 'beam')),
                  unit: 'mm',
                  // The number is typed on the beams page, in the card beside
                  // the beam width. The row used to say it was "set by the
                  // element and the cover it needs" and open nothing: a
                  // sentence that was true until the field existed, and that
                  // then told the reader there was nothing for him to do.
                  onTap: () => app.setNav('beams'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-column-cover'),
                  label: 'Column cover',
                  value: p.maybeNumber('cover', 'column') == null
                      ? null
                      : fieldText(p.maybeNumber('cover', 'column')),
                  unit: 'mm',
                  onTap: _showColumnCoverEditor,
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-footing-cover'),
                  label: 'Footing cover',
                  value: p.maybeNumber('footings', 'cover') == null
                      ? null
                      : fieldText(p.maybeNumber('footings', 'cover')),
                  unit: 'mm',
                  onTap: () => app.setNav('footings'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Loads'),
            subtitle: tr('Values read from the project load and wind inputs'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SummaryRow(
                  key: const ValueKey<String>('project-data-extra-dead'),
                  label: 'Other dead load',
                  value: p.maybeNumber('loads', 'extra') == null
                      ? null
                      : fieldText(p.maybeNumber('loads', 'extra')),
                  unit: 'kN/m²',
                  onTap: () => app.setNav('loads'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-live-load'),
                  label: 'Live load',
                  value: p.maybeNumber('loads', 'live') == null
                      ? null
                      : fieldText(p.maybeNumber('loads', 'live')),
                  unit: 'kN/m²',
                  onTap: () => app.setNav('loads'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-use-type'),
                  label: 'Use type',
                  value: useLabel,
                  onTap: () => app.setNav('seismic'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-wind-load'),
                  label: 'Wind load',
                  value: windResult?.path == null
                      ? null
                      : fieldText(windResult!.path!.totalForceKn),
                  unit: 'kN',
                  detail: tr('Set when the project is made'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-wind-exposure'),
                  label: 'Wind exposure class',
                  value: wind?.inputs.exposure?.name.toUpperCase(),
                  detail: tr('Set when the project is made'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Soil'),
            subtitle: tr('The bearing pressure used by the footing design'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SummaryRow(
                  key: const ValueKey<String>('project-data-bearing'),
                  label: 'Allowable bearing pressure',
                  // The number the footing design runs on, from the one reader
                  // every page uses. This row printed `footings/qAllow`, the
                  // older home, so a project whose pressure lives on the soil
                  // card showed a dash here while the design was sized on the
                  // card's number.
                  value: bearingKpaOf(p).known
                      ? fieldText(bearingKpaOf(p).kpa)
                      : null,
                  unit: 'kN/m²',
                  onTap: () => app.setNav('footings'),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 5, bottom: 8),
                  child: Text(
                    // The sentence this card printed said the design uses the
                    // footings field and not the soil card. That was the defect,
                    // stated on a page instead of fixed: the design reads
                    // `bearingKpaOf`, which takes the soil card's number (or
                    // the lowest q_all at the founding level) and says which.
                    tr(bearingKpaOf(p).note),
                    style: ts(context, size: 11.5, color: t.muted, height: 1.4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tr('Missing: soil type · groundwater level · foundation level'),
                    style: ts(context, size: 11.5, color: t.amber, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Seismic'),
            subtitle: tr('Inputs and results from the project seismic run'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SummaryRow(
                  key: const ValueKey<String>('project-data-seismic-region'),
                  label: 'Region',
                  value: seismicRegion,
                  onTap: () => app.setNav('seismic'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-spectral-soil'),
                  label: 'Spectral soil type',
                  value: seismic?.soil?.name.toUpperCase(),
                  onTap: () => app.setNav('seismic'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-r'),
                  label: 'Response factor R',
                  value: seismicValues == null
                      ? null
                      : fieldText(seismicValues.r, places: 2),
                  onTap: () => app.setNav('seismic'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-gamma-i'),
                  label: 'Importance factor',
                  labelSuffix: 'γI',
                  value: seismicValues == null
                      ? null
                      : fieldText(seismicValues.gammaI, places: 2),
                  onTap: () => app.setNav('seismic'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-seismic-weight'),
                  label: 'Seismic weight',
                  value: seismicValues == null
                      ? null
                      : fieldText(seismicValues.weightKN),
                  unit: 'kN',
                  onTap: () => app.setNav('seismic'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-base-shear'),
                  label: 'Base shear',
                  value: seismicValues == null
                      ? null
                      : fieldText(seismicValues.baseShearKN),
                  unit: 'kN',
                  onTap: () => app.setNav('seismic'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            key: const ValueKey<String>('project-data-elements'),
            title: tr('Elements'),
            subtitle: tr('Counts from the project geometry and designs'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SummaryRow(
                  key: const ValueKey<String>('project-data-slab-count'),
                  label: 'Slabs',
                  value: slabCount?.toString(),
                  onTap: () => app.setNav('slab'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-beam-count'),
                  label: 'Beams',
                  value: beamCount?.toString(),
                  onTap: () => app.setNav('beams'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-column-count'),
                  label: 'Columns',
                  value: columnCount?.toString(),
                  onTap: () => app.setNav('columns'),
                ),
                _SummaryRow(
                  key: const ValueKey<String>('project-data-footing-count'),
                  label: 'Footings',
                  value: footingCount?.toString(),
                  onTap: () => app.setNav('footings'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _WindCard(project: p),
          const SizedBox(height: 12),
          Text(
            key: const ValueKey<String>('project-data-footer'),
            tr('A number that decides every element is entered here. A number that belongs to one element is entered on that element\'s screen.'),
            style: ts(context, size: 11.5, color: t.faint),
          ),
        ],
      ),
    );
  }
}

class _TextField extends StatelessWidget {
  const _TextField(
      {super.key,
      required this.label,
      required this.controller,
      required this.onChanged});

  final String label;
  final TextEditingController controller;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
            width: 110, child: Text(label, style: ts(context, size: 12.5))),
        Expanded(
          child: TextField(
            controller: controller,
            style: ts(context, size: 13.5),
            decoration: const InputDecoration(isDense: true),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

/// The project's wind design, in one row: what it has, or the word for what it
/// does not.
class _WindCard extends StatelessWidget {
  const _WindCard({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final WindRun wind = windRunOf(project);
    final String subtitle = wind.neverOpened
        ? '${tr('missing')}: ${tr('the wind page has no input for this project')}'
        : wind.hasNumbers
            ? tr('the chapter\'s own numbers, entered on the wind page')
            : '${tr('not computed')}: ${wind.refusals.length} ${tr('inputs are still missing')}';
    return SectionCard(
      title: tr('Wind'),
      subtitle: subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (wind.hasNumbers) ...<Widget>[
            SheetValue(
              label: tr('The basic wind speed'),
              value: wind.path!.vMps.toStringAsFixed(0),
              unit: 'm/s',
              source: ltrIsolate(wind.path!.vReading.source),
            ),
            SheetValue(
              label: tr('The velocity pressure'),
              value: wind.qKnm2!.toStringAsFixed(2),
              unit: 'kN/m2',
              source:
                  tr('Eq. (7-4), p. 7-85: q = 0.5 x 1.25 x V^2 x C_t x C_s'),
            ),
            SheetValue(
              label: tr('The total force'),
              value: wind.totalForceKn!.toStringAsFixed(1),
              unit: 'kN',
              source: tr('the two external faces, times the exposed area'),
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Pressable(
              onTap: () => context.app.setNav('wind'),
              child: Row(
                children: <Widget>[
                  Icon(Icons.air, size: 16, color: t.blue),
                  const SizedBox(width: 6),
                  Text(
                    tr('Open the wind page'),
                    style: ts(context,
                        size: 12.5, weight: FontWeight.w600, color: t.blue),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


/// One member size of the building model, written to the open project.
///
/// The three keys this card owns are the ones [AppState.modelGaps] asks for and
/// nothing wrote: a number typed here is what turns "no building" into a
/// building every design page below can read.
class _MemberNumber extends StatefulWidget {
  const _MemberNumber({
    super.key,
    required this.label,
    required this.keyName,
    required this.project,
    required this.unit,
    this.save,
    this.onSaved,
  });

  final String label;
  final String keyName;
  final Project? project;
  final String unit;
  final Future<SaveResult> Function(Project)? save;
  final VoidCallback? onSaved;

  @override
  State<_MemberNumber> createState() => _MemberNumberState();
}

class _MemberNumberState extends State<_MemberNumber> {
  late final TextEditingController _c;

  @override
  void initState() {
    super.initState();
    final double? v = widget.project?.maybeNumber('model', widget.keyName);
    _c = TextEditingController(text: v == null ? '' : '$v');
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(String raw) {
    final Project? p = widget.project;
    if (p == null) return;
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.clear('model', widget.keyName);
    } else {
      p.setValue('model', widget.keyName, v);
    }
    AppScope.of(context).noteValueWritten();
    final Future<SaveResult> Function(Project)? given = widget.save;
    if (given != null) {
      given(p);
    } else {
      context.app.saveProject(p);
    }
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
            width: 110, child: Text(widget.label, style: ts(context, size: 12.5))),
        Expanded(
          child: TextField(
            controller: _c,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: ts(context, size: 13.5),
            decoration: const InputDecoration(isDense: true),
            onChanged: _set,
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(widget.unit, style: ts(context, size: 11)),
        ),
      ],
    );
  }
}
