// The slab screen: five inputs, the engine, and the rows it returns.
//
// The fields start empty when the project holds nothing. A blank field is not a
// zero: the engine is not called until all five are held, and the screen says
// which ones are missing instead of designing on a number nobody typed.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dxf/slab_dxf.dart';
import '../../engine/design/slab/slab_engine.dart';
import '../../engine/design/slab/slab_project_inputs.dart';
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

/// The four numbers the panel - and so the plate - is designed on. They are not
/// decoration on the section above: without the span, the load and the end
/// continuity there is no panel, and a plate drawn on a stand-in span is a
/// drawing of a slab nobody has.
const List<SlabField> kSlabGeometryFields = <SlabField>[
  SlabField('spanM', 'Span L', 'm'),
  SlabField('otherSpanM', 'Other span', 'm'),
  SlabField('wu', 'Design load wu', 'kN/m²'),
  SlabField('continuity', 'End continuity', '0/1/2'),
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

  late final List<TextEditingController> _g = <TextEditingController>[
    for (final SlabField f in kSlabGeometryFields)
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
    for (final TextEditingController c in _g) {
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

  /// The panel's four, written the same way as the mesh above: on every change,
  /// and removed from the project when the field is cleared. An empty field is
  /// an absent number, not a zero the design would then run on.
  void _writeGeometry(int i, String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    p.modules['slab'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['slab']!.remove(kSlabGeometryFields[i].key);
    } else {
      p.modules['slab']![kSlabGeometryFields[i].key] = v;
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
    // The plate's own numbers, read from the project rather than from these
    // controllers: a card built from the widget would prove nothing about what
    // the project can rebuild tomorrow.
    final SlabProjectRead plateRead = slabFromProject(widget.project);    return ListView(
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
              for (int i = 0; i < kSlabGeometryFields.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(tr(kSlabGeometryFields[i].labelEn),
                            style: ts(context, size: 13)),
                      ),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          key: ValueKey<String>(kSlabGeometryFields[i].key),
                          controller: _g[i],
                          textAlign: TextAlign.center,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                          ],
                          style: ts(context, size: 14, weight: FontWeight.w600),
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (String v) => _writeGeometry(i, v),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 42,
                        child: Text(kSlabGeometryFields[i].unit,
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
        const SizedBox(height: 18),
        // The plate the report prints, built from the project and nothing else:
        // if this card can stand, the plate can be rebuilt tomorrow. Its numbers
        // come from [slabFromProject], the same reader the plate itself uses.
        SectionCard(
          title: tr('Slab plate'),
          subtitle: plateRead.complete
              ? tr('Rebuilt from the project')
              : tr('Not enough saved to rebuild it'),
          child: plateRead.complete
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final (String, String) row in _plateRows(plateRead))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(row.$1, style: ts(context, size: 12.5)),
                            ),
                            Text(
                              row.$2,
                              style: ts(context, size: 13, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                  ],
                )
              : Text(
                  // Its own sentence, not the section's: the two cards name
                  // different gaps, and one page should not print the same
                  // "missing" line twice.
                  '${tr('Not drawn yet')} — ${tr('needs')}: '
                  '${plateRead.missing.map((String m) => tr(m)).join(' · ')}',
                  style: ts(context, size: 12.5, color: t.amber),
                ),
        ),
      ],
    );
  }

  /// What the plate will say, in the same words the drawing uses, so a reader
  /// comparing the two is comparing one answer printed twice.
  List<(String, String)> _plateRows(SlabProjectRead read) {
    final PanelResult p = read.panel!;
    final SlabInputs i = read.inputs!;
    // Each value is one run: '4.00 m' in an RTL paragraph is read 'm 4.00',
    // a unit before its number, which is the same defect _pair fixes on the
    // rows above.
    String one(String v) => '\u2066$v\u2069';
    return <(String, String)>[
      (tr('Span L'), one('${p.spanM.toStringAsFixed(2)} m')),
      (tr('Panel ratio'), one(p.ratio.toStringAsFixed(2))),
      (tr('Thickness t'), one('${i.thickness.toStringAsFixed(0)} mm')),
      (tr('As bottom'), one('${p.asPos.toStringAsFixed(0)} mm²/m')),
      (
        tr('Bar spacing'),
        one('Ø${i.barDiameter.toStringAsFixed(0)} @ '
            '${SlabDxf.spacingFor(i, p.asPos).toStringAsFixed(0)} c/c'),
      ),
      (tr('As top'), one('${p.asNeg.toStringAsFixed(0)} mm²/m')),
      (tr('Top mesh'), one(i.topMesh?.label ?? '—')),
    ];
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
