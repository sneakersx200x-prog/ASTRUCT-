// The slab screen: five inputs, the engine, and the rows it returns.
//
// The fields start empty when the project holds nothing. A blank field is not a
// zero: the engine is not called until all five are held, and the screen says
// which ones are missing instead of designing on a number nobody typed.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/slab/ribbed_slab.dart';
import '../../engine/design/slab/slab_engine.dart';
import '../../engine/design/slab/slab_schedule.dart';
import '../../engine/design/slab/slab_self_weight.dart';
import '../../engine/design/slab/slab_two_way.dart';
import '../../engine/design/slab/two_way_from_model.dart';
import '../../engine/input/materials/material_tables.dart';
import '../../engine/input/project/project.dart';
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

/// The slab's kind. It decides how the slab's own weight is worked out: a solid
/// 250 mm slab weighs 25 x 0.25 = 6.25 kN/m2, and a hollow-block floor at the
/// same overall depth weighs less because part of that depth is void.
const List<SlabField> kSlabKindFields = <SlabField>[
  SlabField('kind', 'Slab kind', ''),
];

const List<SlabField> kSlabFields = <SlabField>[
  SlabField('fcu', 'Concrete fcu', 'MPa'),
  SlabField('fy', 'Steel fy', 'MPa'),
  SlabField('cover', 'Clear cover', 'mm'),
  SlabField('barDia', 'Main bar db', 'mm'),
  SlabField('thickness', 'Thickness t', 'mm'),
];

/// A hollow-block floor's own dimensions, the four `ribbed_slab.dart` states:
/// the topping over the blocks ts, the rib's width b, the clear space between
/// ribs e (not the centres), and the overall depth t. The block's density is the
/// engineer's input: nothing in the code carries it, and a figure nobody entered
/// would be inherited by every beam and column in the building.
const List<SlabField> kSlabRibFields = <SlabField>[
  SlabField('topping', 'Topping ts', 'mm'),
  SlabField('ribWidth', 'Rib width b', 'mm'),
  SlabField('ribSpace', 'Clear space e', 'mm'),
  SlabField('ribDepth', 'Overall depth t', 'mm'),
  SlabField('blockDensity', 'Block density', 'kN/m³'),
];

class SlabScreen extends StatefulWidget {
  const SlabScreen({super.key, this.project, this.save, this.model});

  /// The open project, or null when none is open.
  final Project? project;

  /// How a changed project is written back. Given in a test.
  final Future<SaveResult> Function(Project)? save;

  /// The building the project holds. The panel's spans and its load come from
  /// here, not from a second copy of them on this screen.
  final BuildingModel? model;

  @override
  State<SlabScreen> createState() => _SlabScreenState();
}

class _SlabScreenState extends State<SlabScreen> {
  late final List<TextEditingController> _c = <TextEditingController>[
    for (final SlabField f in kSlabFields)
      TextEditingController(text: _text(_read(f.key))),
  ];

  late final List<TextEditingController> _rc = <TextEditingController>[
    for (final SlabField f in kSlabRibFields)
      TextEditingController(text: _text(_read(f.key))),
  ];

  late SlabKind _kind = SlabKind.values.firstWhere(
    (SlabKind k) => k.name == widget.project?.value<String>('slab', 'kind'),
    orElse: () => SlabKind.solid,
  );

  double? _read(String key) => widget.project?.maybeNumber('slab', key);

