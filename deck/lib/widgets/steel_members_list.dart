// The steel, in the same three levels as the concrete: a kind, its members, a
// member's page.
//
// The steel used to be a block of rows under the concrete table - six lines of
// weights and one sentence each - and the members behind them (twelve footings,
// twelve column groups) were nowhere on the page. Here a kind opens onto the
// members whose weight the engine keeps one by one, and a kind the engine
// weighs as a whole says so on its own page instead of pretending to a split it
// does not have.
import 'package:flutter/material.dart';

import '../data/models.dart' show fmtNum;
import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/quantities/quantity_board.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'concrete_members_list.dart'
    show MemberDetailsPage, MemberField, MemberGroup;
import 'member_checks.dart';

/// One member of a steel line: the code the drawing uses, its own weight, and
/// what its page carries.
class _SteelMember {
  const _SteelMember({
    required this.id,
    required this.name,
    required this.kg,
    required this.groups,
  });

  final String id;
  final String name;
  final double kg;
  final List<MemberGroup> groups;
}

class SteelMembersList extends StatefulWidget {
  const SteelMembersList({
    super.key,
    required this.board,
    this.columns,
    this.footings,
    this.reasonShownAbove = const <String>{},
    this.title,
  });

  final QuantityBoard board;
  final ColumnsDesign? columns;
  final FootingsDesign? footings;

  /// The kinds whose reason the concrete section above this one already prints,
  /// by their concrete part id. A reader who has just been told why there is no
  /// tie beam does not need the same sentence again six lines lower.
  final Set<String> reasonShownAbove;
  final String? title;

  @override
  State<SteelMembersList> createState() => _SteelMembersListState();
}

/// The same order the concrete reads in: columns, beams, footings, then the
/// kinds he did not name.
const List<String> _order = <String>[
  'steel_columns',
  'steel_beams',
  'steel_footings',
  'steel_slabs',
  'steel_tie_beams',
  'steel_pile_cap',
];

class _SteelMembersListState extends State<SteelMembersList> {
  List<QuantityLine> _ordered(List<QuantityLine> parts) {
    final List<QuantityLine> out = List<QuantityLine>.of(parts);
    int rank(QuantityLine l) {
      final int i = _order.indexOf(l.id);
      return i < 0 ? _order.length : i;
    }
    out.sort((QuantityLine a, QuantityLine b) => rank(a).compareTo(rank(b)));
    return out;
  }

  final Set<String> _open = <String>{};

  QuantitySection get _section => widget.board.sectionById('steel')!;

