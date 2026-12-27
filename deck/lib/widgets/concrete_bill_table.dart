// The bill's concrete table, member by member, with the steel lines that put the
// sheet's own measure beside the execution one.
//
// The screen mounts this; it computes nothing. Every number here comes from the
// engine - the parts from `ConcreteQuantities`, the rows from `concrete_rows.dart`,
// the steel lines from the board - so the picture and the printed bill cannot
// disagree.
import 'package:flutter/material.dart';

import '../engine/design/quantities/concrete_quantities.dart';
import '../engine/design/quantities/concrete_rows.dart';
import '../engine/design/quantities/quantity_board.dart';
import '../engine/input/text/l10n.dart';

class ConcreteBillTable extends StatelessWidget {
  const ConcreteBillTable({
    super.key,
    required this.board,
    required this.rows,
    this.fontFamily,
    this.width = 880,
  });

  final QuantityBoard board;
  final List<ConcreteRow> rows;
  final String? fontFamily;
  final double width;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontFamily: fontFamily,
      fontSize: 13,
      color: Colors.black,
      height: 1.35,
    );
    final head = base.copyWith(fontWeight: FontWeight.bold, fontSize: 13.5);
    final bold = base.copyWith(fontWeight: FontWeight.bold);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        width: width,
        color: Colors.white,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // What this table does and does not claim, before any number in it
            // is read. A man who reads "checked" as "the design is right" builds
            // on a choice nobody verified here.
            Text(
              tr('The weights are verified arithmetically: each is a count, a '
                  'cut length and a weight per metre, re-added by hand.'),
              style: base.copyWith(fontSize: 11.5, color: const Color(0xFF555555)),
            ),
            Text(
              tr('The choice of sections and bars is not verified here - that '
                  'is design, and it is verified in the checks.'),
              style: base.copyWith(fontSize: 11.5, color: const Color(0xFF555555)),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Concrete, member by member'),
              style: head.copyWith(fontSize: 17),
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 10),
            _headRow(head),
            const Divider(height: 1, color: Colors.black),
            for (final part in board.concrete.parts) ..._part(base, bold, part),
            // The two measures of the same concrete, under the table they are
            // measures of: the sheet's way and the calculation, with the whole
            // difference named under them.
            for (final line in board.sectionById('concrete')!.comparisons)
              _row(
                base.copyWith(color: const Color(0xFF444444)),
                [
                  line.label,
                  '',
                  '',
                  '',
                  '',
                  line.amount == null ? '—' : line.amount!.toStringAsFixed(3),
                ],
              ),
            const SizedBox(height: 18),
            Text(
              tr("Steel, with the sheet's own measure"),
              style: head.copyWith(fontSize: 17),
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 10),
            _steelHead(head),
            const Divider(height: 1, color: Colors.black),
            for (final line in board.sectionById('steel')!.lines)
              _steelRow(base, bold, line),
            // The same rows added up by family: what each element's own
            // schedule comes to, so the bar schedule's total can be found in
            // the bill. Not added to the total - the items above already are
            // it - and the header says so.
            const SizedBox(height: 10),
            Text(tr('Steel, family by family'), style: bold),
            _familyHead(head),
            for (final f in board.steel.byElement)
              _row(base, [
                tr(f.element),
                '',
                '',
                '',
                '',
                f.totalKg.toStringAsFixed(1),
              ]),
            ..._notes(base, board),
            ..._comparisonNotes(base, board),
            ..._inventory(base, board),
            ..._approximations(base, board),
          ],
        ),
      ),
    );
  }

  List<Widget> _part(TextStyle base, TextStyle bold, ConcretePart part) {
    final mine = rows.where((r) => r.partId == part.id).toList();
    return [
      if (mine.isEmpty)
        _row(base, [
          part.label,
          '',
          '',
          '',
          '',
          part.volumeM3 == null ? '—' : part.volumeM3!.toStringAsFixed(3),
        ], bold: true)
      else ...[
        _row(bold, [
          part.label,
          '',
          '',
          '',
          '',
          part.volumeM3 == null ? '—' : part.volumeM3!.toStringAsFixed(3),
        ]),
        for (final r in mine)
          _row(base, [
            '',
            r.member,
            r.section,
            r.lengthM != null
                ? '${r.lengthM!.toStringAsFixed(2)} m'
                : (r.areaM2 != null
                      ? '${r.areaM2!.toStringAsFixed(2)} m2'
                      : ''),
            '×${r.count}',
            r.volumeM3.toStringAsFixed(3),
          ]),
      ],
    ];
  }

  Widget _steelRow(TextStyle base, TextStyle bold, QuantityLine line) {
    final style = line.isTotal ? bold : (line.isComparison ? base.copyWith(color: const Color(0xFF444444)) : base);
    return _row(style, [
      line.label,
      '',
      '',
      '',
      '',
      line.amount == null ? '—' : line.amount!.toStringAsFixed(1),
    ]);
  }

  /// The numbers in this table that are coefficients rather than measurements,
  /// in one place, so they are read before the bill is priced.
  List<Widget> _approximations(TextStyle base, QuantityBoard board) {
    final style = base.copyWith(fontSize: 12, color: const Color(0xFF333333));
    return [
      const SizedBox(height: 12),
      Text(
        tr('Numbers that are allowances, not measurements'),
        style: style.copyWith(fontWeight: FontWeight.bold),
      ),
      for (final a in board.approximations)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text('• $a', style: style),
        ),
    ];
  }

  /// What the building has and what the model has of it, under the table: the
  /// counted, the short, and the ones the model cannot represent at all. The
  /// last group is the reason the total cannot be read as complete.
  List<Widget> _inventory(TextStyle base, QuantityBoard board) {
    final style = base.copyWith(fontSize: 12, color: const Color(0xFF333333));
    final head = style.copyWith(fontWeight: FontWeight.bold);
    final inv = board.inventory;
    return [
      const SizedBox(height: 12),
      Text(inv.summary, style: head),
      for (final e in inv.short)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text('• ${tr('short')}: ${e.label} — ${e.reason ?? ''}', style: style),
        ),
      for (final e in inv.notRepresented)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            '• ${tr('not represented in the model')}: ${e.label}',
            style: style,
          ),
        ),
    ];
  }

  /// The sentences the comparison lines carry, under the table: the split of a
  /// difference is read as prose, not as a column of numbers.
  List<Widget> _comparisonNotes(TextStyle base, QuantityBoard board) {
    final style = base.copyWith(fontSize: 12, color: const Color(0xFF333333));
    return [
      for (final line in <QuantityLine>[
        ...board.sectionById('concrete')!.comparisons,
        ...board.sectionById('steel')!.comparisons,
      ])
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('• ${line.label}: ${line.source}', style: style),
        ),
    ];
  }

  /// Why a line has no number, under the table and not inside its cell: a
  /// sentence in a column of numbers reads as a number, and it breaks the row.
  List<Widget> _notes(TextStyle base, QuantityBoard board) {
    final style = base.copyWith(fontSize: 12, color: const Color(0xFF333333));
    final out = <Widget>[];
    for (final line in board.sectionById('steel')!.lines) {
      final why = line.missing;
      if (why == null) continue;
      out.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('• ${line.label}: $why', style: style),
        ),
      );
    }
    for (final part in board.concrete.parts) {
      final why = part.missing;
      if (why == null) continue;
      out.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('• ${part.label}: $why', style: style),
        ),
      );
    }
    return out;
  }

  Widget _headRow(TextStyle style) => _row(style, [
    tr('Item'),
    tr('Member'),
    tr('Section'),
    tr('Length / area'),
    tr('Count'),
    tr('Volume m3'),
  ]);

  Widget _familyHead(TextStyle style) => _row(style, [
    tr('Element'),
    '',
    '',
    '',
    '',
    tr('Weight kg'),
  ]);

  Widget _steelHead(TextStyle style) => _row(style, [
    tr('Item'),
    '',
    '',
    '',
    '',
    tr('Weight kg'),
  ]);

  Widget _row(TextStyle style, List<String> cells, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 22, child: Text(cells[0], style: style)),
        Expanded(flex: 34, child: Text(cells[1], style: style)),
        // A section and a volume are Latin digits and a multiplication sign:
        // left to right, or the reader gets "mm 450 x 2 x 2".
        Expanded(
          flex: 14,
          child: Text(cells[2], style: style, textDirection: TextDirection.ltr),
        ),
        Expanded(
          flex: 12,
          child: Text(cells[3], style: style, textDirection: TextDirection.ltr),
        ),
        Expanded(
          flex: 6,
          child: Text(cells[4], style: style, textDirection: TextDirection.ltr),
        ),
        Expanded(
          flex: 12,
          child: Text(
            cells[5],
            style: style,
            textAlign: TextAlign.left,
            textDirection: TextDirection.ltr,
          ),
        ),
      ],
    ),
  );
}
