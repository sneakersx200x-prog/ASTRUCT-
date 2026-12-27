import 'package:flutter/material.dart';

import '../engine/design/aggregate/aggregate_engine.dart';
import '../engine/input/covers/cover_inputs.dart';
import '../engine/input/project/project.dart';
import '../engine/input/project/project_inputs.dart';
import '../engine/input/project/project_store.dart';
import '../engine/input/tools/number_input.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/section_card.dart';
import '../widgets/segmented.dart';
import '../widgets/status_chip.dart';
import '../widgets/tag.dart';
import '../data/models.dart';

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
            child: Text(
              _error == null ? '...' : 'المشروع مقروءش: $_error',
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
                title: 'فحوص الركام',
                subtitle: 'الركام الاسمي ${_num(inputs.number('cover', 'aggregateSize', 20))} مم',
                child: _checksTable(context, t, beam),
              ),
              const SizedBox(height: 18),
              SectionCard(
                title: 'الغطاء',
                subtitle: covers.complete
                    ? 'كل قيم الغطاء موجودة في المشروع'
                    : 'ناقص: ${covers.unset.join(' · ')}',
                child: _coverTable(context, t, covers.covers, governing),
              ),
              const SizedBox(height: 18),
              Text(
                'الأرقام من محرك الركام على مدخلات المشروع، وكل صف بيقول بنده وصفحته.',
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
    final String name = inputs.project?.name ?? 'مفيش مشروع مفتوح';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('المدخلات', style: ts(context, size: 22, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Text(name, style: ts(context, size: 13, color: t.muted)),
            const SizedBox(width: 8),
            Tag(inputs.supplied ? 'من المشروع' : 'مفيش مدخلات'),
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
      title: 'القيم',
      subtitle: p == null
          ? 'مفيش مشروع مفتوح، فالقيم مش هتتحفظ'
          : 'بتتحفظ في ملف المشروع: ${p.fileName}',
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
            'نوع التعرض',
            'cover',
            'exposure',
            'carbonation',
            <SegOption<String>>[
              for (final ExposureClass e in ExposureClass.values)
                SegOption<String>(e.name, e.label),
            ],
            p,
          ),
          const SizedBox(height: 10),
          _choiceRow(
            context,
            t,
            'نوع الركام',
            'cover',
            'aggregate',
            'carbonate',
            <SegOption<String>>[
              for (final AggregateType a in AggregateType.values)
                SegOption<String>(a.name, a.label),
            ],
            p,
          ),
        ],
      ),
    );
  }

  Widget _numRow(BuildContext context, AppTokens t, _NumField f, Project? p) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(f.label,
                  style: ts(context, size: 13, weight: FontWeight.w500)),
              if (f.note.isNotEmpty)
                Text(f.note, style: ts(context, size: 11.5, color: t.faint)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 96,
          child: TextField(
            controller: _fields['${f.module}.${f.key}'],
            enabled: p != null,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: ts(context,
                size: 13.5, weight: FontWeight.w600, tnum: true),
            decoration: InputDecoration(
              isDense: true,
              hintText: _num(f.fallback),
              hintStyle: ts(context, size: 13, color: t.faint),
              filled: true,
              fillColor: t.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: t.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: t.border),
              ),
            ),
            onChanged: (String raw) => _onEdit(f, raw),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Text(f.unit, style: ts(context, size: 12, color: t.muted)),
        ),
      ],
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
          child: Text(label,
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
      label: 'أقصى مقاس اسمي للركام',
      value: limit == null ? '—' : _num(limit),
      unit: 'مم',
      source: governs == null
          ? ''
          : '${governs.title} · ${governs.clause} · ${governs.page}',
      state: beam.state,
    );
    final Widget b = _figure(
      context,
      t,
      label: 'الغطاء الحاكم',
      value: governing.requiredMm <= 0 ? '—' : _num(governing.requiredMm),
      unit: 'مم',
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
      title: label,
      trailing: _chip(state),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(value, style: ts(context, size: 34, weight: FontWeight.w600)),
              const SizedBox(width: 6),
              Text(unit, style: ts(context, size: 13, color: t.muted)),
            ],
          ),
          if (source.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(source, style: ts(context, size: 11.5, color: t.faint)),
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
                    Text(c.title, style: ts(context, size: 13)),
                    const SizedBox(height: 2),
                    Text(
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
                  Text(
                    c.limitMm == null ? '—' : '${_num(c.actualMm)} / ${_num(c.limitMm!)}',
                    style: ts(context, size: 12.5),
                  ),
                  const SizedBox(height: 2),
                  Text('${c.clause} · ${c.page}', style: ts(context, size: 10.5, color: t.faint)),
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
          Expanded(child: Text(what, style: ts(context, size: 12.5))),
          if (governs) ...<Widget>[const Tag('حاكم'), const SizedBox(width: 8)],
          Text(value, style: ts(context, size: 12.5, color: t.muted)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        row('بلاطة', '${_num(c.slabMm)} مم'),
        row('كمرة', '${_num(c.beamMm)} مم', governs: g.governing == 'الحريق'),
        row('عمود', '${_num(c.columnMm)} مم'),
        row('قاعدة', '${_num(c.footingMm)} مم'),
        row('مدة الحريق', '${_num(c.fireHours)} ساعة'),
      ],
    );
  }

  Widget _chip(CheckState s) {
    if (s == CheckState.pass) {
      return StatusChip(status: CheckStatus.ok, label: 'مطابق', compact: true);
    }
    if (s == CheckState.fail) {
      return StatusChip(status: CheckStatus.fail, label: 'مش مطابق', compact: true);
    }
    return StatusChip(status: CheckStatus.review, label: 'مراجعة', compact: true);
  }
}

/// The table the governing cover came from, beside the requirement it met.
String _governingSource(GoverningCover g) {
  if (g.governing.isEmpty) return '';
  for (final CoverContributor c in g.contributors) {
    if (c.what == g.governing) return '${c.what} · ${c.source}';
  }
  return g.governing;
}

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
  _NumField('cover', 'slab', 'غطاء البلاطة', 'Inputs C32 · جدول ٢-٢٥', 20, 'مم'),
  _NumField('cover', 'beam', 'غطاء الكمرة', 'Inputs C33 · جدول ٢-٢٦', 25, 'مم'),
  _NumField('cover', 'column', 'غطاء العمود', 'Inputs C34 · جدول ٢-٢٨', 25, 'مم'),
  _NumField('cover', 'footing', 'غطاء القاعدة', 'Inputs C35', 50, 'مم'),
  _NumField('cover', 'slabThickness', 'سماكة البلاطة', '', 140, 'مم'),
  _NumField('cover', 'fireHours', 'مدة مقاومة الحريق', 'قاعدة الإطفاء ٢-٣٩', 2, 'ساعة'),
  _NumField('cover', 'aggregateSize', 'مقاس الركام الاسمي', '', 20, 'مم'),
  _NumField('beam', 'width', 'عرض الكمرة', 'جدول ٢-٢٦', 250, 'مم'),
  _NumField('cover', 'columnLeast', 'أقل بعد للعمود', 'جدول ٢-٢٨', 300, 'مم'),
];
