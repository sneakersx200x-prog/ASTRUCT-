// كمرات المبنى: the sweep the drawing was missing.
//
// The beam plan has no designs to draw until something designs every line the
// model carries. This card runs that sweep - `beamsOnModel` - and keeps the
// three answers apart: the lines that have a design, the lines that have a
// refusal with the engine's own reason, and the beams drawn by hand that no
// grid line carries.
//
// The result is written to AppState, not kept on the card: the bar schedule and
// the beam plan read the same list, so the drawing and the schedule cannot be
// two different designs of one line. Running it is a press, not a side effect
// of opening the page: a sweep over every line is work, and the reader should
// see it happen.
import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/model_beams.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';

class BuildingBeamsCard extends StatefulWidget {
  const BuildingBeamsCard({super.key});

  @override
  State<BuildingBeamsCard> createState() => _BuildingBeamsCardState();
}

class _BuildingBeamsCardState extends State<BuildingBeamsCard> {
  void _run() {
    final BuildingModel? m = context.app.model;
    if (m == null) return;
    setState(() {
      context.app.beams = beamsOnModel(m);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? model = context.app.model;
    final BeamsOnModel? beams = context.app.beams;

    return SectionCard(
      title: tr('The building\'s beams'),
      subtitle: tr('every line the model carries, designed or refused by name'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (model == null)
            Text(
              tr('No model: the lines, the spans and the loads come from it, '
                 'and a beam designed without them is a beam of another '
                 'building'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${model.beamLines.length} ${tr('lines in the model')}',
                    style: ts(context, size: 12.5, color: t.muted),
                  ),
                ),
                TextButton(
                  key: const ValueKey<String>('bb_run'),
                  onPressed: _run,
                  child: Text(tr('Design every line')),
                ),
              ],
            ),
            if (beams == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr('Not designed yet: press to run the sweep'),
                  style: ts(context, size: 12.5, color: t.muted),
                ),
              )
            else ...<Widget>[
              engineLine(context, t, 'Designed', '${beams.designed.length}'),
              engineLine(context, t, 'Refused', '${beams.refused.length}'),
              engineLine(context, t, 'Beams off the grid', '${beams.offGrid.length}'),
              for (final BeamOnModel b in beams.refused)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        b.line.name,
                        style: ts(context, size: 12.5, weight: FontWeight.w700),
                      ),
                      Text(
                        b.refusal ?? '',
                        style: ts(context, size: 11.5, color: t.fail),
                      ),
                    ],
                  ),
                ),
              if (beams.offGrid.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${tr('No grid line carries')}: ${beams.offGrid.join(' · ')}',
                    style: ts(context, size: 11.5, color: t.amber),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
