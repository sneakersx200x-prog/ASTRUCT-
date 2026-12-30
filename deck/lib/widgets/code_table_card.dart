import 'package:flutter/material.dart';

import '../data/code_tables.dart';
import '../l10n/l10n.dart';

/// A code table on the page: what it settles, the cells, and the reading under
/// them.
///
/// The card's content is the table. The paragraph the register holds - the page
/// number, the resolution, what was checked and what was corrected - is not the
/// card's face: it goes in one small line under the table, and the verdict stays
/// a chip, so a reader who wants the cells sees the cells.
///
/// A table with no cells says so. Drawing the frame of a table with nothing in
/// it, or filling it with a shape that looks right, is a table nobody read
/// presented as a table that was.
class CodeTableCard extends StatelessWidget {
  const CodeTableCard({super.key, required this.table});

  final CodeTable table;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  trf('Table {0}', <String>[table.number]),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                pageRef(table.page),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          // The one line of prose on the face: what this table settles.
          Text(
            tr(table.purpose),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          if (table.hasCells)
            _Cells(table: table, theme: theme)
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                tr('the cells of this table are not loaded: the register holds '
                    'its address and its evidence, not its rows'),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.error),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              if (table.state != null) ...<Widget>[
                Text(
                  tr(table.state!),
                  style: theme.textTheme.labelSmall?.copyWith(color: cs.primary),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  <String>[
                    if (table.clause.isNotEmpty) trf('cl {0}', <String>[table.clause]),
                    if (table.readOn != null) trf('read {0}', <String>[table.readOn!]),
                    if (table.dpi != null) '${table.dpi} dpi',
                  ].join(' · '),
                  style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The table itself: a heading row, then one row per line of the paper.
///
/// Every cell is its own text, laid out left to right, because a number, a
/// slash and a unit read that way in every language, and a column of numbers in
/// a right-to-left paragraph lays out backwards.
class _Cells extends StatelessWidget {
  const _Cells({required this.table, required this.theme});

  final CodeTable table;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = theme.colorScheme;
    final int n = table.columns.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: cs.outlineVariant)),
          ),
          child: Row(
            children: <Widget>[
              for (final CodeTableColumn c in table.columns)
                Expanded(
                  flex: 3,
                  child: Text(
                    c.unit == null ? c.label : '${c.label} (${c.unit})',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (final List<String> row in table.rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < n; i++)
                  Expanded(
                    flex: 3,
                    child: Text(
                      i < row.length ? row[i] : '',
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
