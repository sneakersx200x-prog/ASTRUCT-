import 'package:flutter/material.dart';

import '../engine/design/aggregate/aggregate_engine.dart';
import '../engine/input/covers/cover_inputs.dart';
import '../engine/input/project/project.dart';
import '../engine/input/project/project_inputs.dart';
import '../engine/input/project/project_store.dart';
import '../engine/input/tools/number_input.dart';
import '../state/app_state.dart';
import '../design/sheet_field.dart';
import '../theme/text.dart';
import '../engine/input/text/l10n.dart';
import '../theme/tokens.dart';
import '../widgets/section_card.dart';
import '../widgets/segmented.dart';
import '../widgets/status_chip.dart';
import '../widgets/tag.dart';
import '../data/models.dart';
import '../design/app_text.dart';

/// The inputs, and the two numbers the code derives from them before any design
/// starts: the largest nominal aggregate the beam's own formwork and spacing
/// allow, and which requirement governs the cover.
///
/// Both are clauses with a page, so both carry their source beside the number: a
/// number he cannot trace is a number he has to check himself, and that is the
/// one thing this screen exists to save him.
class InputsScreen extends StatefulWidget {
  const InputsScreen({Key? key, this.inputs}) : super(key: key);

  /// Given in a test, loaded from the phone otherwise.
  final ProjectInputs? inputs;

  @override
  State<InputsScreen> createState() => _InputsScreenState();
}

class _InputsScreenState extends State<InputsScreen> {
  ProjectInputs? _inputs;
  String? _error;

  /// The same store the rest of the app opens his projects with: the directory
  /// order and the file format are its business, not this screen's.
  final ProjectStore _store = ProjectStore();

  /// One controller per field, keyed by module and key. They are made once per
  /// project and never re-filled on a rebuild: a rebuild that wrote the value
  /// back would put it under his cursor while he is still typing it.
  final Map<String, TextEditingController> _fields =
      <String, TextEditingController>{};

