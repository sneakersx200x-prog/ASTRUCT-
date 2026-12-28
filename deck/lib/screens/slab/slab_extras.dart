// Two slab calculations that the panel's own design does not print: what a
// square metre of the floor weighs, and the top mesh بند ٩ asks for.
//
// The weight is `slab_self_weight`: a solid slab from its thickness and the
// concrete's density, and it carries the arithmetic so a reader can check the
// number instead of trusting it. The mesh is `slab_top_mesh`: 20 per cent of the
// main steel or 5 bars of 8 mm per metre, whichever is greater, and nothing at
// or under 160 mm of thickness.
import 'package:flutter/material.dart';

import '../../engine/design/slab/slab_self_weight.dart';
import '../../engine/design/slab/slab_top_mesh.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';

class SlabWeightAndMeshCard extends StatefulWidget {
  const SlabWeightAndMeshCard({super.key, this.thicknessMm, this.concreteKnm3});

  /// The open project's slab thickness, when the page has one.
  final double? thicknessMm;
  final double? concreteKnm3;

  @override
  State<SlabWeightAndMeshCard> createState() => _SlabWeightAndMeshCardState();
}

class _SlabWeightAndMeshCardState extends State<SlabWeightAndMeshCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField(
      'sw_t',
      'Slab thickness',
      'mm',
      widget.thicknessMm == null ? '' : widget.thicknessMm!.toStringAsFixed(0),
    ),
    EngineField(
      'sw_g',
      'Density of the concrete',
      'kN/m3',
      widget.concreteKnm3 == null
          ? ''
          : widget.concreteKnm3!.toStringAsFixed(0),
    ),
    EngineField('sw_as', 'Main steel in the direction', 'mm2/m'),
  ];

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
    final double? tm = _at('sw_t');
    final double? g = _at('sw_g');
    final double? as = _at('sw_as');

    final SlabSelfWeight? weight = (tm == null || g == null)
        ? null
        : slabSelfWeight(
            SlabSelfInputs(
              kind: SlabKind.solid,
              thicknessM: tm / 1000,
              concreteKnm3: g,
            ),
          );
    final SlabTopMeshRequirement? mesh = (tm == null || as == null)
        ? null
        : slabTopMeshRequirement(thicknessMm: tm, mainMm2PerM: as);

    return SectionCard(
      title: tr('The slab\'s own weight and its top mesh'),
      subtitle: tr('two calculations of their own, cl 6-2 and item 9 of the appendix'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (weight == null || !weight.known)
            Text(
              '${tr('not computed')}: ${tr('a field the calculation needs is empty')}',
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'One square metre of the floor weighs',
              '${weight.knm2!.toStringAsFixed(3)} kN/m2',
            ),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 4),
              child: Text(
                weight.working,
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
          ],
          if (mesh != null) ...<Widget>[
            engineLine(
              context,
              t,
              'The top mesh reaches this slab',
              mesh.applies ? tr('yes') : tr('no'),
            ),
            engineLine(
              context,
              t,
              'The top mesh it asks for',
              '${mesh.requiredMm2PerM.toStringAsFixed(1)} mm2/m',
            ),
            engineLine(
              context,
              t,
              'The 20 per cent share governs',
              mesh.fractionGoverns ? tr('yes') : tr('no'),
            ),
          ],
        ],
      ),
    );
  }
}
