import 'package:flutter/material.dart';

import '../engine/input/text/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'sheet_number.dart';

/// One number on a sheet: its label, the number, its unit, and where it came
/// from.
///
/// The unit is read from the unit map, never printed as the caller wrote it: a
/// unit is a word in the reader's language, and 'mm' on an Arabic sheet is the
/// same defect as an English label.
///
/// The number sits on the right of its unit in Arabic and on the left in
/// English, because the row is laid out in the paragraph's own direction and
/// nothing forces it the other way. Merging the two into one left-to-right run
/// put the unit first for an Arabic reader and made every quantity read
/// backwards.
///
/// A refusal is not a quantity: a row with no number carries no unit, because
/// 'not computed kN' reads as an answer in kilonewtons.
/// True when the text carries an Arabic letter, so a caption can be placed in
/// the paragraph's direction when it is Arabic and read left to right when it
/// is not. An English caption left in a right-to-left paragraph comes out with
/// its words in the wrong order: 'the project's grade' reads 'grade s'project
/// the'.
bool _hasArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

class SheetValue extends StatelessWidget {
  const SheetValue({
    super.key,
    required this.label,
    required this.value,
    this.unit = '',
    this.source,
    this.state,
    this.stateColor,
    this.valueColor,
  });

  final String label;
  final String value;
  final String unit;
  final String? source;
  final String? state;
  final Color? stateColor;
  final Color? valueColor;

  /// A value nobody computed. The sheet says so in words rather than printing
  /// a zero, and the word is the caller's.
  static const String missingValue = SheetNumber.missingText;

  /// A row whose number came from a [SheetNumber]: the number and its unit are
  /// the caller's, the text is this widget's. Prefer this to passing a string,
  /// because a string cannot say whether it is absent.
  factory SheetValue.number(
    SheetNumber number, {
    Key? key,
    required String label,
    String? source,
    String? state,
    Color? stateColor,
    Color? valueColor,
  }) =>
      SheetValue(
        key: key,
        label: label,
        value: number.text,
        unit: number.unit,
        source: source,
        state: state,
        stateColor: stateColor,
        valueColor: valueColor,
      );

  /// A row for a number nothing computed: no digits, no unit, and the reader's
  /// words for it.
  factory SheetValue.missing({
    Key? key,
    required String label,
    String? source,
    String? state,
    Color? stateColor,
  }) =>
      SheetValue(
        key: key,
        label: label,
        value: missingValue,
        source: source,
        state: state,
        stateColor: stateColor,
      );

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool missing = value.isEmpty || value == missingValue;
    final Color tone = valueColor ?? (missing ? t.muted : (stateColor ?? t.text));

    final Widget unitBox = missing
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Text(
              unitOf(unit),
              style: ts(context, size: 11, weight: FontWeight.w500, color: t.muted),
            ),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  tr(label),
                  style: ts(context, size: 12.5, color: t.muted),
                ),
              ),
              const SizedBox(width: 10),
              // Tabular figures so digits line up down the column.
              Text(
                missing ? tr('not computed') : value,
                // The number keeps its own order while the paragraph places it
                // against its unit: a minus and a range live inside the number,
                // and a row that reorders tokens turns -12.5 into 12.5- and
                // 10.7 / 15.2 into 15.2 / 10.7.
                textDirection: TextDirection.ltr,
                style: ts(
                  context,
                  size: 14,
                  weight: FontWeight.w600,
                  color: tone,
                  tnum: true,
                ),
              ),
              unitBox,
            ],
          ),
          if (state != null || source != null) ...<Widget>[
            const SizedBox(height: 3),
            Row(
              children: <Widget>[
                if (state != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Text(
                      tr(state!),
                      textDirection:
                          _hasArabic(tr(state!)) ? null : TextDirection.ltr,
                      style: ts(
                        context,
                        size: 9.5,
                        weight: FontWeight.w700,
                        color: (stateColor ?? t.muted).op(0.95),
                        spacing: 0.6,
                      ),
                    ),
                  ),
                if (source != null)
                  Expanded(
                    child: Text(
                      tr(source!),
                      textDirection:
                          _hasArabic(tr(source!)) ? null : TextDirection.ltr,
                      style: ts(context, size: 9.5, color: t.faint),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
