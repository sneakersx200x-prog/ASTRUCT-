import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/results/checks_for_model.dart';
import '../../engine/results/project_reading.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/no_project_door.dart';
import '../../widgets/section_card.dart';
import '../../engine/results/check.dart';
import '../../engine/results/check_text.dart';
import 'verification_screen.dart';

/// The results board, under the project's own data.
///
/// The rows are the checks page's rows: the same reading, the same
/// `checksForModel`, the same order. A figure printed here and the row it comes
/// from there cannot disagree, because there is one set of them.
///
/// The board says the worst number in the set and how many rows there are, then
/// the rows themselves, worst first. A check that computed nothing prints its
/// verdict word and the input it waits for - never a zero - and a project whose
/// design has not run yet prints what to do about it instead of an empty card.
class ResultsPanel extends StatefulWidget {
  const ResultsPanel({super.key});

  @override
  State<ResultsPanel> createState() => _ResultsPanelState();
}

class _ResultsPanelState extends State<ResultsPanel> {
  List<ElementCheck>? _rows;
  int? _key;
  String? _why;
  String? _next;

  /// Whether the board is empty because no project is open.
  bool _door = false;

  /// The rows, read once per change of the project's values: the column design
  /// and the footings chain are what this costs, and a scroll must not pay for
  /// them again.
  List<ElementCheck> _rowsFor(AppState app) {
    final int key = Object.hash(app.revision.value, app.valueRevision.value);
    if (_rows != null && _key == key) return _rows!;
    _key = key;
    final Project? project = app.project;
    final BuildingModel? model = app.model;
    if (project == null || model == null) {
      _rows = const <ElementCheck>[];
      final ({String? why, String? next, String? nav}) empty = verificationEmpty(
        hasProject: project != null,
        hasModel: model != null,
        hasRows: false,
        modelGaps: project == null ? const <String>[] : app.modelGaps,
      );
      _why = empty.why;
      _next = empty.next;
      _door = project == null;
      return _rows!;
    }
    final ProjectReading? reading = app.reading();
    if (reading == null) {
      _rows = const <ElementCheck>[];
      final ({String? why, String? next, String? nav}) empty = verificationEmpty(
        hasProject: true,
        hasModel: true,
        hasRows: false,
        computing: app.computing,
      );
      _why = empty.why;
      _next = empty.next;
      _door = false;
      return _rows!;
    }
    _rows = verificationOrder(checksForModel(reading));
    final ({String? why, String? next, String? nav}) empty = verificationEmpty(
      hasProject: true,
      hasModel: true,
      hasRows: _rows!.isNotEmpty,
    );
    _why = empty.why;
    _next = empty.next;
    _door = false;
    return _rows!;
  }

  /// The row closest to its own limit, and the ratio.
  ///
  /// Only rows that carry both numbers take part: a check that computed nothing
  /// has no ratio, and dividing by a limit it was never measured against would
  /// invent the one number this page must not invent.
  /// The worst ratio among the rows that are a verdict on the element itself.
  ///
  /// A row that is not applicable, not checked, silent or not computed carries
  /// numbers that are not a utilisation of the element: its ratio is a fact
  /// about two numbers, not about the column, and printing it as «highest
  /// utilisation» is a number the reader has to disbelieve.
  static bool _isVerdict(CheckVerdict v) =>
      v == CheckVerdict.pass ||
      v == CheckVerdict.fail ||
      v == CheckVerdict.review;

