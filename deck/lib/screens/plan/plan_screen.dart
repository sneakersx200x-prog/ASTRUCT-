// The plan screen: the building the user drew, and what each column carries.
//
// This is where a project starts, so every field on it writes to one place and
// reads back from that same place. The grid writes model/xSpans and
// model/ySpans; the floors and the storey height are shown here and written on
// the floors section, which owns them - two writers for one number is how a
// building ends up with two heights.
//
// Nothing on this screen invents a column count: the columns are the
// intersections of the grid, one more than the spans in each direction, so
// there is no second number that could disagree with the spans.
import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/text/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/plan_drawing.dart';
import '../../widgets/section_card.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, this.model, this.project, this.save, this.gaps = const <String>[]});

  /// The building to draw. Null means the open project's own.
  final BuildingModel? model;

  /// The open project, for the two grid lists it holds.
  final Project? project;

  /// How a changed project is written back. Given in a test.
  final Future<SaveResult> Function(Project)? save;

  final List<String> gaps;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late final TextEditingController _x;
  late final TextEditingController _y;

  @override
  void initState() {
    super.initState();
    final Project? p = widget.project ?? context.app.project;
    _x = TextEditingController(text: _spansText(p, 'xSpans'));
    _y = TextEditingController(text: _spansText(p, 'ySpans'));
  }

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  /// The spans as the project holds them, written the way a person writes a
  /// list: 5 · 5 · 6. Empty when the project holds none, and then the field is
  /// empty rather than showing a grid nobody entered.
  String _spansText(Project? p, String key) {
    final List<double> v = p?.numbers('model', key, const <double>[]) ?? const <double>[];
    return v.map(_num).join(' · ');
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  /// A typed list of spans, or null when a value in it is not a positive number.
  ///
  /// Null is the answer for a bad entry and the field says so: a list with a
  /// zero in it is not a grid with a zero span, it is a value nobody meant.
  static List<double>? _parse(String raw) {
    final List<String> parts = raw.split(RegExp(r'[·,;\s]+')).where((String s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final List<double> out = <double>[];
    for (final String s in parts) {
      final double? v = double.tryParse(s.replaceAll(',', '.'));
      if (v == null || v <= 0) return null;
      out.add(v);
    }
    return out;
  }

  /// The columns taken off, from the project: a list of 'i,j' grid keys.
  Set<String> _off(Project? p) => <String>{
    for (final String k in p?.strings('model', 'columnsOff', const <String>[]) ?? const <String>[])
      k,
  };

  /// Takes a column off the model, or puts it back. Saved with the project, so
  /// the toggle survives closing it: a switch that resets is a switch that lied.
  void _toggleColumn(ColumnNode c) {
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    final Set<String> off = _off(p);
    final String key = '${c.i},${c.j}';
    if (!off.remove(key)) off.add(key);
    p.setValue('model', 'columnsOff', off.toList()..sort());
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
    setState(() {});
  }

  void _write(String key, String raw) {
    final Project? p = widget.project ?? context.app.project;
    setState(() {});
    if (p == null) return;
    final List<double>? spans = _parse(raw);
    if (spans == null) return; // the field shows the error; nothing is saved
    p.setValue('model', key, spans);
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final BuildingModel? model = widget.model ?? app.model;
    final List<String> gaps = widget.gaps.isNotEmpty ? widget.gaps : app.modelGaps;

    if (model == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('Plan'),
            subtitle: tr('Not computed'),
            child: Text(
              '${tr('missing')}: ${gaps.map(tr).join(' · ')}',
              style: ts(context, size: 12.5, color: t.amber),
            ),
          ),
          const SizedBox(height: 12),
          _GridCard(x: _x, y: _y, onChanged: _write, t: t),
        ],
      );
    }

    final Project? project = widget.project ?? app.project;
    final Set<String> off = _off(project);
    final List<ColumnNode> cols = model.columns;
    final double tributarySum = cols.fold(0.0, (double a, ColumnNode c) => a + c.tributaryM2);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _GridCard(x: _x, y: _y, onChanged: _write, t: t),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('The plan'),
          // The dimensions are one run of left-to-right text each: printed bare
          // in a right-to-left paragraph, '12.00 x 15.00 m' comes out with the
          // unit in front of the numbers.
          // Each dimension is one isolated run, number and unit together. Two
          // runs - '180.0' and 'm' - are two isolates, and in an Arabic
          // paragraph the second lands in front of the first: 'm 180.0'.
          subtitle:
              '${ltrIsolate('${model.widthM.toStringAsFixed(2)} × '
                        '${model.depthM.toStringAsFixed(2)} m')} · '
              '${ltrIsolate('${model.planAreaM2.toStringAsFixed(1)} m²')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PlanDrawing(model: model, off: off),
              const SizedBox(height: 10),
              Text(
                '${ltrIsolate('${model.xSpans.length} × ${model.ySpans.length}')} '
                '${arCount(model.ySpans.length, one: tr('bay'), two: tr('two bays'), few: tr('bays'), many: tr('bay many'))} · '
                '${arCount(cols.length, one: tr('column one'), two: tr('two columns'), few: tr('columns'), many: tr('column many'))} · '
                '${arCount(model.floors, one: tr('floor one'), two: tr('two floors'), few: tr('floors'), many: tr('floor many'))} · '
                '${ltrIsolate('${model.widthM.toStringAsFixed(2)} × '
                              '${model.depthM.toStringAsFixed(2)} m')} · '
                '${ltrIsolate('${model.storeyHeightM.toStringAsFixed(2)} m')} '
                '${tr('per storey')}',
                style: ts(context, size: 11.5, color: t.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('Slab panels'),
          subtitle: arCount(model.panels.length, one: tr('panel one'), two: tr('two panels'), few: tr('panels'), many: tr('panel many')),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final PanelNode p in model.panels)
                _ElementRow(
                  id: p.id,
                  title: ltrIsolate(
                    '${(p.x1 - p.x0).toStringAsFixed(1)} × ${(p.y1 - p.y0).toStringAsFixed(1)} m',
                  ),
                  detail: ltrIsolate('${p.areaM2.toStringAsFixed(2)} m²'),
                  value: p.loadKN == null ? '—' : p.loadKN!.toStringAsFixed(1),
                  unit: 'kN',
                  t: t,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('Beam lines'),
          subtitle: arCount(model.beamLines.length, one: tr('beam line one'), two: tr('two beam lines'), few: tr('beam line few'), many: tr('beam line many')),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final BeamLine l in model.beamLines)
                _ElementRow(
                  id: l.name,
                  // The engine's own axis sentence is English and has no
                  // dictionary entry; the direction is in the line's name, and
                  // the rest of the line is a count the reader already has.
                  title: '${tr(l.name.startsWith('X') ? 'X direction' : 'Y direction')} · '
                      '${arCount(l.beams.length, one: tr('bay'), two: tr('two bays'), few: tr('spans'), many: tr('bay many'))}',
                  detail: ltrIsolate('${l.totalSpanM.toStringAsFixed(2)} m'),
                  value: l.lineLoadKNm == null ? '—' : l.lineLoadKNm!.toStringAsFixed(2),
                  unit: 'kN/m',
                  t: t,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('What each column carries'),
          subtitle: '${cols.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ColumnNode c in cols)
                _ColumnRow(
                  c: c,
                  model: model,
                  t: t,
                  off: off.contains('${c.i},${c.j}'),
                  onToggle: () => _toggleColumn(c),
                ),
              const SizedBox(height: 8),
              Text(
                '${tr('Tributary areas sum to')} '
                '${ltrIsolate('${tributarySum.toStringAsFixed(2)} m²')} '
                '${tr('against a plan of')} '
                '${ltrIsolate('${model.planAreaM2.toStringAsFixed(2)} m²')}',
                style: ts(context, size: 11, color: t.faint),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The two lists the grid is made of. The only place on this screen that writes
/// geometry, and it writes the two keys the model is built from.
class _GridCard extends StatelessWidget {
  const _GridCard({required this.x, required this.y, required this.onChanged, required this.t});

  final TextEditingController x;
  final TextEditingController y;
  final void Function(String key, String raw) onChanged;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: tr('The grid'),
      subtitle: tr('spans in metres'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _SpanField(
            label: '${tr('X spans')} ${ltrIsolate('(m)')}',
            controller: x,
            onChanged: (String v) => onChanged('xSpans', v),
            t: t,
          ),
          const SizedBox(height: 10),
          _SpanField(
            label: '${tr('Y spans')} ${ltrIsolate('(m)')}',
            controller: y,
            onChanged: (String v) => onChanged('ySpans', v),
            t: t,
          ),
        ],
      ),
    );
  }
}

