import '../../engine/design/model/member_keys.dart';
import 'package:flutter/material.dart';

import 'package:astruct/l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/quantities/concrete_quantities.dart';
import '../../engine/design/quantities/concrete_rows.dart';
import '../../engine/design/quantities/quantity_board.dart';
import '../../engine/design/column/column_engine.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/schedule/schedule_engine.dart';
import '../../widgets/concrete_members_list.dart';
import '../../widgets/no_project_door.dart';
import '../../widgets/pressable.dart';
import '../../widgets/steel_members_list.dart';
import '../../painters/donut_painter.dart';
import '../../painters/elevation_painter.dart';
import '../../plan_editor/plan_canvas.dart';
import '../../plan_editor/plan_source.dart';
import '../../engine/results/bill_blockers.dart';
import 'results_data.dart';

/// The results board: the six quantity cards, then the ten families, then the
/// concrete member by member, then the structural plan.
///
/// It is a page of its own (`'boq'` in `screenFor`), not the dashboard: the
/// dashboard is the app's screen list, and a page that opens from a nav row
/// has to be the row's own page.
///
/// Every figure on this page comes from the open project's own engines - the
/// bill of quantities and the material takeoff - and a figure that did not
/// answer prints «مش محسوب» with the input it is waiting for. The page used to
/// print `Sample` numbers under a project name nobody had opened; a reader
/// could not tell his building from the demo's, which is why the page reads
/// nothing that is not his.
/// The sheet is white in both themes, so the drawing on it is drawn with the
/// paper's ink and not the app's: on the dark theme `t.text` is white, and the
/// plan's columns and the elevation's slabs and footings were white lines on a
/// white sheet - drawn, placed, and gone. Everything inside this subtree reads
/// the light tokens, because that is what a sheet of paper is.
Widget _paper(Widget child, {required bool isAr}) => Theme(
      data: AppTheme.build(Brightness.light, isAr: isAr, webFonts: false),
      child: child,
    );

class QuantitiesScreen extends StatefulWidget {
  const QuantitiesScreen({Key? key}) : super(key: key);

  @override
  State<QuantitiesScreen> createState() => _QuantitiesScreenState();
}

class _QuantitiesScreenState extends State<QuantitiesScreen> {
  ResultsData? _data;
  int? _key;

