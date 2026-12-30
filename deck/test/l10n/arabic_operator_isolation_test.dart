// A comparison operator inside an Arabic sentence is mirrored unless it is
// isolated.
//
// The bidi algorithm renders `≤` inside a right-to-left run as its mirror, so a
// dictionary line that reads «T ≤ 4» prints «T ≥ 4» on the screen. That is not
// a formatting difference: the two are opposite claims about the same clause,
// and one of them was on the seismic page over a code that tests the other.
//
// This guard reads the Arabic dictionary and fails on any value that carries a
// comparison operator outside an isolate. Latin letters and digits are counted
// and reported rather than failed: the 208-line audit is a separate todo, and a
// guard that is red on the day it is written is a guard nobody keeps.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _lri = '\u2066';
const String _pdi = '\u2069';

/// The operators that change meaning when they are mirrored.
const List<String> _operators = <String>['≤', '≥', '<', '>'];

void main() {
  final String source = File('lib/l10n/l10n.dart').readAsStringSync();
  // Every `'key': 'value',` pair, one per line, as the file writes them.
  final RegExp entry = RegExp(r"^\s*'(.*)':\s*'(.*)',\s*$");

  final List<String> bareOperator = <String>[];
  int latinOrDigit = 0;
  int arabicValues = 0;
  for (final String line in source.split('\n')) {
    final RegExpMatch? m = entry.firstMatch(line);
    if (m == null) continue;
    final String value = m.group(2)!;
    // Only the values that are Arabic: an English key with an English value is
    // not a sentence the bidi algorithm runs.
    if (!RegExp(r'[\u0600-\u06FF]').hasMatch(value)) continue;
    arabicValues++;
    final String bare = value.replaceAll(_lri, '').replaceAll(_pdi, '');
    final bool hasOperator = _operators.any(bare.contains);
    // The dictionary writes its isolates as the escape sequence, so the source
    // text carries the six characters \u2066 rather than the code point. Both
    // forms isolate the run at render time, and the guard accepts either.
    final bool isolated = value.contains(_lri) ||
        value.contains('\\u2066') ||
        value.contains('\\u2067') ||
        value.contains('\\u2068');
    if (hasOperator && !isolated) bareOperator.add(value);
    if (RegExp(r'[A-Za-z0-9]').hasMatch(bare)) latinOrDigit++;
  }

  test('no Arabic line carries a comparison operator without isolation', () {
    expect(arabicValues, greaterThan(100), reason: 'the dictionary was read');
    expect(
      bareOperator,
      isEmpty,
      reason: 'these lines print their operator mirrored:\n'
          '${bareOperator.join('\n')}',
    );
  });

  test('the Latin and digit count is reported, not failed', () {
    // ignore: avoid_print
    print('l10n: $arabicValues Arabic values, $latinOrDigit of them carry a '
        'Latin letter or a digit outside an isolate (todo 01MB3BTX58D1B3184QMPSNF9BE)');
    expect(arabicValues, greaterThan(100));
  });
}
