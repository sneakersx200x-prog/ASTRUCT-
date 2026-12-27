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
import '../../engine/design/slab/slab_top_mesh.dart';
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

/// The top mesh بند ٩ asks for above 160 mm, as the engineer calls it: one bar
/// diameter and one spacing. Two numbers, because a mesh is a bar line and an
/// area nobody can check against a drawing is a number without a bar behind it.
const List<SlabField> kSlabTopMeshFields = <SlabField>[
  SlabField('topMeshDia', 'Top mesh bar db', 'mm'),
  SlabField('topMeshSpacing', 'Top mesh spacing', 'mm'),
];

/// The one sentence a hollow-block project gets from the design cards, and the
/// reason it is one sentence rather than a number: the ribs are not designed
/// here, so there is nothing to print. The weight is still worked out above it,
/// because a hollow-block floor's weight is a real answer this app has.
const String kRibbedNotDesigned =
    'Ribbed slabs are not designed in this version yet - the app does not work out the ribs, so it will not print a solid slab\'s design for a ribbed floor';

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

/// One line of the bay table: which bay, which line of steel, and the area -
/// or the reason that bay has no design.
class _BayLine {
  const _BayLine(this.bay, this.label, this.key, this.mm2,
      {this.reason, this.topMesh});
  final String bay;
  final String label;
  final String key;
  final double? mm2;
  final String? reason;

