import 'bidi.dart';

export 'bidi.dart';
// What one check prints, taken off the model rather than rebuilt by a screen.
//
// A screen that prints a row should not decide for itself what an empty cell
// says. Two rules decide it here, once: a cell that holds words prints the
// words, and a cell with nothing in it prints something a reader can act on
// rather than a blank or a zero. A row that was not computed says so in its
// value cell, and a limit the clause does not state reads as a dash.
import '../../theme/field_text.dart';
import 'check.dart';

/// The dash a cell reads when there is nothing to state. Not a zero: a zero is
/// a number and would compare as one.
const String kNoCell = '—';

class CheckText {
  const CheckText({
    required this.name,
    required this.value,
    required this.hasValue,
    required this.limit,
    required this.verdict,
    required this.source,
    required this.note,
    required this.fillIn,
  });

  factory CheckText.of(Check check) => CheckText(
    name: isolateClauseNumbers(check.name()),
    value: _valueCell(check),
    hasValue: _hasValue(check),
    limit: _limitCell(check),
    verdict: check.verdict.label(),
    source: check.source.label,
    note: check.note(),
    fillIn: check.hasFillIn ? check.fillIn() : '',
  );

  /// The row's name in the page's language.
  final String name;

  /// This project's number, or the words the cell holds, or the verdict when
  /// nothing was computed.
  final String value;

  /// Whether this row holds a number of its own. A row that computed nothing
  /// prints words in the value cell instead - the verdict, or the reason - and
  /// a screen that draws a number against a limit has to know which it has.
  final bool hasValue;

  /// What the value was held to, or [kNoCell] where the clause states none.
  final String limit;

  final String verdict;

  /// The clause and the printed page.
  final String source;

  final String note;

  /// What would compute this row, empty when the row needs nothing.
  final String fillIn;

  /// The cells of the row as a table prints them, left to right.
  List<String> cells() => <String>[name, value, limit, verdict, source];

  /// The row as one line, for a list that has no columns.
  String line() => <String>[
    ...cells(),
    if (note.isNotEmpty) note,
    if (fillIn.isNotEmpty) fillIn,
  ].join(' · ');

  static bool _hasValue(Check check) =>
      check.valueText.isNotEmpty || check.value != null;

  static String _valueCell(Check check) {
    if (check.valueText.isNotEmpty) return check.valueText;
    final double? value = check.value;
    if (value != null) return _number(value, check.unit);
    // Nothing was computed. The verdict is the honest cell: a blank reads as
    // "not our problem" and a zero reads as a number.
    return check.verdict.label();
  }

  static String _limitCell(Check check) {
    if (check.limitText.isNotEmpty) return check.limitText;
    final double? limit = check.limit;
    if (limit != null) return _number(limit, check.unit);
    return kNoCell;
  }

  /// A number as a reader writes it: no trailing zeros, and the unit after it
  /// when the row has one.
  static String _number(double value, String unit) {
    // Rounded, never the raw double: a limit of 682.99 must not print as
    // 682.9899999999999 because the engine divided it.
    final String digits = fieldText(value);
    return unit.isEmpty ? digits : '$digits $unit';
  }
}
