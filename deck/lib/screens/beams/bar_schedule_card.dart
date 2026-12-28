// جدول حديد الكمرات: the bar schedule the beam plan has been waiting for.
//
// `scheduleForModel` was written and never called from lib/: it turned every
// line's design into bar rows - marks, counts, diameters, anchorage and weight -
// and no screen asked it. The chain stops here, so the rows are shown here.
//
// The card does not re-derive a row: it prints what the engine returns, and when
// the schedule has no rows it says which of the two reasons it is - no model, or
// a model whose lines the engine refuses - rather than an empty table.
import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/schedule/schedule_engine.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';

class BarScheduleCard extends StatefulWidget {
  const BarScheduleCard({super.key});

  @override
  State<BarScheduleCard> createState() => _BarScheduleCardState();
}

class _BarScheduleCardState extends State<BarScheduleCard> {
  BarSchedule? _schedule;
  bool _ran = false;

  void _run() {
    final BuildingModel? m = context.app.model;
    if (m == null) return;
    setState(() {
      _schedule = scheduleForModel(m);
      _ran = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? model = context.app.model;
    final BarSchedule? s = _schedule;

    return SectionCard(
      title: tr('The bar schedule'),
      subtitle: tr('every beam line as bars: mark, count, diameter, length, weight'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (model == null)
            Text(
              tr('No model: the schedule is built from the lines, and a row for '
                 'a line nobody designed would be a bar for another building'),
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
                  key: const ValueKey<String>('bs_run'),
                  onPressed: _run,
                  child: Text(tr('Build the schedule')),
                ),
              ],
            ),
            if (!_ran)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr('Not built yet: press to run the schedule'),
                  style: ts(context, size: 12.5, color: t.muted),
                ),
              )
            else if (s == null || s.rows.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr('The schedule came back with no rows: every line the model '
                     'carries is refused by the engine, and the beams card above '
                     'says which input each one is missing'),
                  style: ts(context, size: 12.5, color: t.amber),
                ),
              )
            else ...<Widget>[
              engineLine(context, t, 'Rows', '${s.rows.length}'),
              engineLine(
                context,
                t,
                'Beam steel',
                '${s.steelKg.toStringAsFixed(0)} kg',
              ),
              if (s.slabMarks.isNotEmpty)
                engineLine(
                  context,
                  t,
                  'Slab steel',
                  '${s.slabSteelKg.toStringAsFixed(0)} kg',
                ),
              const SizedBox(height: 6),
              for (final ScheduleRow r in s.rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: 58,
                            child: Text(
                              r.mark,
                              style: ts(context, size: 12, weight: FontWeight.w700),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${r.section}',
                              style: ts(context, size: 11.5, color: t.muted),
                            ),
                          ),
                          Text(
                            '${r.steelKg.toStringAsFixed(0)} kg',
                            style: ts(context, size: 11.5, weight: FontWeight.w600),
                          ),
                        ],
                      ),
                      Text(
                        '${tr('bottom')} ${r.bottomBars} · '
                        '${tr('top')} ${r.topBars} · '
                        '${tr('stirrups')} ${r.stirrups}',
                        style: ts(context, size: 11.5),
                      ),
                      if (r.status.isNotEmpty)
                        Text(
                          r.status,
                          style: ts(context, size: 10.5, color: t.faint),
                        ),
                    ],
                  ),
                ),
              if (s.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    s.note,
                    style: ts(context, size: 11, color: t.faint),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
