// The loads page: the sheet's seven inputs, and the design load they produce.
//
// The chain is `loads_engine`: the slab's own weight from the model's thickness,
// the finishes, the plaster, the partitions and the extra, the floor and roof
// live loads, and the two factored results with the service load beside them.
//
// None of the seven has a default. A load that was never entered is not zero -
// zero is a claim that the floor carries nothing, and every element downstream
// would inherit it - so a missing one stops the chain and is named.
import 'package:flutter/material.dart';

import '../../engine/design/loads/loads_engine.dart';
import '../../engine/input/loads/loads_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import 'combinations_card.dart';
import '../../widgets/section_card.dart';

class LoadsScreen extends StatefulWidget {
  const LoadsScreen({super.key});

  @override
  State<LoadsScreen> createState() => _LoadsScreenState();
}

class _LoadsScreenState extends State<LoadsScreen> {
  final List<EngineField> _fields = <EngineField>[
    EngineField('ld_g', 'Density of the concrete', 'kN/m3', '25'),
    EngineField('ld_t', 'Slab thickness', 'mm'),
    EngineField('ld_fin', 'Finishes', 'kN/m2'),
    EngineField('ld_plas', 'Soffit plaster', 'kN/m2'),
    EngineField('ld_part', 'Partitions', 'kN/m2'),
    EngineField('ld_extra', 'Extra dead load', 'kN/m2'),
    EngineField('ld_rfin', 'Finishes on the roof', 'kN/m2'),
    EngineField('ld_live', 'Live load on a floor', 'kN/m2'),
    EngineField('ld_rlive', 'Live load on the roof', 'kN/m2'),
  ];

  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final Project? p = context.app.project;
    final double? t = p?.maybeNumber('model', 'slabThicknessM');
    if (t != null) {
      final EngineField f = _fields[1];
      if (f.c.text.isEmpty) f.c.text = (t * 1000).toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    for (final EngineField f in _fields) {
      f.c.dispose();
    }
    super.dispose();
  }

  double? _at(String key) =>
      _fields.firstWhere((EngineField f) => f.key == key).value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? g = _at('ld_g');
    // Not `ts`: that name is the style helper, and a local double called ts
    // turns every `ts(context, ...)` below it into a call on a number.
    final double? slabThickness = _at('ld_t');

    final List<String> missing = <String>[
      if (g == null) 'Density of the concrete',
      if (slabThickness == null) 'Slab thickness',
      if (_at('ld_fin') == null) 'Finishes',
      if (_at('ld_plas') == null) 'Soffit plaster',
      if (_at('ld_part') == null) 'Partitions',
      if (_at('ld_extra') == null) 'Extra dead load',
      if (_at('ld_rfin') == null) 'Finishes on the roof',
      if (_at('ld_live') == null) 'Live load on a floor',
      if (_at('ld_rlive') == null) 'Live load on the roof',
    ];

    // The chain runs only when nothing is missing, and both numbers are then
    // not null: the two locals are read once here so the compiler can see it
    // without a `!` on either.
    final double? gConc = g;
    final double? tSlab = slabThickness;
    final LoadsResult? r = (missing.isEmpty && gConc != null && tSlab != null)
        ? computeLoads(
            LoadsInputs(
              gConc: gConc,
              tSlab: tSlab,
              finishes: _at('ld_fin'),
              plaster: _at('ld_plas'),
              partitions: _at('ld_part'),
              extra: _at('ld_extra'),
              roofFinishes: _at('ld_rfin'),
              live: _at('ld_live'),
              roofLive: _at('ld_rlive'),
            ),
          )
        : null;
    final ServiceRatio? ratio = r == null ? null : serviceRatioOf(r);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The loads'),
          subtitle: tr('the sheet\'s seven inputs and the design load they give'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final EngineField f in _fields)
                engineFieldRow(context, t, f, onChanged: () => setState(() {})),
              const SizedBox(height: 8),
              if (r == null)
                Text(
                  '${tr('not computed')}: ${missing.map((String m) => tr(m)).join(' · ')}',
                  style: ts(context, size: 12, color: t.amber),
                )
              else ...<Widget>[
                engineLine(
                  context,
                  t,
                  'The slab\'s own weight',
                  '${r.selfWeight.toStringAsFixed(3)} kN/m2',
                ),
                engineLine(
                  context,
                  t,
                  'The super dead load',
                  '${r.superDead.toStringAsFixed(3)} kN/m2',
                ),
                engineLine(
                  context,
                  t,
                  'The dead load on a floor',
                  '${r.deadFloor.toStringAsFixed(3)} kN/m2',
                ),
                engineLine(
                  context,
                  t,
                  'The dead load on the roof',
                  '${r.deadRoof.toStringAsFixed(3)} kN/m2',
                ),
                engineLine(
                  context,
                  t,
                  'The ultimate load on a floor',
                  '${r.ultimateFloor.toStringAsFixed(3)} kN/m2',
                ),
                engineLine(
                  context,
                  t,
                  'The ultimate load on the roof',
                  '${r.ultimateRoof.toStringAsFixed(3)} kN/m2',
                ),
                engineLine(
                  context,
                  t,
                  'The design load',
                  '${r.ultimate.toStringAsFixed(3)} kN/m2',
                ),
                engineLine(
                  context,
                  t,
                  'The service load',
                  '${r.service.toStringAsFixed(3)} kN/m2',
                ),
                if (ratio != null)
                  engineLine(
                    context,
                    t,
                    'The service ratio',
                    ratio.ratio.toStringAsFixed(4),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        const CombinationsCard(),
      ],
    );
  }
}
