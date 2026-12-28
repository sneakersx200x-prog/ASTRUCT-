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

import '../../engine/design/column/effective_length.dart';
import '../../engine/input/covers/cover_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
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

/// How a stored end-case name is printed: the case's own label, in the reader's
/// language, and "not defined" for a name the enum does not carry.
String _endCaseLabel(String name) {
  for (final ColumnEndCase c in ColumnEndCase.values) {
    if (c.name == name) return tr(c.label);
  }
  return tr('not defined');
}

/// Where the building's column end case is stored: one per building, and read by
/// the effective length before anything is designed.
const String kEndCaseModule = 'model';
const String kEndCaseKey = 'columnEndCase';

/// The fire periods the cover table is written for, in hours.
const List<double> kFirePeriodsHours = <double>[0.5, 1, 1.5, 2, 3, 4];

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
      p.modules[widget.module]?.remove(widget.keyName);
    } else {
      p.setValue(widget.module, widget.keyName, v);
    }
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? current = double.tryParse(_c.text.trim().replaceAll(',', '.'));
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
          // The chips wrap. A fixed count per row put the fifth chip alone on a
          // line of its own, and a line with one chip in it reads as a field
          // that is missing its other values.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final double v in widget.choices)
                _Chip(
                  label: _plain(v),
                  selected: current != null && (current - v).abs() < 1e-9,
                  onTap: () => _set(v),
                ),
            ],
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

/// One project value chosen from words rather than from numbers: the exposure
/// class is a name the tables are indexed by, not a number to type.
class ProjectTextChoice extends StatelessWidget {
  const ProjectTextChoice({
    super.key,
    required this.label,
    required this.module,
    required this.keyName,
    required this.choices,
    required this.spell,
    required this.project,
    this.onSaved,
    this.save,
  });

  final String label;
  final String module;
  final String keyName;
  final List<String> choices;

  /// How the stored name is printed: the value is the table's key, the label is
  /// the engineer's word for it.
  final String Function(String) spell;
  final Project? project;
  final VoidCallback? onSaved;
  final Future<SaveResult> Function(Project)? save;

  void _set(Project? p, String? v) {
    if (p == null) return;
    if (v == null) {
      p.modules[module]?.remove(keyName);
    } else {
      p.setValue(module, keyName, v);
    }
    final Future<SaveResult> Function(Project) writer = save ?? ProjectStore().save;
    writer(p);
    onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final String? current = project?.modules[module]?[keyName] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(label, style: ts(context, size: 12.5))),
              Text(
                current == null ? tr('not defined') : spell(current),
                style: ts(
                  context,
                  size: 13.5,
                  weight: FontWeight.w600,
                  color: current == null ? t.amber : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final String v in choices)
                _Chip(
                  label: spell(v),
                  selected: current == v,
                  onTap: () => _set(project, v),
                ),
            ],
          ),
        ],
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

  void _writeText(String key, String value) {
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    if (key == 'name') {
      p.name = value;
    } else {
      p.setValue('meta', key, value);
    }
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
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
      // The end case the effective length is read from. One per building, no
      // default: a column whose ends nobody stated has no effective length, and
      // the length is what the slenderness - and the section - come off.
      if (p.modules[kEndCaseModule]?[kEndCaseKey] == null) 'column end case',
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
              // The cover is not entered: the code produces it from the
              // exposure class, the member and the condition, and from the fire
              // period for fire. These two are the inputs that rule reads.
              ProjectTextChoice(
                label: tr('Exposure class'),
                module: 'cover',
                keyName: 'exposure',
                choices: <String>[
                  for (final ExposureClass e in ExposureClass.values) e.name,
                ],
                spell: (String name) => tr(name),
                project: p,
                save: widget.save,
                onSaved: () => setState(() {}),
              ),
              // The end case is what the effective length is read from, and the
              // effective length is what the slenderness - and the section -
              // come off. It is on this page because it decides every column in
              // the building, not one of them.
              ProjectTextChoice(
                label: tr('Column end case'),
                module: kEndCaseModule,
                keyName: kEndCaseKey,
                choices: <String>[
                  for (final ColumnEndCase c in ColumnEndCase.values) c.name,
                ],
                spell: _endCaseLabel,
                project: p,
                save: widget.save,
                onSaved: () => setState(() {}),
              ),
              ProjectChoice(
                label: tr('Fire period'),
                module: 'cover',
                keyName: 'fireHours',
                choices: kFirePeriodsHours,
                unit: 'h',
                project: p,
                save: widget.save,
                onSaved: () => setState(() {}),
              ),
            ],
          ),
        ),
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
