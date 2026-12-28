import 'package:flutter/material.dart';

import '../engine/design/column/column_checks.dart';
import '../engine/design/column/column_engine.dart';
import '../engine/design/column/effective_length.dart';
import '../engine/input/project/project.dart';
import '../engine/results/check.dart';
import '../state/app_state.dart';
import '../l10n/l10n.dart';
import '../widgets/check_row.dart';
import '../widgets/section_card.dart';

/// The column, two ways: the engine picks the section, or the engineer does.
///
/// The engine designs, and a design's own rows all pass because it grows the
/// section until they do - a page of green that says nothing about a section
/// somebody drew. The second mode is the one an engineer arrives with: a 300
/// square, and the question is whether it holds. Same rows, same clauses, his
/// section.
class ColumnsScreen extends StatefulWidget {
  const ColumnsScreen({super.key, this.config});

  /// Given in a test, built from the fields otherwise.
  final ColumnsConfig? config;

  @override
  State<ColumnsScreen> createState() => _ColumnsScreenState();
}

class _ColumnsScreenState extends State<ColumnsScreen> {
  bool _design = true;
  late final TextEditingController _fcu = TextEditingController(text: '30');
  late final TextEditingController _fy = TextEditingController(text: '420');
  late final TextEditingController _b = TextEditingController(text: '300');
  late final TextEditingController _h = TextEditingController(text: '300');

  @override
  void dispose() {
    _fcu.dispose();
    _fy.dispose();
    _b.dispose();
    _h.dispose();
    super.dispose();
  }

  /// The project module the four numbers live in.
  static const String _module = 'columns';

  /// True once the fields have been read back from the project.
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The four numbers are the project's. They used to live in these
    // controllers and nowhere else: the engineer typed a grade, left the page,
    // and the design the rest of the app reads was still on 30/420.
    if (_loaded) return;
    _loaded = true;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final Map<TextEditingController, String> keys =
        <TextEditingController, String>{
      _fcu: 'fcu',
      _fy: 'fy',
      _b: 'b',
      _h: 'h',
    };
    for (final MapEntry<TextEditingController, String> e in keys.entries) {
      final double? v = p.maybeNumber(_module, e.value);
      if (v != null) {
        e.key.text = v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
      } else {
        // A field that opens on a number the app chose puts that number in the
        // project, or the page shows 30 while the design is told nothing.
        final double? start = double.tryParse(e.key.text.trim());
        if (start != null) {
          Future<void>.microtask(() => app.writeValue(_module, e.value, start));
        }
      }
    }
  }

  double? _v(TextEditingController c) => double.tryParse(c.text.trim());

  ColumnsConfig get _config =>
      widget.config ??
      ColumnsConfig(
        fcu: _v(_fcu),
        fy: _v(_fy),
        // The ends are the workbook's own case (table 6-1, case 1 at each end)
        // until a screen asks for them; a ratio nobody chose is not a number
        // this page invents.
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      );

  @override
  Widget build(BuildContext context) {
    final SectionCheck check = checkSection(
      bMm: _v(_b) ?? 0,
      hMm: _v(_h) ?? 0,
      config: _config,
    );
    final ColumnsDesign design = _design ? workbookDesign(_config) : check.design;
    final List<ColumnGroupResult> groups =
        design.groups.where((ColumnGroupResult g) => g.active).toList();

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('COLUMNS'),
            subtitle: tr(
              'The engine sizes the section, or you do and the rows judge it',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _mode('DESIGN', true),
                    const SizedBox(width: 8),
                    _mode('CHECK A SECTION', false),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    _field(_fcu, 'fcu (MPa)', 'fcu'),
                    const SizedBox(width: 12),
                    _field(_fy, 'fy (MPa)', 'fy'),
                  ],
                ),
                if (!_design) ...<Widget>[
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
          const SizedBox(height: 16),
          if (!check.buildable)
            SectionCard(
              title: tr('CHECKS'),
              child: Text(check.refusal!),
            )
          else if (groups.isEmpty)
            SectionCard(
              title: tr('CHECKS'),
              child: Text(tr('No design: the grades are not stated')),
            )
          else
            for (final ColumnGroupResult g in groups) ...<Widget>[
              SectionCard(
                title: '${g.code} · ${g.bMm.toStringAsFixed(0)}×'
                    '${g.hMm.toStringAsFixed(0)} mm',
                child: Column(
                  children: <Widget>[
                    for (final ColumnCheck row in columnChecks(
                      g,
                      lambdaLimit: design.config.lambdaLimit,
                    ))
                      _row(row),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _mode(String key, bool design) {
    final bool on = _design == design;
    return Expanded(
      child: TextButton(
        onPressed: () => setState(() => _design = design),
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
        // Written as it is typed, so the number the design reads is the number
        // on the page. An emptied field is cleared, not read as zero.
        final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
        context.app.writeValue(_module, key, v);
        setState(() {});
      },
    ),
  );

  Widget _row(ColumnCheck row) {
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
}
