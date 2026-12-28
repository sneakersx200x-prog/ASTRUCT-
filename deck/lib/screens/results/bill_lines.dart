// The bill on a phone: the same rows as the sheet, in four columns that fit.
//
// The sheet is 880 wide and belongs on a tablet or a printed page. On a 390
// phone it was cut at the first column, and a table a reader has to drag
// sideways to read is a table he reads the first column of. These are the same
// rows, the same board and the same three decimals - member, section, count and
// volume - so the phone carries the bill and not a picture of part of it.
import 'package:flutter/material.dart';

import '../../engine/design/quantities/concrete_quantities.dart';
import '../../engine/design/quantities/concrete_rows.dart';
import '../../engine/design/quantities/quantity_board.dart';
import 'package:astruct/l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';

class BillLines extends StatelessWidget {
  const BillLines({Key? key, required this.board, required this.rows})
      : super(key: key);

  final QuantityBoard board;
  final List<ConcreteRow> rows;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              tr('Concrete, member by member'),
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
          ),
          // The head of the four columns.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Row(
              children: <Widget>[
                Expanded(flex: 5, child: _h(context, tr('Member'))),
                Expanded(flex: 4, child: _h(context, tr('Section'))),
                SizedBox(width: 44, child: _h(context, tr('No.'))),
                SizedBox(width: 74, child: _h(context, tr('Volume m³'), end: true)),
              ],
            ),
          ),
          Divider(height: 1, color: t.border),
          for (final ConcretePart part in board.concrete.parts) ...<Widget>[
            if (part.volumeM3 != null)
              _row(
                context,
                name: part.label,
                section: '',
                count: '',
                volume: part.volumeM3!.toStringAsFixed(3),
                strong: true,
              ),
            for (final ConcreteRow r in rows.where((ConcreteRow r) => r.partId == part.id))
              _row(
                context,
                name: r.member,
                section: r.section,
                count: '${r.count}',
                volume: r.volumeM3.toStringAsFixed(3),
              ),
            if (part.volumeM3 == null)
              _row(
                context,
                name: part.label,
                section: '',
                count: '',
                volume: '—',
                note: part.missing == null ? null : tr(part.missing!),
                strong: true,
              ),
          ],
          Divider(height: 1, color: t.border),
          _row(
            context,
            name: tr('Concrete, total'),
            section: '',
            count: '',
            volume: board.concreteM3.toStringAsFixed(3),
            strong: true,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _h(BuildContext context, String text, {bool end = false}) => Text(
    text,
    textAlign: end ? TextAlign.end : TextAlign.start,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: ts(
      context,
      size: 10.5,
      weight: FontWeight.w700,
      color: context.tokens.muted,
    ),
  );

  Widget _row(
    BuildContext context, {
    required String name,
    required String section,
    required String count,
    required String volume,
    String? note,
    bool strong = false,
  }) {
    final AppTokens t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                flex: 5,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(
                    context,
                    size: 11.5,
                    weight: strong ? FontWeight.w700 : FontWeight.w500,
                    color: t.text,
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: Text(
                  section,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 11, color: t.muted),
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  count,
                  style: ts(context, size: 11, color: t.muted),
                ),
              ),
              SizedBox(
                width: 74,
                child: Text(
                  volume,
                  textAlign: TextAlign.end,
                  style: ts(
                    context,
                    size: 11.5,
                    weight: strong ? FontWeight.w700 : FontWeight.w500,
                    color: t.text,
                  ),
                ),
              ),
            ],
          ),
          if (note != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              note,
              style: ts(context, size: 10.5, color: t.warn, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}
