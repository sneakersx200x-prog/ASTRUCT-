// The concrete of the open building, part by part, from its own geometry.
//
// The measure is `concrete_quantities`: the slab and the beam parts come from
// the model's spans and the designed sections, and a part the project has not
// designed is named rather than counted as zero. A zero is a computed zero, and
// a total that hides an undsigned member is a total somebody prices.
//
// This page is not the results screen: it measures concrete and nothing else.
import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/quantities/concrete_quantities.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

class QuantitiesScreen extends StatelessWidget {
  const QuantitiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;

    if (project == null) {
      return _card(context, t, tr('No project open'),
          tr('Open a project to measure it'));
    }
    if (model == null) {
      return _card(
        context,
        t,
        tr('Not computed'),
        '${tr('the project has no grid yet')}: '
            '${app.modelGaps.map(tr).join(' · ')}',
      );
    }

    final ConcreteQuantities q = ConcreteQuantities(<ConcretePart>[
      slabPart(model),
      beamPart(model, model.beamDepthPerLine),
    ]);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The concrete of the building'),
          subtitle: tr('measured from the model and the designed sections'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ConcretePart p in q.parts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              tr(p.label),
                              style: ts(context, size: 13, weight: FontWeight.w600),
                            ),
                            Text(
                              p.designed ? p.source : tr(p.missing ?? ''),
                              style: ts(
                                context,
                                size: 10.5,
                                color: p.designed ? t.faint : t.amber,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        p.designed
                            ? '${p.volumeM3!.toStringAsFixed(2)} ${p.unit}'
                            : tr('not computed'),
                        style: ts(
                          context,
                          size: 13,
                          weight: FontWeight.w700,
                          color: p.designed ? null : t.amber,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      tr('The total of the parts that were designed'),
                      style: ts(context, size: 13, weight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${q.totalM3.toStringAsFixed(2)} m3',
                    style: ts(context, size: 14, weight: FontWeight.w700),
                  ),
                ],
              ),
              if (q.notDesigned.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${tr('not designed')}: '
                    '${q.notDesigned.map((ConcretePart p) => tr(p.label)).join(' · ')}',
                    style: ts(context, size: 11.5, color: t.amber),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, AppTokens t, String title, String body) =>
      ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: title,
            child: Text(body, style: ts(context, size: 13, color: t.amber)),
          ),
        ],
      );
}
