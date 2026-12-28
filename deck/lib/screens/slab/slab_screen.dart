// The slab screen: five inputs, the engine, and the rows it returns.
//
// The fields start empty when the project holds nothing. A blank field is not a
// zero: the engine is not called until all five are held, and the screen says
// which ones are missing instead of designing on a number nobody typed.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/slab/slab_engine.dart';
import '../../engine/design/slab/slab_top_mesh.dart';
import '../../engine/input/covers/cover_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// One slab input: the key it is stored under, its name, and its unit.
class SlabField {
  const SlabField(this.key, this.labelEn, this.unit);
  final String key;
  final String labelEn;
  final String unit;
}

const List<SlabField> kSlabFields = <SlabField>[
  SlabField('fcu', 'Concrete fcu', 'MPa'),
  SlabField('fy', 'Steel fy', 'MPa'),
  SlabField('cover', 'Clear cover', 'mm'),
  SlabField('barDia', 'Main bar db', 'mm'),
  SlabField('thickness', 'Thickness t', 'mm'),
];

/// بند ٩'s top mesh, as the engineer calls it: one diameter and one spacing.
/// Two fields on their own list, because a blank mesh is a real answer - the
/// five above are required, these two are not.
const List<SlabField> kSlabMeshFields = <SlabField>[
  SlabField('topMeshDia', 'Top mesh bar db', 'mm'),
  SlabField('topMeshSpacing', 'Top mesh spacing', 'mm'),
];

class SlabScreen extends StatefulWidget {
  const SlabScreen({super.key, this.project, this.save});

  /// The open project, or null when none is open.
  final Project? project;

  /// How a changed project is written back. Given in a test.
  final Future<SaveResult> Function(Project)? save;

  @override
  State<SlabScreen> createState() => _SlabScreenState();
}

class _SlabScreenState extends State<SlabScreen> {
  late final List<TextEditingController> _c = <TextEditingController>[
    for (final SlabField f in kSlabFields)
      TextEditingController(text: _text(_read(f.key))),
  ];

  late final List<TextEditingController> _m = <TextEditingController>[
    for (final SlabField f in kSlabMeshFields)
      TextEditingController(text: _text(_read(f.key))),
  ];

  double? _read(String key) => widget.project?.maybeNumber('slab', key);

  static String _text(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    for (final TextEditingController c in _m) {
      c.dispose();
    }
    super.dispose();
  }

  double? _mvalue(int i) =>
      double.tryParse(_m[i].text.trim().replaceAll(',', '.'));