class _SpanField extends StatelessWidget {
  const _SpanField({
    required this.label,
    required this.controller,
    required this.onChanged,
    required this.t,
  });

  final String label;
  final TextEditingController controller;
  final void Function(String) onChanged;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    final bool bad = controller.text.trim().isNotEmpty && _PlanScreenState._parse(controller.text) == null;
    return Row(
      children: <Widget>[
        SizedBox(width: 64, child: Text(label, style: ts(context, size: 12.5))),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            // No input filter. A filter that strips what it does not recognise
            // turns '5 · خمسة' into '5 · ' and saves a one-span grid - a
            // different building, saved quietly. The list is parsed instead, and
            // an entry that is not a number is refused by name.
            style: ts(context, size: 13.5, weight: FontWeight.w600, color: bad ? t.rose : null),
            decoration: InputDecoration(
              isDense: true,
              hintText: tr('5 · 5 · 6'),
              // The unit is in the label, not beside the field: in a
              // right-to-left row a trailing unit is pushed to the far left of
              // the line and reads as a stray glyph.
              
            ),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _ColumnRow extends StatelessWidget {
  const _ColumnRow({
    required this.c,
    required this.model,
    required this.t,
    required this.off,
    required this.onToggle,
  });

  final ColumnNode c;
  final BuildingModel model;
  final AppTokens t;
  final bool off;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final double? per = model.loadPerFloorOn(c);
    final double? base = model.loadAtBaseOn(c);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 46,
            child: Text(
              c.id,
              style: ts(
                context,
                size: 13,
                weight: FontWeight.w600,
                color: off ? t.faint : null,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '${tr(c.kind)} · ${ltrIsolate('${c.tributaryM2.toStringAsFixed(2)} m²')}',
              style: ts(context, size: 11.5, color: t.muted),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              // The number and its unit are one isolated run: in an Arabic
              // paragraph a bare number followed by a separate 'kN' prints the
              // unit in front of the number.
              Text(
                base == null ? '—' : ltrIsolate('${base.toStringAsFixed(1)} kN'),
                style: ts(context, size: 14, weight: FontWeight.w600),
              ),
              Text(
                off
                    ? tr('taken off the model')
                    : per == null
                        ? tr('no load on this column')
                        : ltrIsolate('${model.floors} × ${per.toStringAsFixed(1)} kN'),
                style: ts(context, size: 10, color: off ? t.rose : t.faint),
              ),
            ],
          ),
          // The toggle is named on the row it acts on: 'take off' is a state a
          // reader can check before pressing it, and the row says so after.
          SizedBox(
            width: 70,
            child: TextButton(
              onPressed: onToggle,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                off ? tr('put back') : tr('take off'),
                style: ts(context, size: 10.5, color: off ? t.rose : t.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One element: its name, what it is, and the number it carries.
class _ElementRow extends StatelessWidget {
  const _ElementRow({
    required this.id,
    required this.title,
    required this.detail,
    required this.value,
    required this.unit,
    required this.t,
  });

  final String id;
  final String title;
  final String detail;
  final String value;
  final String unit;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 44,
            child: Text(id, style: ts(context, size: 12.5, weight: FontWeight.w600)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: ts(context, size: 11.5)),
                Text(detail, style: ts(context, size: 10, color: t.faint)),
              ],
            ),
          ),
          // The number and its unit are one isolated run.
          Text(
            value == '—' ? '—' : ltrIsolate('$value $unit'),
            style: ts(context, size: 13, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
