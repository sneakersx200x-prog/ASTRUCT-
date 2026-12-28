// The pieces an engine's card is made of: one typed field, one line of the
// engine's output, and one row the engine built as a `Check`.
//
// Two cards that are a calculation of their own - the foundations' and the
// beams' - print the same three shapes, so the shapes live here rather than
// twice. The verdict row is the one that matters: it prints the engine's own
// mark, name, number, limit and sentence, and it never decides what a state
// means. A page that reads the verdict to choose a word is the pattern
// `verdict_words_guard_test` fails on.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/results/check.dart';
import '../l10n/l10n.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

/// A number the engineer types, and the row it sits on.
class EngineField {
  EngineField(this.key, this.label, this.unit, [this.initial = '']);

  final String key;
  final String label;
  final String unit;
  final String initial;
  late final TextEditingController c = TextEditingController(text: initial);

  /// The number as typed, or null. A comma is a decimal separator in Arabic.
  double? get value => double.tryParse(c.text.trim().replaceAll(',', '.'));
}

Widget engineFieldRow(
  BuildContext context,
  AppTokens t,
  EngineField f, {
  required VoidCallback onChanged,
}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(tr(f.label), style: ts(context, size: 13))),
          SizedBox(
            width: 90,
            child: TextField(
              key: ValueKey<String>(f.key),
              controller: f.c,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
              ],
              style: ts(context, size: 13.5, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (String _) => onChanged(),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 46,
            child: Text(f.unit, style: ts(context, size: 10.5, color: t.muted)),
          ),
        ],
      ),
    );

/// One line of the engine's output: the name it gives the number, and the
/// number with its unit.
Widget engineLine(
  BuildContext context,
  AppTokens t,
  String label,
  String value,
) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: Text(tr(label), style: ts(context, size: 12.5))),
          const SizedBox(width: 10),
          Text(value, style: ts(context, size: 13, weight: FontWeight.w700)),
        ],
      ),
    );

/// A row the engine built as a `Check`: its own mark, its own number, its own
/// limit, and its own sentence when it has one.
Widget engineCheckRow(BuildContext context, AppTokens t, Check c) {
  final String value = c.valueText.isNotEmpty
      ? c.valueText
      : (c.value == null || c.value!.isNaN
            ? tr('not computed')
            : '${c.value!.toStringAsFixed(2)}'
                  '${c.unit.isEmpty ? '' : ' ${c.unit}'}');
  final String limit = c.limitText.isNotEmpty
      ? c.limitText
      : (c.limit == null || c.limit!.isNaN
            ? ''
            : ' / ${c.limit!.toStringAsFixed(2)}'
                  '${c.unit.isEmpty ? '' : ' ${c.unit}'}');
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 16,
              child: Text(
                c.verdict.mark,
                style: ts(
                  context,
                  size: 13,
                  weight: FontWeight.w700,
                  color: c.verdict.isFailure ? t.fail : t.muted,
                ),
              ),
            ),
            Expanded(
              child: Text(tr(c.nameKey), style: ts(context, size: 12.5)),
            ),
            const SizedBox(width: 10),
            Text(
              '$value$limit',
              style: ts(context, size: 12.5, weight: FontWeight.w700),
            ),
          ],
        ),
        if (c.note().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 2),
            child: Text(
              tr(c.note()),
              style: ts(context, size: 10.5, color: t.faint),
            ),
          ),
      ],
    ),
  );
}