  void _writeKind(SlabKind? k) {
    if (k == null) return;
    setState(() => _kind = k);
    final Project? p = widget.project;
    if (p == null) return;
    p.modules['slab'] ??= <String, dynamic>{};
    p.modules['slab']!['kind'] = k.name;
    final writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  /// The slab's own weight for the kind that is chosen, from the engine that
  /// knows a hollow-block floor is not a solid one.
  SlabSelfWeight get _self => slabSelfWeight(
    SlabSelfInputs(
      kind: _kind,
      thicknessM: (_read('thickness') ?? 0) / 1000,
      concreteKnm3: kReinforcedConcreteDensityKnM3,
      ribs: _ribs,
      blockKnm3: _rvalue(4),
    ),
  );

  /// The ribbed panel the self weight is worked out on, built from the four
  /// fields and handed to the engine as `RibbedDimensions` - the object that
  /// owns the e-versus-S convention, so this screen never reads the spacing
  /// itself. Null until all four are entered.
  RibbedDimensions? get _ribs {
    final double? ts = _rvalue(0);
    final double? b = _rvalue(1);
    final double? e = _rvalue(2);
    final double? t = _rvalue(3);
    if (ts == null || b == null || e == null || t == null) return null;
    return RibbedDimensions(
      kind: RibbedKind.ribbed,
      toppingMm: ts,
      ribWidthMm: b,
      ribSpacingMm: e,
      depthMm: t,
    );
  }

  static String _text(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    for (final TextEditingController c in _rc) {
      c.dispose();
    }
    super.dispose();
  }

  double? _value(int i) => double.tryParse(_c[i].text.trim().replaceAll(',', '.'));

  double? _rvalue(int i) =>
      double.tryParse(_rc[i].text.trim().replaceAll(',', '.'));

  void _writeRib(int i, String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    p.modules['slab'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['slab']!.remove(kSlabRibFields[i].key);
    } else {
      p.modules['slab']![kSlabRibFields[i].key] = v;
    }
    final Future<SaveResult> Function(Project) writer =
        widget.save ?? ProjectStore().save;
    writer(p);
  }

  List<SlabField> get _missing {
    final List<SlabField> out = <SlabField>[];
    for (int i = 0; i < kSlabFields.length; i++) {
      if (_value(i) == null) out.add(kSlabFields[i]);
    }
    return out;
  }

  SlabInputs? get _inputs {
    if (_missing.isNotEmpty) return null;
    return SlabInputs(
      fcu: _value(0)!,
      fy: _value(1)!,
      cover: _value(2)!,
      barDiameter: _value(3)!,
      thickness: _value(4)!,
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
    // The panel the steel is shown for: the first bay of the grid, with the
    // grades the screen holds. Null while the model has no loads or the grades
    // are not entered, and then the card says which one it is waiting for.
    final TwoWayDesign? panel = widget.model == null || inputs == null
        ? null
        : twoWayPanelFromModel(
            widget.model!,
            i: 0,
            j: 0,
            fcu: inputs.fcu,
            fy: inputs.fy,
            coverMm: inputs.cover,
            barMm: inputs.barDiameter,
          );
    // A bay longer than twice its short side is designed one-way, on the short
    // side: the two-way tables do not apply to it, and the one-way panel is the
    // clause's own route.
    // The bars the two-way panel was designed with have an anchorage length;
    // null when the panel has no design, because a zero would read as a bar
    // that needs no anchorage.
    final SlabAnchorage? anchorage =
        panel == null ? null : slabAnchorage(panel, fcu: inputs!.fcu);
    final bool oneWay = panel == null || !panel.twoWay;
    final PanelResult? oneWayPanel = oneWay && widget.model != null && inputs != null
        ? oneWayPanelFromModel(
            widget.model!,
            i: 0,
            j: 0,
            fcu: inputs.fcu,
            fy: inputs.fy,
            coverMm: inputs.cover,
            barMm: inputs.barDiameter,
          )
        : null;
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
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(tr('Slab kind'), style: ts(context, size: 13)),
                    ),
                    SizedBox(
                      width: 150,
                      child: DropdownButton<SlabKind>(
                        key: const ValueKey<String>('slabKind'),
                        isExpanded: true,
                        value: _kind,
                        items: <DropdownMenuItem<SlabKind>>[
                          for (final SlabKind k in SlabKind.values)
                            DropdownMenuItem<SlabKind>(
                              value: k,
                              child: Text(tr(k.labelEn), style: ts(context, size: 12)),
                            ),
                        ],
                        onChanged: _writeKind,
                      ),
                    ),
                  ],
                ),
              ),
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
        SectionCard(
          title: tr('Slab self weight'),
          subtitle: tr('from the kind and the thickness'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(tr('Slab self weight'),
                          style: ts(context, size: 13)),
                    ),
                    Text(
                      _self.knm2 == null
                          ? tr('Not computed')
                          : '${_self.knm2!.toStringAsFixed(2)} kN/m²',
                      style: ts(context, size: 14, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (_kind == SlabKind.hollowBlock) ...<Widget>[
                const Divider(height: 18),
                for (int i = 0; i < kSlabRibFields.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(tr(kSlabRibFields[i].labelEn),
                              style: ts(context, size: 13)),
                        ),
                        SizedBox(
                          width: 110,
                          child: TextField(
                            key: ValueKey<String>(kSlabRibFields[i].key),
                            controller: _rc[i],
                            textAlign: TextAlign.center,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                            ],
                            style: ts(context, size: 14, weight: FontWeight.w600),
                            decoration: const InputDecoration(isDense: true),
                            onChanged: (String v) => _writeRib(i, v),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 52,
                          child: Text(kSlabRibFields[i].unit,
                              style: ts(context, size: 11, color: t.muted)),
                        ),
                      ],
                    ),
                  ),
                // The code's own limits on a ribbed panel, from the same object
                // the weight is worked out on: 6-2-2-1 p.6-14 for e, b and ts.
                for (final RibLimitFailure f in _ribs?.failures() ??
                    const <RibLimitFailure>[])
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${f.clause}: ${f.what} = ${f.given} ${f.unit}, '
                      'the code requires ${f.required}',
                      style: ts(context, size: 11.5, color: t.amber),
                    ),
                  ),
              ],
              if (_self.knm2 == null)
                Text(
                  '${tr('missing')}: ${_self.missing.map((SlabSelfMissing m) => m.name).join(' · ')}',
                  style: ts(context, size: 11.5, color: t.amber),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: oneWay ? tr('One-way steel') : tr('Two-way steel'),
          subtitle: tr('the first bay, with the load the project carries'),
          child: oneWay
              ? (oneWayPanel == null
                  ? Text(
                      '${tr('Not computed')} — ${tr('missing')}: '
                      '${widget.model == null ? tr('the building and its loads') : tr('the grades')}',
                      style: ts(context, size: 12.5, color: t.amber),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final (String, double) row in <(String, double)>[
                          ('Bottom, short span', oneWayPanel.asPos),
                          ('Top, short span', oneWayPanel.asNeg),
                          ('Minimum per metre', oneWayPanel.asMinPerMetreMm2),
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(tr(row.$1), style: ts(context, size: 13)),
                                ),
                                Text(
                                  '${row.$2.toStringAsFixed(0)} mm²/m',
                                  style: ts(context, size: 14, weight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ))
              : panel == null
              ? Text(
                  '${tr('Not computed')} — ${tr('missing')}: '
                  '${widget.model == null ? tr('the building and its loads') : tr('the grades')}',
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final (String, double) row in <(String, double)>[
                      ('Bottom, short span', panel.asPosShort),
                      ('Top, short span', panel.asNegShort),
                      ('Bottom, long span', panel.asPosLong),
                      ('Top, long span', panel.asNegLong),
                      ('Minimum per metre', panel.asMinPerMetreMm2),
                      if (anchorage != null) ('Anchorage, bottom', anchorage.bottomMm),
                      if (anchorage != null) ('Anchorage, top', anchorage.topMm),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(tr(row.$1), style: ts(context, size: 13)),
                            ),
                            Text(
                              '${row.$2.toStringAsFixed(0)} mm²/m',
                              style: ts(context, size: 14, weight: FontWeight.w600),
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