  /// The page's numbers, read once per set of values.
  ///
  /// The column design solves every beam line and the footings design runs the
  /// whole chain, so a rebuild - a theme, a language, a scroll - must not pay
  /// them again. A value written into the project bumps `valueRevision`, and
  /// that is the key: the page follows an input the moment it changes.
  ResultsData _dataFor(AppState app) {
    // The project's own write stamp is part of the key: a screen that writes a
    // value and forgets to notify still cannot leave this page showing a design
    // of the project as it was. The notifier says when to look; the stamp says
    // whether anything changed.
    final int key = Object.hash(
      app.revision.value,
      app.valueRevision.value,
      app.project?.writeCount ?? 0,
    );
    if (_data == null || _key != key) {
      _data = ResultsData.read(app);
      _key = key;
    }
    return _data!;
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return ValueListenableBuilder<int>(
      valueListenable: app.valueRevision,
      builder: (BuildContext context, int _, Widget? __) {
        final ResultsData data = _dataFor(app);
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double w = box.maxWidth;
            final double padH = w >= 1100 ? 28 : (w >= 640 ? 20 : 16);
            final double inner = w - padH * 2;
            final int cols = inner >= 1100 ? 6 : (inner >= 860 ? 3 : (inner >= 600 ? 3 : 2));
            final double gap = inner < 640 ? 12 : 18;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(padH, inner < 640 ? 16 : 22, padH, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _Head(data: data, narrow: inner < 640),
                  SizedBox(height: gap),
                  // The order of the page, block by block: the six cards, the
                  // chart, the two family tables, the drawings, and the bill
                  // last. The chart sits under the cards because it is the
                  // cards' own split drawn; the bill waits under the drawings
                  // because it is the longest table on the page. Only the
                  // order moves here - every block reads the same board.
                  _CardGrid(
                    key: const ValueKey<String>('results-cards'),
                    cards: data.cards,
                    cols: cols,
                    gap: gap,
                  ),
                  SizedBox(height: gap),
                  _ChartSection(
                    key: const ValueKey<String>('results-chart'),
                    board: data.board,
                    inner: inner,
                  ),
                  SizedBox(height: gap),
                  _FamilyTable(
                    key: const ValueKey<String>('results-quantities'),
                    rows: data.quantityFamilies,
                    title: tr('Quantities'),
                    narrow: inner < 640,
                  ),
                  SizedBox(height: gap),
                  _FamilyTable(
                    key: const ValueKey<String>('results-checks'),
                    rows: data.checkFamilies,
                    title: tr('Checks'),
                    narrow: inner < 640,
                  ),
                  SizedBox(height: gap),
                  // The structural plan, drawn by the app's own plan widget from
                  // the model's geometry: the same lines, panels and column
                  // dots the numbers above are computed from.
                  _PlanSection(
                    key: const ValueKey<String>('results-plan'),
                    model: app.model,
                    inner: inner,
                    columns: data.columns,
                  ),
                  SizedBox(height: gap),
                  // The elevation the old board carried, drawn by this tree's
                  // own painter from the project's model.
                  _ElevationSection(
                    key: const ValueKey<String>('results-elevation'),
                    model: app.model,
                    inner: inner,
                  ),
                  SizedBox(height: gap),
                  _BillSection(
                    key: const ValueKey<String>('results-bill'),
                    board: data.board,
                    rows: data.rows,
                    columns: data.columns,
                    footings: data.footings,
                    schedule: data.schedule,
                    reason: data.billReason,
                    inner: inner,
                  ),
                  const SizedBox(height: 18),
                  const _Footer(),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// The page's head: the open project's name, its numbers, and what the bill
/// could and could not measure.
class _Head extends StatelessWidget {
  const _Head({Key? key, required this.data, required this.narrow}) : super(key: key);

  final ResultsData data;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;

    final Widget title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          tr('Results board'),
          style: ts(
            context,
            size: narrow ? 22 : 26,
            weight: FontWeight.w700,
            spacing: context.isAr ? 0 : -0.5,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          data.hasProject
              ? '${data.projectName}${data.subtitle == null ? '' : ' · ${data.subtitle}'}'
              : data.emptyReason ?? tr('no project is open'),
          maxLines: narrow ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: ts(context, size: 13, color: t.muted, height: 1.3),
        ),
        // The reason is the line above, in this page's words; what the page
        // never offered is the door. It goes under the title rather than in the
        // pills: a pill is a fact about the numbers, and this is the way out.
        if (!data.hasProject) ...<Widget>[
          const SizedBox(height: 10),
          const NoProjectDoor(),
        ],
      ],
    );

    final List<Widget> pills = <Widget>[
      if (data.measuredLines > 0)
        _Pill(
          icon: Icons.check_circle_outline_rounded,
          color: t.ok,
          text: _lineCount(data.measuredLines, measured: true),
        ),
      if (data.missingLines > 0)
        _pillOrGo(
          context: context,
          color: t.warn,
          icon: Icons.warning_amber_rounded,
          // The biggest cause and what it holds back, not the size of the hole:
          // a reader who is told "13 lines have no number" learns nothing he
          // can do, and a reader told the cause knows what to enter.
          text: data.blocker == null
              ? _lineCount(data.missingLines, measured: false)
              : trf('the biggest reason: {0} — it holds back {1} lines', <String>[
                  tr(data.blocker!.cause),
                  '${data.blocker!.lines}',
                ]),
          target: data.blocker == null ? null : billTargetOf(data.blocker!.cause),
        ),
    ];

    // A pill that carries a sentence needs the page's whole width: side by
    // side with the title it would wrap into a column two words wide.
    if (narrow || pills.isEmpty || data.blocker != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          title,
          if (pills.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: pills),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: title),
        const SizedBox(width: 16),
        Wrap(spacing: 8, runSpacing: 8, children: pills),
      ],
    );
  }

  /// The pill, and the door to the field it is about.
  ///
  /// The cause is printed in the reader's words already; what it never said was
  /// where to enter the number. A cause this file knows the screen of gets a
  /// chevron and a tap; one it does not gets no chevron, so the pill never
  /// promises a page that does not hold the fix.
  Widget _pillOrGo({
    required BuildContext context,
    required Color color,
    required IconData icon,
    required String text,
    required BillTarget? target,
  }) {
    final Widget pill = _Pill(icon: icon, color: color, text: text, go: target != null);
    if (target == null) return pill;
    return Pressable(
      key: const ValueKey<String>('bill-blocker-go'),
      onTap: () => context.app.setNav(target.navId),
      tooltip: tr(target.label),
      child: pill,
    );
  }
}

