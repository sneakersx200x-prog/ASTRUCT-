// القواعد على الشبكة: where the pads the engine designed actually stand.
//
// The resolver in model/model_footings.dart is the only thing that turns a
// designed footing into a pad, and until a screen called it nothing could: the
// model carries the grid and the design carries the sizes, and no one joined
// them. This card is that join, and it prints the two lists the resolver keeps
// apart on purpose: the pads that stand at a column, and the footings that have
// no column with their size and the reason. A footing drawn at the grid origin
// because it had nowhere else to go is a pad somebody will believe.
import 'package:flutter/material.dart';

import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/model_footings.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

class FootingPlacementCard extends StatelessWidget {
  const FootingPlacementCard({
    super.key,
    required this.model,
    required this.design,
  });

  /// The model's grid and columns. Null when the project does not hold the
  /// inputs a model needs, and then a footing has no place to be checked
  /// against.
  final BuildingModel? model;

  /// The footings the engine designed. Null when the design did not run.
  final FootingsDesign? design;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? m = model;
    final FootingsDesign? d = design;

    return SectionCard(
      title: tr('The footings on the grid'),
      subtitle: tr('where each designed pad stands, and which have no column'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (m == null)
            Text(
              tr('No grid: the model is not entered, so a footing has no place '
                 'to be checked against'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else if (d == null || d.results.isEmpty)
            Text(
              tr('No design to place'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else ..._placed(context, t, m, d),
        ],
      ),
    );
  }

  List<Widget> _placed(
    BuildContext context,
    AppTokens t,
    BuildingModel model,
    FootingsDesign design,
  ) {
    final FootingsOnModel on = footingsOnModel(model, design);
    return <Widget>[
      engineLine(context, t, 'Pads on the grid', '${on.pads.length}'),
      engineLine(context, t, 'Footings with no column', '${on.unplaced.length}'),
      engineLine(context, t, 'Columns claimed twice', '${on.shared.length}'),
      for (final UnplacedFooting u in on.unplaced)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${u.code} — ${u.widthM.toStringAsFixed(2)} × '
                '${u.lengthM.toStringAsFixed(2)} × '
                '${u.depthM.toStringAsFixed(2)} m',
                style: ts(context, size: 12.5, weight: FontWeight.w600),
              ),
              Text(u.reason, style: ts(context, size: 11.5, color: t.fail)),
            ],
          ),
        ),
      for (final MapEntry<String, List<String>> e in on.shared.entries)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${e.key}: ${e.value.join(' · ')}',
            style: ts(context, size: 11.5, color: t.amber),
          ),
        ),
      if (on.clean)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            tr('Every footing stands on its own column, and no column carries '
               'two'),
            style: ts(context, size: 11.5, color: t.muted),
          ),
        ),
    ];
  }
}
