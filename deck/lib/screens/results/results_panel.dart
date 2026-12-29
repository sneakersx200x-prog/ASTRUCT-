import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/results/checks_for_model.dart';
import '../../engine/results/project_reading.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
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
      final ({String? why, String? next}) empty = verificationEmpty(
        hasProject: project != null,
        hasModel: model != null,
        hasRows: false,
        modelGaps: project == null ? const <String>[] : app.modelGaps,
      );
      _why = empty.why;
      _next = empty.next;
      return _rows!;
    }
    final ProjectReading reading =
        ProjectReading.read(project: project, model: model);
    _rows = verificationOrder(checksForModel(reading));
    final ({String? why, String? next}) empty = verificationEmpty(
      hasProject: true,
      hasModel: true,
      hasRows: _rows!.isNotEmpty,
    );
    _why = empty.why;
    _next = empty.next;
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

  ({ElementCheck row, double ratio})? _worst(List<ElementCheck> rows) {
    ({ElementCheck row, double ratio})? out;
    for (final ElementCheck r in rows) {
      if (!_isVerdict(r.check.verdict)) continue;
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

  /// The rows whose number is past its own limit, whatever the engine called
  /// them. The headline prints the worst ratio, so the count beside it is
  /// counted from the same numbers: a board cannot say 132 % and «nothing
  /// failed» in one breath.
  static int _overLimit(List<ElementCheck> rows) {
    // The count is the verdict's, not a second comparison of the same two
    // numbers: the row the engine called FAIL is the row over its limit. Counting
    // `value / limit` here said 54 over on a set where nothing failed - the
    // floor rows whose value is far above their minimum were counted as past a
    // ceiling, and the board said 54 over and «nothing failed» in one breath.
    return rows
        .where((ElementCheck r) => r.check.verdict == CheckVerdict.fail)
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final List<ElementCheck> rows = _rowsFor(app);

    int of(CheckVerdict v) =>
        rows.where((ElementCheck r) => r.check.verdict == v).length;

    final ({ElementCheck row, double ratio})? worst = _worst(rows);

    return SectionCard(
      title: tr('Results board'),
      subtitle: tr('The worst number in the set, and every check behind it'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (rows.isEmpty) ...<Widget>[
            Text(
                _why ??
                    tr('no element design has run: nothing has been checked yet'),
                style: ts(context, size: 12.5, color: t.muted)),
            if (_next != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(_next!, style: ts(context, size: 11.5, color: t.warn)),
            ],
          ] else ...<Widget>[
            Row(
              children: <Widget>[
                Text(tr('Highest utilisation'),
                    style: ts(context, size: 12.5, color: t.muted)),
                const Spacer(),
                if (worst == null)
                  Text(tr('—'),
                      style: ts(context,
                          size: 15, weight: FontWeight.w700, color: t.muted))
                else
                  Text('${(worst.ratio * 100).toStringAsFixed(0)} %',
                      style: ts(context,
                          size: 22, weight: FontWeight.w700, color: t.text)),
              ],
            ),
            const SizedBox(height: 2),
            if (worst == null)
              Text(tr('no check carries both a number and a limit yet'),
                  style: ts(context, size: 11.5, color: t.warn, height: 1.35))
            else
              Text(
                '${worst.row.elementLabel(trf)} · '
                '${CheckText.of(worst.row.check).name}',
                style: ts(context, size: 11.5, color: t.muted, height: 1.35),
              ),
            const SizedBox(height: 8),
            Text(
              trf('{0} over its limit · {1} not computed · {2} under review · '
                  '{3} passed',
                  <String>[
                    '${_overLimit(rows)}',
                    '${of(CheckVerdict.notComputed)}',
                    '${of(CheckVerdict.review)}',
                    '${of(CheckVerdict.pass)}',
                  ]),
              style: ts(context, size: 12, weight: FontWeight.w600, color: t.text),
            ),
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