  @override
  void dispose() {
    for (final TextEditingController c in _fields.values) {
      c.dispose();
    }
    _store.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.inputs != null) {
      _inputs = widget.inputs;
      _seedFields();
    } else {
      _load();
    }
  }

  @override
  void didUpdateWidget(InputsScreen old) {
    super.didUpdateWidget(old);
    if (widget.inputs != null && widget.inputs != old.inputs) {
      setState(() => _inputs = widget.inputs);
      _seedFields();
    }
  }

  Future<void> _load() async {
    try {
      final projects = await _store.list();
      if (projects.isEmpty) {
        setState(() => _inputs = const ProjectInputs.empty());
        _seedFields();
        return;
      }
      final p = projects.first;
      _store.setActive(p);
      setState(() {
        _inputs = ProjectInputs(
          project: p,
          beamWidthMm: p.number('beam', 'width', 250),
          columnLeastDimensionMm: p.number('column', 'least', 300),
        );
      });
      _seedFields();
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  String? _seededFor;

  /// Fills every field from the project, once per project.
  ///
  /// An empty field means the project does not hold that value. The app opening
  /// on 12.5 and him having entered 12.5 are two different things, and the
  /// field may only show the second: the fallback is a hint, not a value.
  void _seedFields() {
    final Project? p = _inputs?.project;
    final String id = p?.id ?? '';
    if (_seededFor == id && _fields.isNotEmpty) return;
    final Map<String, TextEditingController> old =
        Map<String, TextEditingController>.of(_fields);
    _fields.clear();
    _seededFor = id;
    for (final _NumField f in _kFields) {
      final double? v = p?.value<num>(f.module, f.key)?.toDouble();
      _fields['${f.module}.${f.key}'] =
          TextEditingController(text: v == null ? '' : _num(v));
    }
    if (old.isNotEmpty) {
      // The old ones are still attached to the tree for this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final TextEditingController c in old.values) {
          c.dispose();
        }
      });
    }
  }

  /// One keystroke, one write.
  ///
  /// The text goes through normalizeNumberText first, so the digits his Arabic
  /// keyboard offers (٤, ٦٫٥) are the same number as 4 and 6.5, and an emptied
  /// field withdraws the value instead of storing a zero.
  void _onEdit(_NumField f, String raw) {
    final Project? p = _inputs?.project;
    if (p == null) return;
    final String text = normalizeNumberText(raw).trim();
    if (text.isEmpty) {
      p.clear(f.module, f.key);
      _store.saveSoon(p);
      setState(() {});
      return;
    }
    final double? v = double.tryParse(text);
    // Half a number is not a number: leave what the project holds until it
    // parses, so a cover of 25 does not become 2 on the way to 250.
    if (v == null || v <= 0) return;
    p.setValue(f.module, f.key, v);
    _store.saveSoon(p);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final ProjectInputs? inputs = _inputs;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = box.maxWidth;
        final double padH = w >= 1100 ? 28 : (w >= 640 ? 20 : 16);
        final double inner = w - padH * 2;

        if (inputs == null) {
          return Center(
            child: AppText(
              _error == null ? '...' : trf('the project could not be read: {0}', <String>['$_error']),
              style: ts(context, size: 13, color: _error == null ? t.muted : t.fail),
            ),
          );
        }

        final AggregateResult beam = computeAggregate(
          AggregateInputs(
            nominalMaxMm: inputs.number('cover', 'aggregateSize', 20),
            kind: _aggregateTypeOf(inputs.text('cover', 'aggregate', 'carbonate')),
            member: AggregateMember.beam,
            smallestFormworkMm: inputs.beamWidthMm,
            largestBarMm: beamBottomBarMm(inputs),
            clearSpacingMm: inputs.number('beam', 'clearSpacing', 0),
          ),
        );
        final CoverReadiness covers = coverReadiness(inputs);
        final GoverningCover governing = coverGoverns(
          fireMm: _fireCoverMm(covers.covers),
          durabilityMm: covers.covers.durabilityCoverMm,
          absoluteMinMm: 0,
          largestBarMm: inputs.beamWidthMm > 0 ? beamBottomBarMm(inputs) : 0,
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(padH, inner < 640 ? 16 : 22, padH, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _title(context, t, inputs),
              const SizedBox(height: 18),
              _editCard(context, t, inputs),
              const SizedBox(height: 18),
              _numbers(context, t, inner, beam, governing),
              const SizedBox(height: 18),
              SectionCard(
                title: tr('AGGREGATE CHECKS'),
                subtitle: trf('nominal aggregate {0} mm', <String>[_num(inputs.number('cover', 'aggregateSize', 20))]),
                child: _checksTable(context, t, beam),
              ),
              const SizedBox(height: 18),
              SectionCard(
                title: tr('COVER'),
                subtitle: covers.complete
                    ? tr('every cover value is saved in the project file')
                    : trf(
                        'not saved in the project file, so the values below are '
                        'defaults: {0}',
                        <String>[covers.unset.map(tr).join(' · ')],
                      ),
                child: _coverTable(context, t, covers.covers, governing),
              ),
              const SizedBox(height: 18),
              AppText(
                tr('The numbers come from the aggregate engine on the project inputs, and every row names its clause and page.'),
                style: ts(context, size: 12, color: t.muted),
              ),
            ],
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------- sections

  Widget _title(BuildContext context, AppTokens t, ProjectInputs inputs) {
    final String name = inputs.project?.name ?? tr('no project is open');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppText(tr('INPUTS'), style: ts(context, size: 22, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            AppText(name, style: ts(context, size: 13, color: t.muted)),
            const SizedBox(width: 8),
            Tag(inputs.supplied ? tr('from the project') : tr('no inputs')),
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------- the fields

  /// The numbers he types, bound to the project.
  ///
  /// Every one of them is a value the engine reads by name from the project,
  /// and every change is written into the file it came from: a screen that
  /// shows the right number and does not keep it is the same defect as a slab
  /// thickness that comes back wrong on the next open.
  Widget _editCard(BuildContext context, AppTokens t, ProjectInputs inputs) {
    final Project? p = inputs.project;
    return SectionCard(
      title: tr('VALUES'),
      subtitle: p == null
          ? tr('no project is open, so the values will not be saved')
          : trf('saved in the project file: {0}', <String>[p.fileName]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < _kFields.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 10),
            _numRow(context, t, _kFields[i], p),
          ],
          const SizedBox(height: 16),
          _choiceRow(
            context,
            t,
            tr('Exposure class'),
            'cover',
            'exposure',
            'carbonation',
            <SegOption<String>>[
              for (final ExposureClass e in ExposureClass.values)
                SegOption<String>(e.name, tr(e.label)),
            ],
            p,
          ),
          const SizedBox(height: 10),
          _choiceRow(
            context,
            t,
            tr('Aggregate type'),
            'cover',
            'aggregate',
            'carbonate',
            <SegOption<String>>[
              for (final AggregateType a in AggregateType.values)
                SegOption<String>(a.name, tr(a.label)),
            ],
            p,
          ),
        ],
      ),
    );
  }

  Widget _numRow(BuildContext context, AppTokens t, _NumField f, Project? p) {
    // One shared field for every number on the deck: the unit comes from the
    // unit map, the number sits on the right of it in Arabic, and a field with
    // no value carries no unit because a refusal is not a quantity.
    return SheetField(
      label: f.label,
      controller: _fields['${f.module}.${f.key}']!,
      unit: f.unit,
      source: f.note.isEmpty ? null : f.note,
      hint: _num(f.fallback),
      onChanged: (String raw) => _onEdit(f, raw),
    );
  }

  Widget _choiceRow(
    BuildContext context,
    AppTokens t,
    String label,
    String module,
    String key,
    String fallback,
    List<SegOption<String>> options,
    Project? p,
  ) {
    final String value = p?.value<String>(module, key) ?? fallback;
    return Row(
      children: <Widget>[
        Expanded(
          child: AppText(label,
              style: ts(context, size: 13, weight: FontWeight.w500)),
        ),
        Segmented<String>(
          options: options,
          value: value,
          onChanged: (String v) {
            if (p == null) return;
            p.setValue(module, key, v);
            _store.saveSoon(p);
            setState(() {});
          },
        ),
      ],
    );
  }

  Widget _numbers(
    BuildContext context,
    AppTokens t,
    double inner,
    AggregateResult beam,
    GoverningCover governing,
  ) {
    final double? limit = beam.governingLimitMm;
    // The row whose limit *is* the number on the card, not the one with least
    // room left: a card should cite the clause that decided it.
    AggregateCheck? governs;
    if (limit != null) {
      for (final AggregateCheck c in beam.checks) {
        if (c.limitMm != null && (c.limitMm! - limit).abs() < 0.001) {
          governs = c;
          break;
        }
      }
    }
    final Widget a = _figure(
      context,
      t,
      label: 'Largest nominal aggregate',
      value: limit == null ? '—' : _num(limit),
      unit: 'mm',
      source: governs == null
          ? ''
          : '${governs.title} · ${governs.clause} · ${governs.page}',
      state: beam.state,
    );
    final Widget b = _figure(
      context,
      t,
      label: 'Governing cover',
      value: governing.requiredMm <= 0 ? '—' : _num(governing.requiredMm),
      unit: 'mm',
      source: _governingSource(governing),
      state: governing.requiredMm <= 0 ? CheckState.review : CheckState.pass,
    );
    if (inner >= 720) {
      // IntrinsicHeight so the two cards share a height without the Row asking
      // for an infinite one inside a scroll view.
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[Expanded(child: a), const SizedBox(width: 18), Expanded(child: b)],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[a, const SizedBox(height: 12), b],
    );
  }

  Widget _figure(
    BuildContext context,
    AppTokens t, {
    required String label,
    required String value,
    required String unit,
    required String source,
    required CheckState state,
  }) {
    return SectionCard(
      title: tr(label),
      trailing: _chip(state),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              AppText(value, style: ts(context, size: 34, weight: FontWeight.w600)),
              const SizedBox(width: 6),
              AppText(unitOf(unit), style: ts(context, size: 13, color: t.muted)),
            ],
          ),
          if (source.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            AppText(source, style: ts(context, size: 11.5, color: t.faint)),
          ],
        ],
      ),
    );
  }

  Widget _checksTable(BuildContext context, AppTokens t, AggregateResult beam) {
    final List<Widget> rows = <Widget>[];
    for (final AggregateCheck c in beam.checks) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _chip(c.state),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppText(c.title, style: ts(context, size: 13)),
                    const SizedBox(height: 2),
                    AppText(
                      c.reason,
                      style: ts(context, size: 11.5, color: t.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  AppText(
                    // A row nobody could compute prints words, not a zero: '0 / 30'
                    // reads as a measured zero gap between bars.
                    c.missingInput
                        ? tr('not computed')
                        : (c.limitMm == null
                              ? '—'
                              : '${_num(c.actualMm)} / ${_num(c.limitMm!)}'),
                    style: ts(context, size: 12.5),
                  ),
                  const SizedBox(height: 2),
                  AppText('${c.clause} · ${c.page}', style: ts(context, size: 10.5, color: t.faint)),
                ],
              ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _coverTable(
    BuildContext context,
    AppTokens t,
    CoverInputs c,
    GoverningCover g,
  ) {
    Widget row(String what, String value, {bool governs = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Expanded(child: AppText(what, style: ts(context, size: 12.5))),
          if (governs) ...<Widget>[Tag(tr('governs')), const SizedBox(width: 8)],
          AppText(
            // A spacing nobody entered is not a zero: '0 / 30' reads as a
            // measured zero, and a zero gap between bars is not a design.
            value,
            style: ts(context, size: 12.5, color: t.muted),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        row(tr('Slab'), '${_num(c.slabMm)} ${unitOf('mm')}'),
        row(tr('Beam'), '${_num(c.beamMm)} ${unitOf('mm')}', governs: _plain(g.governing) == _plain(kCoverFromFire)),
        row(tr('Column'), '${_num(c.columnMm)} ${unitOf('mm')}'),
        row(tr('Footing'), '${_num(c.footingMm)} ${unitOf('mm')}'),
        row(tr('Fire period'), '${_num(c.fireHours)} ${unitOf('h')}'),
      ],
    );
  }

  Widget _chip(CheckState s) {
    if (s == CheckState.pass) {
      return StatusChip(status: CheckStatus.ok, label: tr('passes'), compact: true);
    }
    if (s == CheckState.fail) {
      return StatusChip(status: CheckStatus.fail, label: tr('fails'), compact: true);
    }
    return StatusChip(status: CheckStatus.review, label: tr('review'), compact: true);
  }
}

/// The table the governing cover came from, beside the requirement it met.
String _governingSource(GoverningCover g) {
  if (g.governing.isEmpty) return '';
  for (final CoverContributor c in g.contributors) {
    if (_plain(c.what) == _plain(g.governing)) {
      return '${tr(c.what)} · ${tr(c.source)}';
    }
  }
  return tr(g.governing);
}

/// Compare keys with their shaping marks stripped, so a key typed with a
/// different form of the same letters is still the same key.
String _plain(String s) => s.replaceAll(RegExp(r'[\u200B-\u200F\u2066-\u2069]'), '');

String _num(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

AggregateType _aggregateTypeOf(String name) => AggregateType.values.firstWhere(
  (AggregateType a) => a.name == name,
  orElse: () => AggregateType.carbonate,
);

double _fireCoverMm(CoverInputs c) {
  // The fire table's cover for the member, from the hours the project holds.
  // Zero where no period is entered: no period is not a two-hour building.
  if (c.fireHours <= 0) return 0;
  return c.beamMm;
}

/// One number the screen edits, and where the engine reads it from.
class _NumField {
  const _NumField(
    this.module,
    this.key,
    this.label,
    this.note,
    this.fallback,
    this.unit,
  );

  final String module;
  final String key;
  final String label;
  final String note;

  /// His sheet's value, shown as a hint and never stored on his behalf.
  final double fallback;
  final String unit;
}

/// The keys the cover rule and the aggregate engine read by name. Every one of
/// them is in `project_inputs.dart`; the defaults are his Inputs sheet's.
const List<_NumField> _kFields = <_NumField>[
  _NumField('cover', 'slab', 'Slab cover', 'Inputs C32 · table 2-25', 20, 'mm'),
  _NumField('cover', 'beam', 'Beam cover', 'Inputs C33 · table 2-26', 25, 'mm'),
  _NumField('cover', 'column', 'Column cover', 'Inputs C34 · table 2-28', 25, 'mm'),
  _NumField('cover', 'footing', 'Footing cover', 'Inputs C35', 50, 'mm'),
  _NumField('cover', 'slabThickness', 'Slab thickness', '', 140, 'mm'),
  _NumField('cover', 'fireHours', 'Fire resistance period', 'the fire rule 2-39', 2, 'h'),
  _NumField('cover', 'aggregateSize', 'Nominal aggregate size', '', 20, 'mm'),
  _NumField('beam', 'width', 'Beam width', 'table 2-26', 250, 'mm'),
  _NumField('cover', 'columnLeast', 'Least column dimension', 'table 2-28', 300, 'mm'),
];