/// The six cards, in rows of [cols].
class _CardGrid extends StatelessWidget {
  const _CardGrid({Key? key, required this.cards, required this.cols, required this.gap})
      : super(key: key);

  final List<ResultCard> cards;
  final int cols;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < cards.length; i += cols) {
      final List<Widget> cells = <Widget>[];
      for (int j = 0; j < cols; j++) {
        if (j > 0) cells.add(SizedBox(width: gap));
        final int idx = i + j;
        cells.add(
          Expanded(
            child: idx < cards.length
                ? _QuantityCard(card: cards[idx])
                : const SizedBox.shrink(),
          ),
        );
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

/// One card: its name, its figure, and either a rate or the input it waits for.
class _QuantityCard extends StatelessWidget {
  const _QuantityCard({Key? key, required this.card}) : super(key: key);

  final ResultCard card;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Color color = _colorOf(card.id, t);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: color.op(0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color.op(0.32)),
                ),
                child: Icon(_iconOf(card.id), size: 15, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  card.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 12, weight: FontWeight.w600, color: t.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: Text(
                  card.valueText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(
                    context,
                    size: card.computed ? 24 : 15,
                    weight: FontWeight.w700,
                    height: 1.1,
                    color: card.computed ? t.text : t.warn,
                  ),
                ),
              ),
              if (card.computed && card.unit.isNotEmpty) ...<Widget>[
                const SizedBox(width: 4),
                Text(card.unit, style: ts(context, size: 12, color: t.muted)),
              ],
            ],
          ),
          if (card.computed && card.incomplete) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              card.markText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(context, size: 11, weight: FontWeight.w600, color: t.warn),
            ),
          ],
          if (card.computed && card.note != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              card.note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ts(context, size: 11, color: t.muted, height: 1.3),
            ),
          ],
          if (!card.computed) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              card.missing ?? '',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: ts(context, size: 10.5, color: t.faint, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}

/// The concrete, member by member: the bill's own table, from the same board
/// the six cards above read.
///
/// The table is a sheet of paper - white, its own face, a fixed width - so it
/// scrolls sideways on a phone instead of being squeezed into a column of
/// ellipses. When the bill has no member the section says that; an empty table
/// reads as a project with no concrete, which is a different and false claim.
/// The masonry: one line per wall the plan holds, and the bill's own total.
///
/// A wall's line is its own net area - its drawn length and height less the
/// openings that are actually in it - and the line says so underneath. A wall
/// the project only has as a perimeter is measured by the old percentage path,
/// and its line says that instead: two measures, printed as two.
class _MasonryBlock extends StatelessWidget {
  const _MasonryBlock({required this.section});

  final QuantitySection section;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            section.heading,
            style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
          ),
          const SizedBox(height: 10),
          for (final QuantityLine l in section.lines) ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    l.label,
                    style: ts(
                      context,
                      size: 12,
                      weight: l.isTotal ? FontWeight.w700 : FontWeight.w600,
                      color: l.amount == null ? t.warn : t.text,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  // The number and its unit stay one run, left to right, on an
                  // Arabic page: a unit that flips in front of its amount
                  // reads as a different number.
                  l.amount == null
                      ? tr('not computed')
                      : '\u2066${quantityText(l.amount!, l.unit)}\u2069',
                  style: ts(
                    context,
                    size: 12,
                    weight: l.isTotal ? FontWeight.w700 : FontWeight.w500,
                    color: l.amount == null ? t.warn : t.text,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 6),
              child: Text(
                l.missing == null ? l.source : tr(l.missing!),
                style: ts(context, size: 10.5, color: t.muted, height: 1.35),
              ),
            ),
            if (l != section.lines.last)
              Divider(height: 1, color: t.border),
          ],
        ],
      ),
    );
  }
}

class _BillSection extends StatelessWidget {
  const _BillSection({
    Key? key,
    required this.board,
    required this.rows,
    required this.columns,
    required this.footings,
    required this.schedule,
    required this.reason,
    required this.inner,
  }) : super(key: key);

