import 'package:flutter/material.dart';

import '../engine/design/aggregate/aggregate_engine.dart';
import '../engine/input/covers/cover_inputs.dart';
import '../engine/input/project/project_inputs.dart';
import '../engine/input/project/project_store.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/section_card.dart';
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

  @override
  void initState() {
    super.initState();
    if (widget.inputs != null) {
      _inputs = widget.inputs;
    } else {
      _load();
    }
  }

  @override
  void didUpdateWidget(InputsScreen old) {
    super.didUpdateWidget(old);
    if (widget.inputs != null && widget.inputs != old.inputs) {
      setState(() => _inputs = widget.inputs);
    }
  }

  Future<void> _load() async {
    try {
      final store = ProjectStore();
      final projects = await store.list();
      if (projects.isEmpty) {
        setState(() => _inputs = const ProjectInputs.empty());
        return;
      }
      final p = projects.first;
      setState(() {
        _inputs = ProjectInputs(
          project: p,
          beamWidthMm: p.number('beam', 'width', 250),
          columnLeastDimensionMm: p.number('column', 'least', 300),
        );
      });
    } catch (e) {
      setState(() => _error = '$e');
    }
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
              const SizedBox(height: 12),
              _DefaultsNote(inputs: inputs),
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

/// The numbers on this page that the app supplied, not the reader.
///
/// The project's [Project.has] already tells a datum from a default, and the
/// screen ignored it: 250 mm of beam and 300 mm of column sat on the page in
/// the same type as a number he typed. A default is not wrong, but a default
/// that looks like his input is a number he will design on without ever having
/// chosen it.
class _DefaultsNote extends StatelessWidget {
  const _DefaultsNote({Key? key, required this.inputs}) : super(key: key);

  final ProjectInputs inputs;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<String> missing = <String>[];
    void check(String module, String key, String label) {
      if (!(inputs.project?.has(module, key) ?? false)) missing.add(label);
    }

    check('beam', 'width', 'عرض الكمرة');
    check('column', 'least', 'أقل بُعد للعمود');
    check('cover', 'aggregateSize', 'مقاس الركام الاسمي');
    check('cover', 'aggregate', 'نوع الركام');
    check('beam', 'clearSpacing', 'الفراغ الصافي بين الأسياخ');

    if (missing.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, size: 15, color: t.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'قيمة افتراضية، عدّلها: ${missing.join(' · ')}',
              style: ts(context, size: 12, color: t.muted),
            ),
          ),
        ],
      ),
    );
  }
}