  void _writeMesh(int i, String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    p.modules['slab'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['slab']!.remove(kSlabMeshFields[i].key);
    } else {
      p.modules['slab']![kSlabMeshFields[i].key] = v;
    }
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  double? _value(int i) => double.tryParse(_c[i].text.trim().replaceAll(',', '.'));

  List<SlabField> get _missing {
    final List<SlabField> out = <SlabField>[];
    for (int i = 0; i < kSlabFields.length; i++) {
      if (_value(i) == null) out.add(kSlabFields[i]);
    }
    return out;
  }

  SlabInputs? get _inputs {
    if (_missing.isNotEmpty) return null;
    // The durability leg comes from the project's cover card, which already
    // holds it: without it the sheet's cov_s = MAX(durability, fire) has one
    // leg unknown, so the cover verdict reads REVIEW on a project that has
    // chosen its exposure class. This is a wire, not a rule: the value is the
    // card's own.
    final CoverInputs covers = coverInputs(
      ProjectInputs(project: widget.project),
    );
    final double durability = covers.slab.durabilityMinimumMm;
    return SlabInputs(
      fcu: _value(0)!,
      fy: _value(1)!,
      cover: _value(2)!,
      barDiameter: _value(3)!,
      thickness: _value(4)!,
      durabilityCoverMm: durability > 0 ? durability : null,
      // بند ٩'s line, as typed. Blank stays blank: the plate prints a dash and
      // the verdict says it cannot be checked, rather than reading zero.
      topMesh: SlabTopMeshLine(
        diameterMm: _mvalue(0),
        spacingMm: _mvalue(1),
      ),
    );
  }

  void _write(int i, String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    p.modules['slab'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['slab']!.remove(kSlabFields[i].key);
    } else {
      p.modules['slab']![kSlabFields[i].key] = v;
    }
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final SlabInputs? inputs = _inputs;
    final List<Computed> rows = inputs == null ? const <Computed>[] : inputs.results;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('Slab design'),
          subtitle: widget.project == null ? tr('No project open') : tr('The sheet holds these five'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kSlabFields.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(tr(kSlabFields[i].labelEn), style: ts(context, size: 13)),
                      ),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          key: ValueKey<String>(kSlabFields[i].key),
                          controller: _c[i],
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                          ],
                          style: ts(context, size: 14, weight: FontWeight.w600),
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (String v) => _write(i, v),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 42,
                        child: Text(kSlabFields[i].unit, style: ts(context, size: 11, color: t.muted)),
                      ),
                    ],
                  ),
                ),
              for (int i = 0; i < kSlabMeshFields.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(tr(kSlabMeshFields[i].labelEn),
                            style: ts(context, size: 13)),
                      ),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          key: ValueKey<String>(kSlabMeshFields[i].key),
                          controller: _m[i],
                          textAlign: TextAlign.center,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                          ],
                          style: ts(context, size: 14, weight: FontWeight.w600),
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (String v) => _writeMesh(i, v),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 42,
                        child: Text(kSlabMeshFields[i].unit,
                            style: ts(context, size: 11, color: t.muted)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Results'),
          subtitle: inputs == null
              ? tr('Not computed')
              : tr('Each row with its own cell'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (inputs == null)
                Text(
                  '${tr('Not computed')} — ${tr('missing')}: '
                  '${_missing.map((SlabField f) => tr(f.labelEn)).join(' · ')}',
                  style: ts(context, size: 12.5, color: t.amber),
                )
              else
                for (final Computed r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(_arabicOnly(r.label), style: ts(context, size: 13)),
                              if (r.formula.isNotEmpty)
                                Text(r.formula, style: ts(context, size: 10.5, color: t.faint)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            // The number and its unit are one thing: isolated
                            // together, they read '115.0 mm'. Split by the RTL
                            // paragraph they read as a unit with no number and
                            // a number with no unit.
                            Text(
                              _pair(_valueText(r), r.unit),
                              style: ts(context, size: 14, weight: FontWeight.w600),
                            ),
                            if (r.state != Verification.definition)
                              Text(
                                r.state.name.toUpperCase(),
                                style: ts(context, size: 9.5, color: _stateColor(t, r.state)),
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
    );
  }

  /// The Arabic half of an engine label. The engine carries both languages in
  /// one string; the screen is Arabic, so it prints one.
  String _arabicOnly(String label) {
    final List<String> parts = label.split('|');
    if (parts.length < 2) return label.trim();
    for (final String part in parts) {
      if (RegExp(r'[\u0600-\u06FF]').hasMatch(part)) return part.trim();
    }
    return parts.first.trim();
  }

  /// A value that is the verdict word is not a value: the engine hands back its
  /// own verdict in `value` on a few rows, and printing it there puts the same
  /// word on the row twice. An em dash stands where a number should be.
  String _valueText(Computed r) {
    final String v = r.value.trim();
    if (v.isEmpty) return '—';
    if (v.toUpperCase() == r.state.name.toUpperCase()) return '—';
    return v;
  }

  String _pair(String value, String unit) =>
      '\u2066${value.isEmpty ? '' : value}${unit.isEmpty ? '' : ' $unit'}\u2069'.trim();

  Color? _stateColor(AppTokens t, Verification v) {
    switch (v) {
      case Verification.codeVerified:
        return null;
      case Verification.definition:
        return null;
      case Verification.arithmeticOnly:
        return t.muted;
      case Verification.review:
        return t.amber;
      case Verification.invalid:
        return t.rose;
    }
  }
}