  /// The concrete part a steel line belongs to: the same member, weighed once
  /// in cubic metres and once in kilograms.
  static String _concreteId(String steelId) => switch (steelId) {
        'steel_footings' => 'footings_rc',
        'steel_columns' => 'columns',
        'steel_beams' => 'beams',
        'steel_slabs' => 'slabs',
        'steel_tie_beams' => 'tie_beams',
        'steel_pile_cap' => 'pile_cap',
        _ => steelId,
      };

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<QuantityLine> parts = _ordered(_section.parts);
    final QuantityLine? total = _section.totalLine;
    final List<String> shared = <String>[
      for (final QuantityLine l in parts)
        if (l.amount == null &&
            widget.reasonShownAbove.contains(_concreteId(l.id)))
          l.label,
    ];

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
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              widget.title ?? tr('Steel sections'),
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
          ),
          for (int i = 0; i < parts.length; i++)
            _group(context, parts[i], last: i == parts.length - 1),
          if (shared.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
              child: Text(
                trf('the same reason as under the concrete sections: {0}',
                    <String>[shared.join(' · ')]),
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
          if (total != null) _total(context, total),
        ],
      ),
    );
  }

  /// The members whose weight the engine keeps apart under this line. Footings
  /// and columns carry their own kilograms; the beams and the slabs are weighed
  /// once for the whole storey, so they have none and the list says so.
  List<_SteelMember> _membersOf(QuantityLine line) {
    final ColumnsDesign? columns = widget.columns;
    final FootingsDesign? footings = widget.footings;
    if (line.id == 'steel_footings' && footings != null) {
      return <_SteelMember>[
        for (final FootingResult f in footings.results)
          _SteelMember(
            id: 'footing_${f.code}',
            name: f.code,
            kg: f.kgTotal,
            groups: <MemberGroup>[
              MemberGroup(fields: <MemberField>[
              MemberField(tr('Member'), '${tr('Footing')} ${f.code}'),
              MemberField(tr('Steel'), '${f.kgTotal.toStringAsFixed(1)} kg'),
              MemberField(
                tr('Footing size'),
                '${fmtNum(f.sizeBM, 2)} × ${fmtNum(f.sizeLM, 2)} m',
              ),
              MemberField(tr('Thickness'), '${fmtNum(f.thicknessMm)} mm'),
              MemberField(
                tr('Bars'),
                '${f.barsB} · ${f.barsL}',
                note: tr('the first along B, the second along L'),
              ),
                MemberField(tr('Source'), tr('the Footings page: bars, dowels and mesh')),
              ]),
              MemberGroup(title: tr('Checks'), fields: footingChecks(f)),
            ],
          ),
      ];
    }
    if (line.id == 'steel_columns' && columns != null) {
      return <_SteelMember>[
        for (final ColumnGroupResult g in columns.groups)
          _SteelMember(
            id: 'column_${g.code}',
            name: g.code,
            kg: g.steelKg,
            groups: <MemberGroup>[
              MemberGroup(fields: <MemberField>[
              MemberField(tr('Member'), '${tr('Column')} ${g.code}'),
              MemberField(tr('Steel'), '${g.steelKg.toStringAsFixed(1)} kg'),
              MemberField(tr('Section'), '${fmtNum(g.bMm)} × ${fmtNum(g.hMm)} mm'),
              MemberField(tr('Height'), '${g.groupHeightM.toStringAsFixed(2)} m'),
                MemberField(tr('Source'), tr('the Column page: main steel and stirrups')),
                MemberField(
                  tr('Note'),
                  trf('{0} kg of it is the main bars and {1} kg the stirrups',
                      <String>[
                        g.mainSteelKg.toStringAsFixed(1),
                        g.stirrupSteelKg.toStringAsFixed(1),
                      ]),
                ),
              ]),
              MemberGroup(title: tr('Checks'), fields: columnChecks(g)),
            ],
          ),
      ];
    }
    return const <_SteelMember>[];
  }

  Widget _group(BuildContext context, QuantityLine line, {required bool last}) {
    final AppTokens t = context.tokens;
    final List<_SteelMember> mine = _membersOf(line);
    final bool open = _open.contains(line.id);
    final String count = mine.isEmpty ? '' : ' (${mine.length})';
    final String figure =
        line.amount == null ? '—' : '${fmtNum(line.amount!, 1)} kg';

    void openPage() {
      final List<MemberField> fields = <MemberField>[
        MemberField(tr('Member'), line.label),
        MemberField(
          tr('Steel'),
          line.amount == null ? '—' : '${fmtNum(line.amount!, 1)} kg',
          note: line.amount == null
              ? (line.missing == null ? null : tr(line.missing!))
              : tr('this kind is weighed once: the design keeps no split per member'),
        ),
      ];
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext c) =>
              MemberDetailsPage(title: line.label, groups: <MemberGroup>[
                MemberGroup(fields: fields),
              ]),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InkWell(
          key: ValueKey<String>('steel-group-${line.id}'),
          onTap: mine.isEmpty
              ? openPage
              : () => setState(() {
                    if (open) {
                      _open.remove(line.id);
                    } else {
                      _open.add(line.id);
                    }
                  }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(
              children: <Widget>[
                Icon(
                  mine.isEmpty
                      ? Icons.chevron_left
                      : (open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down),
                  size: mine.isEmpty ? 16 : 18,
                  color: t.muted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${line.label}$count',
                        style: ts(context, size: 12.5, weight: FontWeight.w600),
                      ),
                      // A kind with no figure says why on its own row - unless
                      // the section above already said it for this member.
                      if (line.amount == null &&
                          (line.missing ?? '').isNotEmpty &&
                          !widget.reasonShownAbove.contains(_concreteId(line.id)))
                        Text(
                          tr(line.missing!),
                          style: ts(context, size: 10.5, color: t.faint),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  figure,
                  textDirection: TextDirection.ltr,
                  style: ts(context, size: 12.5, weight: FontWeight.w600, tnum: true),
                ),
              ],
            ),
          ),
        ),
        if (open)
          for (final _SteelMember m in mine)
            KeyedSubtree(
              key: ValueKey<String>('steel-member-${line.id}-${m.id}'),
              child: _member(context, m),
            ),
        if (!last) Divider(height: 1, color: t.border),
      ],
    );
  }

  Widget _member(BuildContext context, _SteelMember m) {
    final AppTokens t = context.tokens;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext c) =>
              MemberDetailsPage(title: m.name, groups: m.groups),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(46, 7, 12, 7),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(m.name, style: ts(context, size: 12, color: t.text)),
            ),
            const SizedBox(width: 8),
            Text(
              '${fmtNum(m.kg, 1)} kg',
              textDirection: TextDirection.ltr,
              style: ts(context, size: 11.5, color: t.muted, tnum: true),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_left, size: 16, color: t.faint),
          ],
        ),
      ),
    );
  }

  Widget _total(BuildContext context, QuantityLine total) {
    final AppTokens t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              total.label,
              style: ts(context, size: 12.5, weight: FontWeight.w700),
            ),
          ),
          Text(
            total.amount == null ? '—' : '${fmtNum(total.amount!, 1)} kg',
            textDirection: TextDirection.ltr,
            style: ts(context, size: 12.5, weight: FontWeight.w700, tnum: true),
          ),
          // A dash with no sentence under it does not say whether the steel was
          // never weighed or the page lost it. The line carries its own reason
          // and it is printed with it, not behind a tap.
          if (total.amount == null && (total.missing ?? '').isNotEmpty)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  tr(total.missing!),
                  style: ts(context, size: 10.5, color: t.warn, height: 1.3),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
