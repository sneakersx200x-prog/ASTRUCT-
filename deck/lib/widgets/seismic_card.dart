// The seismic card: the rows on a dashboard. It is not merged into the
// dashboard yet, so nothing in lib imports it; it lives here, out of
// lib/screens, because it is a widget and not a screen.
import 'package:flutter/material.dart';

import '../engine/design/seismic/seismic_engine.dart';
import '../engine/results/seismic_rows.dart';
import '../l10n/l10n.dart';
import 'section_card.dart';

/// The card: the answer, the chain, and the gates, at a glance.
class SeismicCard extends StatelessWidget {
  const SeismicCard({super.key, required this.report});

  final SeismicReport report;

  @override
  Widget build(BuildContext context) {
    final List<SeismicRow> rows = seismicRows(report);
    final int open = rows
        .where((SeismicRow r) => r.kind == SeismicRowKind.unset)
        .length;
    return SectionCard(
      title: tr('SEISMIC'),
      subtitle: tr('Every number below names its clause and its page'),
      trailing: open == 0 ? null : Text('$open'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final SeismicRow r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(rtlSentence(tr(r.label)))),
                  const SizedBox(width: 8),
                  // The value and its source are flexible and clip with an
                  // ellipsis: a row whose three cells cannot fit was drawn
                  // wider than the card, and the black-and-yellow stripe on a
                  // 360 screen is the card saying it lost a column.
                  Flexible(
                    child: Text(
                      r.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: r.kind == SeismicRowKind.refused
                            ? Theme.of(context).colorScheme.error
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      r.source,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