  ({ElementCheck row, double ratio})? _worst(
      List<ElementCheck> rows, Set<CheckVerdict> states) {
    ({ElementCheck row, double ratio})? out;
    for (final ElementCheck r in rows) {
      if (!_isVerdict(r.check.verdict)) continue;
      if (!states.contains(r.check.verdict)) continue;
      final double? v = r.check.value;
      final double? l = r.check.limit;
      if (v == null || l == null || l == 0) continue;
      // The direction is the check's own. A floor - steel reaching a support,
      // a capacity above a demand - is met by a value at or above its limit, and
      // its utilisation is limit over value. Divided the other way, a passing
      // S1 row with 437 mm2/m of steel against a 146 mm2/m floor printed 300 %
      // as "the highest utilisation in the set": the worst number on the board
      // was the one row that was three times safe.
      final double? ratio = r.check.ratio;
      if (ratio == null) continue;
      if (out == null || ratio > out.ratio) out = (row: r, ratio: ratio);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final List<ElementCheck> rows = _rowsFor(app);

    int of(CheckVerdict v) =>
        rows.where((ElementCheck r) => r.check.verdict == v).length;

    // Two numbers, because they are two different things. A pass or fail row
    // is measured against a limit that refuses it: that ratio is a utilisation.
    // A review row is measured against a limit that only starts a requirement -
    // past table 6-8's slenderness cap the code raises the minimum steel and
    // adds a moment rather than refusing the column - so its ratio says how far
    // past the trigger it is, not how close to a wall. Headlining the two
    // together printed «105 %» over «0 over its limit» and read as a
    // contradiction; both numbers were true.
    final ({ElementCheck row, double ratio})? worst = _worst(
        rows, const <CheckVerdict>{CheckVerdict.pass, CheckVerdict.fail});
    final ({ElementCheck row, double ratio})? reviewing =
        _worst(rows, const <CheckVerdict>{CheckVerdict.review});

    return SectionCard(
      title: tr('Results board'),
      subtitle: tr('The worst number in the set, and every check behind it'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (rows.isEmpty) ...<Widget>[
            if (_door)
              NoProjectDoor(reason: _why, next: _next)
            else ...<Widget>[
              Text(
                  _why ??
                      tr('no element design has run: nothing has been checked yet'),
                  style: ts(context, size: 12.5, color: t.muted)),
              if (_next != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(_next!, style: ts(context, size: 11.5, color: t.warn)),
              ],
            ],
          ] else ...<Widget>[
            // A long ratio is a wide string: one fixture's worst row runs to
            // four digits and the row overflowed a 286-wide card by 45 pixels.
            // The label gives way first, and the number shrinks rather than
            // being clipped - the number is the point of the card.
            Row(
              children: <Widget>[
                Flexible(
                  child: Text(tr('Highest utilisation'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(context, size: 12.5, color: t.muted)),
                ),
                const Spacer(),
                if (worst == null)
                  Text(tr('—'),
                      style: ts(context,
                          size: 15, weight: FontWeight.w700, color: t.muted))
                else
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                          '${(worst.ratio * 100).toStringAsFixed(0)} %',
                          style: ts(context,
                              size: 22,
                              weight: FontWeight.w700,
                              color: t.text)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            if (worst == null)
              Text(tr('no check carries both a number and a limit yet'),
                  style: ts(context, size: 11.5, color: t.warn, height: 1.35))
            else
              // The state the row is in, beside its name. The number above is
              // the worst ratio in the set, and the count under it is the
              // failures: a row at 105 % whose verdict is REVIEW is both true
              // and unreadable without this word, because the board then says
              // «105 %» and «nothing over its limit» in one breath.
              Text(
                // The element and the check are sometimes the same word: the
                // columns group carries the key `Columns`, and its worst row
                // prints it as the check's name too, so the card read
                // «الأعمدة · الأعمدة». Said once when it is one word.
                _title(worst.row, trf),
                style: ts(context, size: 11.5, color: t.muted, height: 1.35),
              ),
            const SizedBox(height: 8),
            // One line per verdict, the number first and the verdict's own word
            // after it.
            //
            // The line this replaces was a sentence joined with ' · ', and its
            // four counters were written by hand: pass, fail, review and
            // notComputed. The enum has seven states, so every row that came out
            // `silent`, `notChecked` or `notApplicable` was in the list and in
            // none of the counts - 39 rows of the reference building, and a
            // board whose numbers added up to 501 over a list of 540. A count
            // that is written by hand goes stale the day the enum grows.
            //
            // The loop is over CheckVerdict.values, so a state added to the enum
            // appears here without anyone remembering it, and the numbers always
            // add up to the rows. A count of zero is not printed: «0 passed»
            // costs a look and says nothing.
            for (final CheckVerdict v in CheckVerdict.values)
              if (of(v) > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      Text('${of(v)}',
                          style: ts(context,
                              size: 13.5, weight: FontWeight.w700, color: t.text)),
                      const SizedBox(width: 6),
                      Text(v.label(),
                          style: ts(context,
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: v == CheckVerdict.fail ? t.warn : t.muted)),
                    ],
                  ),
                ),
            if (reviewing != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                trf('under review: {0} · {1} · {2} %', <String>[
                  reviewing.row.elementLabel(trf),
                  CheckText.of(reviewing.row.check).name,
                  (reviewing.ratio * 100).toStringAsFixed(0),
                ]),
                style: ts(context, size: 11.5, color: t.warn, height: 1.35),
              ),
            ],
            const SizedBox(height: 10),
            // The rows themselves, worst first: the order the checks page uses.
            for (final ElementCheck row in rows.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CheckTile(row: row),
              ),
            if (rows.length > 4)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => app.setNav('checks'),
                child: Row(
                  children: <Widget>[
                    Text(trf('the other {0} checks', <String>['${rows.length - 4}']),
                        style: ts(context,
                            size: 12.5, weight: FontWeight.w700, color: t.blue)),
                    Icon(Icons.chevron_right, size: 18, color: t.blue),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}


/// The card's one line: element, check, verdict - with the element said once
/// when the check's own name is the same word.
String _title(ElementCheck row, String Function(String, List<String>) trf) {
  final String element = row.elementLabel(trf);
  final String name = CheckText.of(row.check).name;
  final String verdict = row.check.verdict.label();
  return element == name
      ? '$name · $verdict'
      : '$element · $name · $verdict';
}
