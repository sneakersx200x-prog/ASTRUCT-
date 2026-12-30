// The concrete, as lists that open: a group per member kind, its members under
// it, and one member's page.
//
// The bill used to be one long table - 12 columns, 20 beam spans, 12 footings,
// 6 slabs - and a reader looking for C7 scrolled a screen and a half to find a
// row that said `450 × 450`. The three levels here are the three questions: how
// much of each kind, which member, and what is that member made of.
import 'package:flutter/material.dart';

import '../data/models.dart' show fmtNum;
import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/quantities/concrete_quantities.dart';
import '../engine/design/quantities/concrete_rows.dart';
import '../engine/design/quantities/quantity_board.dart';
import '../engine/design/schedule/schedule_engine.dart';
import '../engine/design/slab/slab_schedule.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'member_checks.dart';

/// One field of a member's page: a label, the figure, and - when the figure is
/// a dash - why.
class MemberField {
  const MemberField(this.label, this.value, {this.note});

  final String label;
  final String value;
  final String? note;
}

/// A block of a member's page: the figures, and - under its own heading - the
/// checks its design was judged on.
class MemberGroup {
  const MemberGroup({this.title, required this.fields});

  final String? title;
  final List<MemberField> fields;
}

class ConcreteMembersList extends StatefulWidget {
  const ConcreteMembersList({
    super.key,
    required this.board,
    required this.rows,
    this.columns,
    this.footings,
    this.schedule,
    this.title,
  });

  final QuantityBoard board;
  final List<ConcreteRow> rows;
  final ColumnsDesign? columns;
  final FootingsDesign? footings;

  /// The bar schedule, for the members it designs: a beam line's bars and
  /// anchorage, and a panel's four marks.
  final BarSchedule? schedule;
  final String? title;

  @override
  State<ConcreteMembersList> createState() => _ConcreteMembersListState();
}

/// The order the list reads in: the order he named the kinds in - columns,
/// beams, footings - and after them the kinds he did not name, in the engine's
/// own order. Nothing is added or dropped by this; it is the reading order.
const List<String> _order = <String>[
  'columns',
  'beams',
  'footings_rc',
  'footings_lean',
  'slabs',
  'tie_beams',
  'pile_cap',
];

class _ConcreteMembersListState extends State<ConcreteMembersList> {
  List<ConcretePart> _ordered(List<ConcretePart> parts) {
    final List<ConcretePart> out = List<ConcretePart>.of(parts);
    int rank(ConcretePart p) {
      final int i = _order.indexOf(p.id);
      return i < 0 ? _order.length : i;
    }
    out.sort((ConcretePart a, ConcretePart b) => rank(a).compareTo(rank(b)));
    return out;
  }