  final QuantityBoard? board;
  final List<ConcreteRow> rows;
  final ColumnsDesign? columns;
  final FootingsDesign? footings;
  final BarSchedule? schedule;
  final String? reason;
  final double inner;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    if (board == null || rows.isEmpty) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              tr('Concrete sections'),
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
            const SizedBox(height: 6),
            Text(
              reason ?? tr('the bill has no member: nothing in the model is designed yet'),
              style: ts(context, size: 11.5, color: t.warn, height: 1.4),
            ),
          ],
        ),
      );
    }

    // The long table is gone: a kind at a time, its members under it, and a
    // member's own page. The same list at every width - a table that had to be
    // dragged sideways was read one column at a time, and a reader looking for
    // C7 scrolled a screen and a half to find a row that said 450 x 450.
    //
    // The steel sits under the concrete in the same shape: the weights the
    // engine keeps per member open onto those members, and a kind it weighs
    // once says so on its page.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ConcreteMembersList(
          board: board!,
          rows: rows,
          columns: columns,
          footings: footings,
          schedule: schedule,
        ),
        const SizedBox(height: 18),
        SteelMembersList(
          board: board!,
          columns: columns,
          footings: footings,
          reasonShownAbove: <String>{
            for (final ConcretePart p in board!.concrete.parts)
              if (p.volumeM3 == null) p.id,
          },
        ),
        // What moves the total, under the total it moves: three levers, each
        // measured on this building. A reader who has just read the bill asks
        // exactly this next, and answering it beside the number is the
        // difference between a bill he accepts and a bill he can steer.
        // The masonry the plan holds, wall by wall. It sits under the concrete
        // and the steel because it is measured from the drawing rather than
        // from a design, and the reader reaches it after the members.
        if (board!.sectionById('masonry') != null) ...<Widget>[
          const SizedBox(height: 18),
          _MasonryBlock(section: board!.sectionById('masonry')!),
        ],
        if (board!.sectionById('concrete_sensitivity') != null) ...<Widget>[
          const SizedBox(height: 18),
          _SensitivityBlock(section: board!.sectionById('concrete_sensitivity')),
        ],
      ],
    );
  }
}

/// What moves the concrete total, on this building: the three levers an
/// engineer actually turns, each measured from the bill's own rows.
class _SensitivityBlock extends StatelessWidget {
  const _SensitivityBlock({Key? key, required this.section}) : super(key: key);