  /// بند ٩'s requirement for this bay, where the bay carries one: the greater
  /// of the two directions on a two-way panel, because the floor has to satisfy
  /// both and the mesh is called once.
  final SlabTopMeshRequirement? topMesh;
}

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

  late final List<TextEditingController> _tc = <TextEditingController>[
    for (final SlabField f in kSlabTopMeshFields)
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
    for (final TextEditingController c in _tc) {
      c.dispose();
    }
    super.dispose();
  }

  double? _value(int i) => double.tryParse(_c[i].text.trim().replaceAll(',', '.'));

  double? _rvalue(int i) =>
      double.tryParse(_rc[i].text.trim().replaceAll(',', '.'));

  double? _tvalue(int i) =>
      double.tryParse(_tc[i].text.trim().replaceAll(',', '.'));

  void _writeTopMesh(int i, String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    p.modules['slab'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['slab']!.remove(kSlabTopMeshFields[i].key);
    } else {
      p.modules['slab']![kSlabTopMeshFields[i].key] = v;
    }
    final Future<SaveResult> Function(Project) writer =
        widget.save ?? ProjectStore().save;
    writer(p);
  }

  /// What the called mesh provides, or null until both numbers are entered: a
  /// diameter with no spacing is not a bar line, and half a bar line is not a
  /// number to measure a clause against.
  double? get _providedTopMesh {
    final double? d = _tvalue(0);
    final double? s = _tvalue(1);
    if (d == null || s == null) return null;
    return slabTopMeshProvidedMm2PerM(diameterMm: d, spacingMm: s);
  }

  /// The bay that asks for the most top mesh, because the mesh is called once
  /// for the floor and has to satisfy every bay under it.
  ({String bay, SlabTopMeshRequirement requirement})? _governingTopMesh(
      List<_BayLine> lines) {
    String? bay;
    SlabTopMeshRequirement? best;
    for (final _BayLine l in lines) {
      final SlabTopMeshRequirement? r = l.topMesh;
      if (r == null || !r.applies) continue;
      if (best == null || r.requiredMm2PerM > best.requiredMm2PerM) {
        best = r;
        bay = l.bay;
      }
    }
    if (best == null || bay == null) return null;
    return (bay: bay, requirement: best);
  }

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

  /// Every bay of the grid, each designed on its own spans and its own
  /// continuity, and each carrying the reason it has no design when it has
  /// none. A bay is not the first bay: the screen used to show (0, 0)'s steel
  /// as though it were the floor's, and the bay with the long span - the one
  /// that governs - was never asked.
  List<_BayLine> _bayLines(SlabInputs? inputs) {
    final BuildingModel? m = widget.model;
    if (m == null) return const <_BayLine>[];
    final List<_BayLine> out = <_BayLine>[];
    for (int i = 0; i < m.xSpans.length; i++) {
      for (int j = 0; j < m.ySpans.length; j++) {
        final String bay = 'X${i + 1}-Y${j + 1}';
        if (inputs == null) {
          out.add(_BayLine(bay, '', 'reason', null, reason: 'the grades'));
          continue;
        }
        final TwoWayDesign? p = twoWayPanelFromModel(
          m,
          i: i,
          j: j,
          fcu: inputs.fcu,
          fy: inputs.fy,
          coverMm: inputs.cover,
          barMm: inputs.barDiameter,
        );
        if (p == null) {
          out.add(_BayLine(bay, '', 'reason', null,
              reason: 'the building and its loads'));
          continue;
        }
        if (p.twoWay) {
          final SlabAnchorage? a = slabAnchorage(p, fcu: inputs.fcu);
          out.addAll(<_BayLine>[
            _BayLine(bay, 'Bottom, short span', 'bottomShort', p.asPosShort,
                topMesh: _greaterTopMesh(p.topMeshShort, p.topMeshLong)),
            _BayLine(bay, 'Top, short span', 'topShort', p.asNegShort),
            _BayLine(bay, 'Bottom, long span', 'bottomLong', p.asPosLong),
            _BayLine(bay, 'Top, long span', 'topLong', p.asNegLong),
            _BayLine(bay, 'Minimum per metre', 'min', p.asMinPerMetreMm2),
            if (a != null)
              _BayLine(bay, 'Anchorage, bottom', 'anchBottom', a.bottomMm),
            if (a != null) _BayLine(bay, 'Anchorage, top', 'anchTop', a.topMm),
          ]);
          continue;
        }
        // A bay longer than twice its short side is designed one-way, on the
        // short side: the two-way tables do not apply to it.
        final PanelResult? o = oneWayPanelFromModel(
          m,
          i: i,
          j: j,
          fcu: inputs.fcu,
          fy: inputs.fy,
          coverMm: inputs.cover,
          barMm: inputs.barDiameter,
        );
        if (o == null) {
          out.add(_BayLine(bay, '', 'reason', null,
              reason: 'the building and its loads'));
          continue;
        }
        out.addAll(<_BayLine>[
          _BayLine(bay, 'Bottom, short span', 'bottomShort', o.asPos,
              topMesh: o.topMesh),
          _BayLine(bay, 'Top, short span', 'topShort', o.asNeg),
          _BayLine(bay, 'Minimum per metre', 'min', o.asMinPerMetreMm2),
        ]);
      }
    }
    return out;
  }

  /// The larger of a two-way panel's two directions, or the one that exists.
  static SlabTopMeshRequirement? _greaterTopMesh(
    SlabTopMeshRequirement? a,
    SlabTopMeshRequirement? b,
  ) {
    if (a == null) return b;
    if (b == null) return a;
    return b.requiredMm2PerM > a.requiredMm2PerM ? b : a;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final SlabInputs? inputs = _inputs;
    // Every bay of the grid, each designed on its own spans and its own
    // continuity. The screen used to design bay (0, 0) and show its steel as
    // though it were the floor's: a four-bay slab read as one number, and the
    // bay with the long span - the one that governs - was never asked.
    final List<_BayLine> bayLines = _bayLines(inputs);
    // A hollow-block floor is weighed on this screen and **not designed**: the
    // ribbed module `ribbed_slab.dart` holds the whole design - the branch, the
    // moments, the sub-slab, the topping steel, the curtailment - and nothing
    // calls it. So a hollow-block project used to fall through to the solid-slab
    // design at the same overall depth and be told it carries a solid slab's
    // moment. That is not the same floor and it is not in the safe direction, so
    // the design cards name the gap instead of printing a number for it.
    final bool ribsNotDesigned = _kind == SlabKind.hollowBlock;
    final List<Computed> rows = inputs == null ? const <Computed>[] : inputs.results;
    // بند ٩: the mesh the floor needs is the largest any bay asks for, and the
    // verdict is against the bar line the engineer called - or the reason there
    // is nothing to check yet.
    final ({String bay, SlabTopMeshRequirement requirement})? governing =
        _governingTopMesh(bayLines);
    final SlabTopMeshVerdict verdict = slabTopMeshVerdict(
      requirement: governing?.requirement ??
          slabTopMeshRequirement(thicknessMm: _read('thickness') ?? 0, mainMm2PerM: 0),
      providedMm2PerM: _providedTopMesh,
    );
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
              if (ribsNotDesigned)
                Text(
                  tr(kRibbedNotDesigned),
                  key: const ValueKey<String>('ribbedNotDesigned'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              else if (inputs == null)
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
          title: tr('Every bay'),
          subtitle: widget.model == null
              ? tr('Not computed')
              : tr('each bay on its own spans'),
          child: ribsNotDesigned
              ? Text(
                  tr(kRibbedNotDesigned),
                  key: const ValueKey<String>('ribbedNotDesignedBays'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : widget.model == null
              ? Text(
                  '${tr('Not computed')} — ${tr('missing')}: '
                  '${tr('the building and its loads')}',
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final _BayLine l in bayLines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: <Widget>[
                            SizedBox(
                              width: 52,
                              child: Text(l.bay,
                                  style: ts(context, size: 11, color: t.muted)),
                            ),
                            Expanded(
                              child: Text(
                                l.mm2 == null ? tr(l.reason ?? 'Not computed') : tr(l.label),
                                style: ts(context, size: 13),
                              ),
                            ),
                            Text(
                              l.mm2 == null
                                  ? '—'
                                  : '${l.mm2!.toStringAsFixed(0)} mm²/m',
                              key: ValueKey<String>('${l.bay}-${l.key}'),
                              style: ts(context, size: 14, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Top mesh (cl ٩)'),
          subtitle: tr('the mesh the clause asks for, and the one called'),
          child: ribsNotDesigned
              ? Text(
                  tr(kRibbedNotDesigned),
                  key: const ValueKey<String>('ribbedNotDesignedMesh'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kSlabTopMeshFields.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(tr(kSlabTopMeshFields[i].labelEn),
                            style: ts(context, size: 13)),
                      ),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          key: ValueKey<String>(kSlabTopMeshFields[i].key),
                          controller: _tc[i],
                          textAlign: TextAlign.center,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                          ],
                          style: ts(context, size: 14, weight: FontWeight.w600),
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (String v) => _writeTopMesh(i, v),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 52,
                        child: Text(kSlabTopMeshFields[i].unit,
                            style: ts(context, size: 11, color: t.muted)),
                      ),
                    ],
                  ),
                ),
              if (governing == null)
                Text(
                  tr('no bay asks for a top mesh: every panel is 160 mm or thinner'),
                  key: const ValueKey<String>('topMeshNone'),
                  style: ts(context, size: 12.5, color: t.muted),
                )
              else ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${tr('governed by')} ${governing.bay} — '
                    '${pickText(governing.requirement.lineAr, governing.requirement.lineEn)}',
                    key: const ValueKey<String>('topMeshRequirement'),
                    style: ts(context, size: 11.5, color: t.muted),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    pickText(verdict.lineAr, verdict.lineEn),
                    key: const ValueKey<String>('topMeshVerdict'),
                    style: ts(context, size: 12.5,
                        color: verdict.state == SlabTopMeshState.fails
                            ? t.amber
                            : null),
                  ),
                ),
              ],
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