  /// The parts the reader has opened. Closed by default: the page is a table of
  /// contents until he asks for one kind.
  final Set<String> _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<ConcretePart> parts = _ordered(widget.board.concrete.parts);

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
              widget.title ?? tr('Concrete sections'),
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
          ),
          for (int i = 0; i < parts.length; i++)
            _group(context, parts[i], last: i == parts.length - 1),
          if (_totalLine != null) _total(context, _totalLine!),
        ],
      ),
    );
  }

  /// The section's own total line: the parts above it, added. The steel had one
  /// and the concrete did not, so the reader added five figures himself.
  QuantityLine? get _totalLine => widget.board.sectionById('concrete')?.totalLine;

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
            total.amount == null
                ? '—'
                : '${fmtNum(total.amount!, 2)} ${unitOf('m3')}',
            textDirection: TextDirection.ltr,
            style: ts(context, size: 12.5, weight: FontWeight.w700, tnum: true),
          ),
          // The reason the dash is a dash, printed with it.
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

  Widget _group(BuildContext context, ConcretePart part, {required bool last}) {
    final AppTokens t = context.tokens;
    final List<ConcreteRow> mine =
        widget.rows.where((ConcreteRow r) => r.partId == part.id).toList();
    final bool open = _open.contains(part.id);
    final String count = mine.isEmpty ? '' : ' (${mine.length})';
    final String figure =
        part.volumeM3 == null ? '—' : '${part.volumeM3!.toStringAsFixed(3)} m³';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InkWell(
          key: ValueKey<String>('concrete-group-${part.id}'),
          onTap: mine.isEmpty ? null : () => setState(() {
                if (open) {
                  _open.remove(part.id);
                } else {
                  _open.add(part.id);
                }
              }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(
              children: <Widget>[
                if (mine.isNotEmpty)
                  Icon(
                    open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    size: 18,
                    color: t.muted,
                  )
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${part.label}$count',
                        style: ts(context, size: 12.5, weight: FontWeight.w600),
                      ),
                      // A kind with no figure says why on its own row.
                      if (part.volumeM3 == null && (part.missing ?? '').isNotEmpty)
                        Text(
                          tr(part.missing!),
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
          for (final ConcreteRow r in mine)
            KeyedSubtree(
              key: ValueKey<String>('concrete-member-${part.id}-${r.id}'),
              child: _member(context, r),
            ),
        if (!last) Divider(height: 1, color: t.border),
      ],
    );
  }

  Widget _member(BuildContext context, ConcreteRow r) {
    final AppTokens t = context.tokens;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext c) => MemberDetailsPage(
            title: _shortName(r),
            groups: _groups(r),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(46, 7, 12, 7),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _shortName(r),
                style: ts(context, size: 12, color: t.text),
              ),
            ),
            const SizedBox(width: 8),
            // The member's own figure, so a reader finds the one he is looking
            // for without opening all of them.
            Text(
              // A member nothing was counted for prints a dash, not a zero:
              // the row is here to say what is missing, and 0.000 m3 says the
              // member was measured and came to nothing.
              r.volumeM3 == null ? '—' : '${r.volumeM3!.toStringAsFixed(3)} m³',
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

  /// The member's own name: the code the drawing and the sheet use - C1, X1
  /// span 2, S4 - and not the sentence the row carries. The sentence is on the
  /// member's page, where there is room for it.
  String _shortName(ConcreteRow r) {
    final String id = r.id;
    if (id.startsWith('column_')) return id.substring('column_'.length);
    if (id.startsWith('footing_')) {
      final String rest = id.substring('footing_'.length);
      if (rest.endsWith('_lean')) {
        return '${tr('Blinding under')} ${rest.substring(0, rest.length - 5)}';
      }
      return rest;
    }
    if (id.startsWith('beam_')) {
      final String rest = id.substring('beam_'.length);
      final int cut = rest.lastIndexOf('_');
      if (cut > 0) {
        return '${rest.substring(0, cut)} · ${tr('span')} ${rest.substring(cut + 1)}';
      }
      return rest;
    }
    if (id.startsWith('slab_')) return id.substring('slab_'.length);
    return r.member;
  }

  /// The member's page: what the row carried, then the checks its own design
  /// holds. A figure the engine does not keep per member is a dash with the
  /// reason, never a share of a total divided out.
  List<MemberGroup> _groups(ConcreteRow r) {
    final List<MemberGroup> out = <MemberGroup>[
      MemberGroup(fields: _fields(r)),
    ];
    final List<MemberField> checks = _checks(r);
    if (checks.isNotEmpty) {
      out.add(MemberGroup(title: tr('Checks'), fields: checks));
    }
    return out;
  }

  /// The member's own checks, or the sentence that says why there are none.
  List<MemberField> _checks(ConcreteRow r) {
    final ColumnsDesign? columns = widget.columns;
    if (r.id.startsWith('column_') && columns != null) {
      final String code = r.id.substring('column_'.length);
      for (final ColumnGroupResult g in columns.groups) {
        if (g.code == code) return columnChecks(g);
      }
    }
    final FootingsDesign? footings = widget.footings;
    if (r.id.startsWith('footing_') && footings != null) {
      final String rest = r.id.substring('footing_'.length);
      if (rest.endsWith('_lean')) {
        return <MemberField>[
          MemberField(
            tr('Checks'),
            '—',
            note: tr('no check is stored for a blinding footing: it is plain '
                'concrete under the pad, and its thickness comes from the '
                'Footings page'),
          ),
        ];
      }
      for (final FootingResult f in footings.results) {
        if (f.code == rest) return footingChecks(f);
      }
    }
    final BarSchedule? schedule = widget.schedule;
    if (schedule != null) {
      if (r.id.startsWith('beam_')) {
        final String mark = r.id.substring('beam_'.length).split('_').first;
        for (final ScheduleRow row in schedule.rows) {
          if (row.mark == mark) return beamChecks(row);
        }
      }
      if (r.id.startsWith('slab_')) {
        final String panel = r.id.substring('slab_'.length);
        final List<MemberField> marks = slabChecks(schedule.slabMarks, panel);
        if (marks.isNotEmpty) {
          return <MemberField>[
            ...marks,
            MemberField(tr('Note'), tr('the slab marks are one floor')),
          ];
        }
      }
    }
    return const <MemberField>[];
  }

  List<MemberField> _fields(ConcreteRow r) {
    final List<MemberField> out = <MemberField>[
      MemberField(tr('Member'), r.member),
      MemberField(tr('Section'), r.section),
      if (r.lengthM != null)
        MemberField(tr('Length / area'), '${r.lengthM!.toStringAsFixed(2)} m'),
      if (r.areaM2 != null)
        MemberField(tr('Length / area'), '${r.areaM2!.toStringAsFixed(2)} m²'),
      MemberField(tr('Count'), '×${r.count}'),
      // The section the volume was measured on, when it is not the section on
      // the drawing: a beam's volume is its width by its depth below the slab,
      // because the slab's thickness is already counted with the slab. Without
      // this row the page invites the reader to multiply 250 x 450 by the
      // length and get half the volume.
      if (r.measuredWidthM != null && r.measuredDepthM != null)
        MemberField(
          tr('Measured section'),
          '${fmtNum(r.measuredWidthM! * 1000)} × '
          '${fmtNum(r.measuredDepthM! * 1000)} mm',
          note: tr('the slab thickness is counted with the slab, not with the beam'),
        ),
      if (r.volumeM3 == null)
        MemberField(tr('Volume m3'), '—',
            note: r.missing ?? tr('nothing was counted for this member'))
      else
        MemberField(tr('Volume m3'), '${r.volumeM3!.toStringAsFixed(3)} m³'),
      // The row's own volume per floor, so the multiplication can be followed:
      // the volume is this number times the count, exactly as the engine
      // measured it.
      if (r.count > 1 && r.volumeM3 != null)
        MemberField(
          tr('Volume per floor'),
          '${(r.volumeM3! / r.count).toStringAsFixed(3)} m³',
        ),
      if ((r.note ?? '').isNotEmpty) MemberField(tr('Note'), r.note!),
    ];

    // The steel, when the engine keeps it for this member: the column groups
    // and the footings both carry their own weight.
    final ColumnsDesign? columns = widget.columns;
    if (r.id.startsWith('column_') && columns != null) {
      final String code = r.id.substring('column_'.length);
      for (final ColumnGroupResult g in columns.groups) {
        if (g.code == code) {
          out.add(MemberField(tr('Steel'), '${g.steelKg.toStringAsFixed(1)} kg'));
        }
      }
    }
    final FootingsDesign? footings = widget.footings;
    if (r.id.startsWith('footing_') && footings != null) {
      final String rest = r.id.substring('footing_'.length);
      final bool lean = rest.endsWith('_lean');
      final String code = lean ? rest.substring(0, rest.length - '_lean'.length) : rest;
      for (final FootingResult f in footings.results) {
        if (f.code != code) continue;
        if (!lean) {
          out.add(MemberField(tr('Steel'), '${f.kgTotal.toStringAsFixed(1)} kg'));
          out.add(MemberField(
            tr('Bars'),
            '${f.barsB} · ${f.barsL}',
            note: tr('the first along B, the second along L'),
          ));
          out.add(MemberField(tr('Excavation'), '${f.excavationM3.toStringAsFixed(3)} m³'));
          out.add(MemberField(tr('Formwork'), '${f.formworkM2.toStringAsFixed(2)} m²'));
          out.add(MemberField(tr('Blinding under'), '${f.leanM3.toStringAsFixed(3)} m³'));
        }
      }
    }
    // The schedule's own numbers for a member it designs: a beam line's steel
    // for one storey, and a panel's four marks added.
    final BarSchedule? schedule = widget.schedule;
    if (!out.any((MemberField f) => f.label == tr('Steel')) && schedule != null) {
      if (r.id.startsWith('beam_')) {
        final String mark = r.id.substring('beam_'.length).split('_').first;
        for (final ScheduleRow row in schedule.rows) {
          if (row.mark != mark) continue;
          out.add(MemberField(
            tr('Steel'),
            '${fmtNum(row.steelKg, 1)} kg',
            note: tr('the bar schedule weighs the beam line for one storey'),
          ));
          break;
        }
      }
      if (r.id.startsWith('slab_')) {
        final String panel = r.id.substring('slab_'.length);
        double kg = 0;
        bool any = false;
        for (final SlabMark m in schedule.slabMarks) {
          if (m.panel != panel) continue;
          final SlabScheduleRow row = m.row;
          if (row is SlabBarRow) {
            kg += row.weightKg;
            any = true;
          }
        }
        if (any) {
          out.add(MemberField(
            tr('Steel'),
            '${fmtNum(kg, 1)} kg',
            note: tr('the slab marks are one floor'),
          ));
        }
      }
    }
    if (!out.any((MemberField f) => f.label == tr('Steel'))) {
      out.add(MemberField(
        tr('Steel'),
        '—',
        note: tr('the schedule weighs its rows, not each member: this member\'s steel is inside the line for its kind'),
      ));
    }
    return out;
  }
}

/// One member, on its own page.
class MemberDetailsPage extends StatelessWidget {
  const MemberDetailsPage({super.key, required this.title, required this.groups});

  final String title;
  final List<MemberGroup> groups;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.surface,
        elevation: 0,
        title: Text(title, style: ts(context, size: 15, weight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          for (int g = 0; g < groups.length; g++) ...<Widget>[
            if (groups[g].title != null)
              Padding(
                padding: EdgeInsets.fromLTRB(4, g == 0 ? 0 : 6, 4, 6),
                child: Text(
                  groups[g].title!,
                  style: ts(context, size: 12, weight: FontWeight.w700, color: t.muted),
                ),
              ),
            Container(
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: t.border),
              ),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < groups[g].fields.length; i++)
                    _row(context, groups[g].fields[i],
                        last: i == groups[g].fields.length - 1),
                ],
              ),
            ),
            if (g != groups.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, MemberField f, {required bool last}) {
    final AppTokens t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 140,
            child: Text(f.label, style: ts(context, size: 12, color: t.muted)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  f.value,
                  textDirection: TextDirection.ltr,
                  style: ts(context, size: 13, weight: FontWeight.w600, tnum: true),
                ),
                if ((f.note ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      f.note!,
                      style: ts(context, size: 11, color: t.faint, height: 1.35),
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