  final QuantitySection? section;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final QuantitySection? s = section;
    if (s == null || s.lines.isEmpty) {
      // A block that disappears is a question the reader cannot ask. He came
      // for what moves the concrete total, found the block absent, and had
      // nothing to read: the block stays and says what it is waiting for.
      return Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Text(
          tr('What moves the concrete total · not computed: the bill has no '
              'rows to compare'),
          style: ts(context, size: 11.5, color: t.muted, height: 1.35),
        ),
      );
    }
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
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              s.heading,
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
          ),
          for (final QuantityLine l in s.lines)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l.label,
                          style: ts(context, size: 11.5, weight: FontWeight.w600, color: t.text),
                        ),
                        Text(
                          l.source,
                          style: ts(context, size: 10.5, color: t.muted, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l.amount == null ? '—' : l.amount!.toStringAsFixed(3),
                    style: ts(context, size: 11.5, weight: FontWeight.w700, color: t.text),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// The ten families, one row each: what it is, its figure, or the input the
/// figure is waiting for.
class _FamilyTable extends StatelessWidget {
  const _FamilyTable({
    Key? key,
    required this.rows,
    required this.title,
    required this.narrow,
  }) : super(key: key);

  final List<FamilyRow> rows;

  /// The table's own name: the quantities and the checks are two questions, and
  /// a family that did not answer is worded differently in each.
  final String title;
  final bool narrow;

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
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              title,
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
          ),
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: t.border),
            _FamilyTile(row: rows[i], narrow: narrow),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _FamilyTile extends StatelessWidget {
  const _FamilyTile({Key? key, required this.row, required this.narrow})
      : super(key: key);

  final FamilyRow row;
  final bool narrow;

  Widget _body(BuildContext context) {
    final AppTokens t = context.tokens;

    // A row whose members include a failure prints its figure in the failure
    // colour. Without this the state was a word nobody read: the tile drew the
    // number and the note, and a row that carried a failed check looked exactly
    // like a row where everything passed.
    final bool failed = row.state == FamilyState.fail;

    final Widget value = row.computed
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              // The value and its unit are one number and cannot be broken
              // apart, but a long one still has to fit the card: at 6 px over
              // the row went off the screen and the unit was cut. Flexible
              // keeps the pair together and lets it shrink instead.
              Flexible(
                child: Text(
                  row.valueText,
                  style: ts(context,
                      size: 15,
                      weight: FontWeight.w700,
                      color: failed ? t.fail : t.text),
                ),
              ),
              if (row.unit.isNotEmpty) ...<Widget>[
                const SizedBox(width: 4),
                Text(row.unit, style: ts(context, size: 11, color: t.muted)),
              ],
            ],
          )
        : Text(
            row.valueText,
            style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.warn),
          );

    final Widget label = Text(
      row.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.text),
    );

    final Widget detail = Text(
      row.computed ? (row.note ?? '') : (row.missing == null ? '' : tr(row.missing!)),
      maxLines: narrow ? 3 : 2,
      overflow: TextOverflow.ellipsis,
      style: ts(context,
          size: 10.5, color: failed ? t.warn : t.faint, height: 1.35),
    );

    if (narrow) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: label),
                const SizedBox(width: 8),
                value,
              ],
            ),
            const SizedBox(height: 3),
            detail,
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 150, child: label),
          const SizedBox(width: 12),
          SizedBox(width: 92, child: value),
          const SizedBox(width: 12),
          Expanded(child: detail),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final Widget body = _body(context);
    final String? navId = row.navId;
    if (navId == null) return body;
    // The element-checks row is a count of the rows on the verification tab:
    // the number says there is a problem, and the row takes the reader to it.
    //
    // The tap was invisible. A row that opens a page has to look like one: the
    // sentence "the joints are checked on the portal frame page" without a mark
    // beside it reads as a fact about the app, and the reader who needs the
    // frame never learns he can get there from here. The chevron is the same
    // mark the chips carry.
    final AppTokens t = context.tokens;
    return InkWell(
      key: ValueKey<String>('family-${row.id}'),
      onTap: () => context.app.setNav(navId),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(child: body),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Icon(Icons.chevron_right_rounded, size: 16, color: t.muted),
          ),
        ],
      ),
    );
  }

}

/// The structural plan, drawn by the plan page's own canvas.
///
/// There is one plan drawing in this app, and this is it: `PlanCanvas`, the
/// painter the «المسقط» page draws with, in its read-only mode. Same metric
/// grid, same blue, same dimension chains, and on top of them the columns and
/// the beams from the model's own geometry. A second painter for this page
/// would be a second plan, and two plans of one building disagree the first
/// time one of them is changed.
///
/// It draws nothing of its own. When the project has no grid there is no plan
/// to draw, and the section says which input it is waiting for instead of an
/// empty frame that reads as a building with no columns.
class _PlanSection extends StatelessWidget {
  const _PlanSection({
    Key? key,
    required this.model,
    required this.inner,
    this.columns,
  }) : super(key: key);

  final BuildingModel? model;
  final double inner;

  /// The column design the page already ran. Its reactions are what the plan
  /// writes on the columns: the page has the design, and a drawing that said
  /// 'not computed' beside a number the same page holds would be the page
  /// contradicting itself.
  final ColumnsDesign? columns;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? m = model;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  tr('Structural plan'),
                  style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
                ),
              ),
              if (m != null)
                Text(
                  '${m.widthM.toStringAsFixed(1)} × ${m.depthM.toStringAsFixed(1)} m · '
                  '${trf('{0} floors', <String>['${m.floors}'])}',
                  style: ts(context, size: 11, color: t.muted),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (m == null)
            Text(
              tr('the project has no grid yet: no spans are entered'),
              style: ts(context, size: 11.5, color: t.warn, height: 1.4),
            )
          else
            // A sheet of paper, white and its own face: the plan is a drawing,
            // not a dark card with lines on it.
            Container(
              height: inner < 640 ? 300 : 390,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border),
              ),
              padding: const EdgeInsets.all(6),
              // The plan page's own canvas, as a picture: it takes no finger,
              // so a page of numbers cannot be used to draw on the project.
              child: _paper(
                PlanCanvas(
                  source: PlanSource.none,
                  readOnly: true,
                  structure: m,
                  columnLoads: <String, double>{
                    for (final ColumnLocation l
                        in columns?.locations ?? const <ColumnLocation>[])
                      columnKeyOf(l.xIndex, l.yIndex): l.reactionKN,
                  },
                  columnLoadsNote: columns == null
                      ? tr(
                          'column reactions need a column design, and the '
                          'project holds no grades',
                        )
                      : null,
                  label: ts(context, size: 12),
                ),
                isAr: context.isAr,
              ),
            ),
        ],
      ),
    );
  }
}

