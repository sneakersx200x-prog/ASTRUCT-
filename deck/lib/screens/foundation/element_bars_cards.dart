// جدول حديد الأعمدة والقواعد: the half of the bar schedule the beam card does
// not cover.
//
// `bar_schedules.dart` builds one `ElementSchedule` per column group and one per
// footing - marks, diameters, cut lengths, counts and the rule each count came
// from - and nothing in lib/ called it. The beam schedule came from
// scheduleForModel; the columns and the footings had no rows at all, and a
// reader who has a beam schedule and no column schedule reads that as a gap in
// the app, because it is one.
//
// Both cards take the design the screen already computed and print what the
// engine returns. Neither re-derives a row, and neither prints an empty table:
// no design says which design is missing.
import 'package:flutter/material.dart';

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/schedule/bar_schedules.dart';
import '../../engine/input/tools/bar_schedule.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

/// One element's rows, printed as the schedule built them.
Widget _scheduleBlock(BuildContext context, AppTokens t, ElementSchedule s) {
  final double kg = s.rows.fold(0.0, (a, r) => a + r.weightKg);
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${s.code} · ${s.kind}',
                style: ts(context, size: 12.5, weight: FontWeight.w700),
              ),
            ),
            Text(
              '${kg.toStringAsFixed(1)} kg',
              style: ts(context, size: 12, weight: FontWeight.w600),
            ),
          ],
        ),
        Text(s.basis, style: ts(context, size: 10.5, color: t.faint)),
        const SizedBox(height: 4),
        for (final BarScheduleRow r in s.rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 52,
                  child: Text(r.mark, style: ts(context, size: 11.5)),
                ),
                Expanded(
                  child: Text(
                    r.cannotCount.isNotEmpty
                        ? r.cannotCount
                        : '${r.count} × Ø${r.diameterMm.toStringAsFixed(0)}'
                              ' · ${r.cutMm.toStringAsFixed(0)} mm'
                              '${r.role.isEmpty ? '' : ' · ${r.role}'}',
                    style: ts(
                      context,
                      size: 11,
                      color: r.cannotCount.isNotEmpty ? t.fail : t.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final String n in s.notes)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(n, style: ts(context, size: 10.5, color: t.faint)),
          ),
      ],
    ),
  );
}

class ColumnBarsCard extends StatelessWidget {
  const ColumnBarsCard({super.key, required this.design});

  final ColumnsDesign? design;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final ColumnsDesign? d = design;
    final List<ColumnGroupResult> groups = d == null
        ? const <ColumnGroupResult>[]
        : d.groups.where((ColumnGroupResult g) => g.active).toList();
    return SectionCard(
      title: tr('The column bars'),
      subtitle: tr('one schedule per column group, from the design above'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (d == null)
            Text(
              tr('No column design yet: the bars are read off the section and '
                 'the count the design chose, and nothing here guesses one'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else if (groups.isEmpty)
            Text(
              tr('The design has no active group: the grades or the grid are '
                 'missing, and the cards above say which'),
              style: ts(context, size: 12.5, color: t.amber),
            )
          else
            for (final ColumnGroupResult g in groups)
              _scheduleBlock(context, t, columnElementSchedule(g)),
        ],
      ),
    );
  }
}

class FootingBarsCard extends StatelessWidget {
  const FootingBarsCard({super.key, required this.config, required this.design});

  final FootingsConfig? config;
  final FootingsDesign? design;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final FootingsConfig? c = config;
    final FootingsDesign? d = design;
    return SectionCard(
      title: tr('The footing bars'),
      subtitle: tr('one schedule per footing, dowels included'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (c == null || d == null || d.results.isEmpty)
            Text(
              tr('No footing design yet: the bars are read off the pad the '
                 'design sized, and a pad nobody sized has no bars'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else
            for (final FootingResult f in d.results)
              _scheduleBlock(context, t, footingElementSchedule(c, f)),
        ],
      ),
    );
  }
}
