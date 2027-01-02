// The crack card on the beam page: the width the engine computed, the limit
// Table 4-12 sets, the ratio between them, the face the moment came from, and
// the clause and page both numbers stand on.
//
// The row is the engine's own (`crackCardChecks`): the card does not compute a
// width and does not decide a verdict. What it adds is the reading the row
// cannot carry on one line - the two numbers side by side as a ratio, and,
// when the check refused, every input that is missing, by name, so the reader
// fills them in one trip instead of one per trip.
//
// A refusal prints no number at all. A zero width beside a 0.20 mm limit is a
// member that passed a measurement nobody made.
import 'package:flutter/material.dart';

import '../engine/results/check.dart';
import '../engine/results/crack_card.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'check_row.dart';
import 'section_card.dart';

/// The crack width of one beam, as a card.
class CrackCardPanel extends StatelessWidget {
  const CrackCardPanel({super.key, required this.data});

  final CrackCardData data;

  /// The clause the check stands on and the page its equations are printed on.
  /// One line, in the reader's language, because a clause number and a page
  /// number are what the engineer takes to the book.
  static String sourceLine() => tr(
    'cl. 4-3-2 · eq [4-83] · Table 4-12, the crack-width limit · printed p.4-67, '
    'the limit p.4-69',
  );

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Check c = data.check;
    final double? ratio = data.ratio;

    // The width and the limit, in the card's own cells: a number under a label
    // that does not name it is a number read as the other one.
    final List<({String label, String value})> numbers =
        <({String label, String value})>[
          if (c.value != null)
            (
              label: tr('the computed width'),
              value: '${c.value!.toStringAsFixed(3)} mm',
            ),
          if (c.limit != null)
            (
              label: tr('the limit, Table 4-12'),
              value: '${c.limit!.toStringAsFixed(2)} mm',
            ),
          if (ratio != null)
            (
              label: tr('the ratio, width to limit'),
              value: ratio.toStringAsFixed(2),
            ),
        ];

    return SectionCard(
      title: tr('Crack width'),
      subtitle: tr('the width the section cracks against the limit the code sets'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CheckRow(
            // The card's title is already «Crack width»: a row under it with
            // the same two words prints the name twice and says nothing twice.
            name: tr('Width'),
            // No number where none was computed: a zero beside «not computed»
            // is read as the result.
            // The verdict cell already says «not computed»; a value cell that
            // says it again prints the same word twice and reads as two facts.
            value: c.value == null ? '' : '${c.value!.toStringAsFixed(3)} mm',
            verdict: c.verdict.label(),
            verdictColor: c.verdict.isFailure
                ? t.rose
                : c.verdict == CheckVerdict.review
                ? t.warn
                : null,
            note: c.note(),
          ),
          if (numbers.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final ({String label, String value}) n in numbers)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        n.label,
                        style: ts(context, size: 12, color: t.muted),
                      ),
                    ),
                    // A Latin number and unit inside an Arabic row is isolated
                    // left to right, or the pair reorders and reads backwards.
                    Text(
                      ltrIsolate(n.value),
                      style: ts(context, size: 12.5, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
          ],
          if (data.face != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                trf('the moment is taken on the {0} face', <String>[
                  tr(data.face!),
                ]),
                style: ts(context, size: 12, color: t.muted),
              ),
            ),
          // The source line every card carries: the clause, the equation, the
          // table, and the two pages.
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              sourceLine(),
              style: ts(context, size: 11.5, color: t.muted),
            ),
          ),
          // What is missing, by name. A card that refuses and does not say what
          // for is a card the reader has to guess at.
          if (data.missing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                trf('missing: {0}', <String>[
                  data.missing.map((String k) => tr(k)).join(' · '),
                ]),
                style: ts(context, size: 12.5, color: t.amber),
              ),
            ),
        ],
      ),
    );
  }
}