/// The building's elevation, drawn by `ElevationPainter` from the project's own
/// levels and column lines.
///
/// The painter draws a generic member set at fixed proportions - a slab, a beam
/// depth, a column width, a pad - and says so on the drawing's own tag: it is
/// not to scale. What comes from the project is the shape a reader checks: the
/// number of storeys, their heights and the column lines.
class _ElevationSection extends StatelessWidget {
  const _ElevationSection({Key? key, required this.model, required this.inner})
      : super(key: key);

  final BuildingModel? model;
  final double inner;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? m = model;
    final List<double> heights = m?.storeyHeights ?? const <double>[];
    final List<double> levels = <double>[0];
    if (heights.isEmpty) {
      if (m != null) {
        for (int i = 0; i < m.floors; i++) {
          levels.add(levels.last + m.storeyHeightM);
        }
      }
    } else {
      for (final double h in heights) {
        levels.add(levels.last + h);
      }
    }
    final List<String> storeys = <String>[
      tr('Ground floor'),
      for (int i = 1; i < levels.length - 1; i++) trf('Floor {0}', <String>['$i']),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  tr('Elevation'),
                  style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
                ),
              ),
              Text(
                tr('Not to scale'),
                style: ts(context, size: 11, color: t.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (m == null || levels.length < 2)
            Text(
              tr('the project has no grid yet: no spans are entered'),
              style: ts(context, size: 11.5, color: t.warn, height: 1.4),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border),
              ),
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                height: inner < 640 ? 260 : 340,
                child: _paper(
                  Builder(
                    builder: (BuildContext sheet) => CustomPaint(
                      size: Size.infinite,
                      painter: ElevationPainter(
                        t: sheet.tokens,
                        label: ts(sheet, size: 10.5, color: sheet.tokens.muted),
                        levels: levels,
                        xs: m.xLines,
                        storeyLabels: storeys,
                      ),
                    ),
                  ),
                  isAr: context.isAr,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The quantities as a ring: the concrete split by member, from the bill's own
/// parts.
///
/// A ring and not a bar over the six cards: the six are m3, tonnes, pieces and
/// bags, and one axis over four units is a picture of nothing. The concrete's
/// parts are one unit and add up to the figure the concrete card prints, so the
/// ring is the card broken into what made it.
class _ChartSection extends StatelessWidget {
  const _ChartSection({Key? key, required this.board, required this.inner})
      : super(key: key);

  final QuantityBoard? board;
  final double inner;

  static const List<Color> _palette = <Color>[
    Color(0xFF2F6FED),
    Color(0xFF12A594),
    Color(0xFFE8A33D),
    Color(0xFF8E5BE8),
    Color(0xFFD9544D),
    Color(0xFF6B7A8F),
  ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<ConcretePart> parts = board?.concrete.parts ?? const <ConcretePart>[];
    final List<ConcretePart> measured =
        parts.where((ConcretePart p) => p.volumeM3 != null).toList();
    final double total = measured.fold<double>(
      0.0,
      (double a, ConcretePart p) => a + (p.volumeM3 ?? 0),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            tr('Concrete by member'),
            style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
          ),
          const SizedBox(height: 8),
          if (measured.isEmpty)
            Text(
              tr('no quantity'),
              style: ts(context, size: 11.5, color: t.warn, height: 1.4),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: inner < 640 ? 140 : 180,
                  height: inner < 640 ? 140 : 180,
                  child: CustomPaint(
                    painter: DonutPainter(
                      values: <double>[
                        for (int i = 0; i < measured.length; i++)
                          measured[i].volumeM3 ?? 0,
                      ],
                      colors: <Color>[
                        for (int i = 0; i < measured.length; i++)
                          _palette[i % _palette.length],
                      ],
                      track: t.border,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            total.toStringAsFixed(1),
                            style: ts(context, size: 16, weight: FontWeight.w700, color: t.text),
                          ),
                          Text(
                            unitOf('m3'),
                            style: ts(context, size: 11, color: t.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (int i = 0; i < measured.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: _palette[i % _palette.length],
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  measured[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ts(context, size: 11.5, color: t.text),
                                ),
                              ),
                              Text(
                                (measured[i].volumeM3 ?? 0).toStringAsFixed(1),
                                style: ts(context, size: 11.5, weight: FontWeight.w600, color: t.muted),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                total <= 0
                                    ? ''
                                    : '${((measured[i].volumeM3 ?? 0) / total * 100).round()}%',
                                style: ts(context, size: 10.5, color: t.faint),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          // The ring draws the parts that have a volume, and its centre is
          // their sum. A reader takes that number for the building's concrete,
          // so the parts it left out are named under it: a share of a total
          // that is not the total is a share of the wrong thing.
          if (measured.length < parts.length) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              trf('{0} not in the ring: {1}', <String>[
                '${parts.length - measured.length}',
                parts
                    .where((ConcretePart p) => p.volumeM3 == null)
                    .map((ConcretePart p) => p.label)
                    .join(' · '),
              ]),
              style: ts(context, size: 11, color: t.warn, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    Key? key,
    required this.icon,
    required this.color,
    required this.text,
    this.go = false,
  }) : super(key: key);

  final IconData icon;
  final Color color;
  final String text;

  /// Whether the pill is a way in: it draws the chevron, and the reader is told
  /// the pill is tappable before he taps it.
  final bool go;

  @override
  Widget build(BuildContext context) {
    // A pill that carries a sentence and not a count has to be able to wrap:
    // a line of text clipped at the screen's edge is a sentence nobody reads.
    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsetsDirectional.only(start: 9, end: 12, top: 6, bottom: 6),
      decoration: BoxDecoration(
        color: color.op(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.op(0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              style: ts(context, size: 12.5, weight: FontWeight.w600, color: color),
            ),
          ),
          if (go) ...<Widget>[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 16, color: color),
          ],
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Center(
      child: Text(
        tr('Preliminary-design tool. Not an execution approval.'),
        textAlign: TextAlign.center,
        style: ts(context, size: 11.5, color: t.faint, height: 1.5),
      ),
    );
  }
}

/// A count of the bill's lines, in the number the Arabic counts with.
///
/// Three to ten take the plural ("7 بنود محسوبة"); eleven and up take the
/// singular ("13 بند محسوب"), which is the form an Egyptian engineer writes and
/// the one the first draft got wrong on every run that had thirteen.
String _lineCount(int n, {required bool measured}) {
  // The count is the language's, not the counter's. The Arabic rule - three to
  // ten take the plural, eleven and up the singular - was applied to both
  // languages, so an English report said "22 line counted" and "1 lines". The
  // rule lives in arCount, which answers 1 line / 22 lines in English and the
  // four Arabic cases in Arabic, and this row asks it instead of deciding.
  final String count = arCount(
    n,
    en: 'line',
    one: 'بند',
    two: 'بندان',
    few: 'بنود',
    many: 'بندًا',
  );
  return measured
      ? tpl('{0} measured', '{0} محسوب', <String>[count])
      : tpl('{0} not measured', '{0} غير محسوب', <String>[count]);
}

Color _colorOf(String id, AppTokens t) => switch (id) {
  'concrete' => t.concrete,
  'steel' => t.steel,
  'cement' => t.cement,
  'sand' => t.sand,
  'gravel' => t.gravel,
  'bricks' => t.bricks,
  _ => t.muted,
};

IconData _iconOf(String id) => switch (id) {
  'concrete' => Icons.view_in_ar_outlined,
  'steel' => Icons.grid_4x4,
  'cement' => Icons.inventory_2_outlined,
  'sand' => Icons.terrain,
  'gravel' => Icons.scatter_plot,
  'bricks' => Icons.view_module_outlined,
  _ => Icons.insights_outlined,
};
