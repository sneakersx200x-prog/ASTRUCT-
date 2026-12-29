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
import 'package:flutter/material.dart';

import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/results/wind_base.dart';
import '../../design/sheet_value.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/pressable.dart';
import '../../widgets/section_card.dart';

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

  @override
  void initState() {
    super.initState();
    final double? v = widget.project?.maybeNumber(widget.module, widget.keyName);
    _c = TextEditingController(text: v == null ? '' : _plain(v));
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
      _c.text = v == null ? '' : _plain(v);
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
    final double? current = double.tryParse(_c.text.trim().replaceAll(',', '.'));
    // Four to a row, and three when four would leave one alone on the last row:
    // a line with one chip in it reads as a field missing its other values.
    final int _perRow = widget.choices.length % 4 == 1 ? 3 : 4;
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
                  widget.unit.isEmpty ? widget.label : '${widget.label} (${ltrIsolate(widget.unit)})',
                  style: ts(context, size: 12.5),
                ),
              ),
              SizedBox(
                width: 92,
                child: TextField(
                  controller: _c,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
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
          for (int row = 0; row < widget.choices.length; row += _perRow)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : 6),
              child: Row(
                children: <Widget>[
                  for (final double v in widget.choices.skip(row).take(_perRow))
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: _Chip(
                        label: _plain(v),
                        selected: current != null && (current - v).abs() < 1e-9,
                        onTap: () => _set(v),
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
  const _Chip({required this.label, required this.selected, required this.onTap});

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

class _ProjectDataScreenState extends State<ProjectDataScreen> {
  late final TextEditingController _name;
  late final TextEditingController _client;

  bool _filled = false;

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
    if (_filled) return;
    _filled = true;
    final Project? p = widget.project ?? context.app.project;
    _name.text = p?.name ?? '';
    _client.text = p?.modules['meta']?['client'] as String? ?? '';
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('Project'),
          subtitle: gaps.isEmpty ? tr('every value is entered') : '${tr('missing')}: ${gaps.map(tr).join(' · ')}',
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
                label: tr('Client'),
                controller: _client,
                onChanged: (String v) => _writeText('client', v),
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
        // The wind the project carries, or the word for its absence.
        //
        // The chapter's inputs live on the wind page and not here: they are the
        // chapter's own questions, and this page holds what every element
        // shares. What it owes the reader is whether the project has a wind
        // design at all, and the way to it - a project with no wind page is a
        // project whose lateral load is missing, and that is worth one row.
        _WindCard(project: p),
        const SizedBox(height: 12),
        Text(
          tr('A number that decides every element is entered here. A number that belongs to one element is entered on that element\'s screen.'),
          style: ts(context, size: 11.5, color: t.faint),
        ),
      ],
    );
  }
}

class _TextField extends StatelessWidget {
  const _TextField({required this.label, required this.controller, required this.onChanged});

  final String label;
  final TextEditingController controller;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(width: 110, child: Text(label, style: ts(context, size: 12.5))),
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
              source: tr('Eq. (7-4), p. 7-85: q = 0.5 x 1.25 x V^2 x C_t x C_s'),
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
                    style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.blue),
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
