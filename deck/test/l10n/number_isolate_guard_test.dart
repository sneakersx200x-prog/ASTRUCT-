import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// The isolate marks around a number are characters, and they close.
///
/// The dictionary prints a number inside an Arabic line wrapped in U+2066 ...
/// U+2069 so the number keeps its own direction. Three things break that, and
/// each one was in the tree when this guard was written:
///
/// * the mark spelled out - `'\\u2068{0}\\u2069'` in a Dart string is the six
///   characters of an escape, and the page printed them: the crack-width note
///   and the span/h row both carried it;
/// * a mark that opens and never closes, which takes the rest of the line with
///   it;
/// * a number that reaches the Arabic line without its mark, so bidi reads it
///   from the paragraph and prints 115.0 mm as mm 115.0.
const String _open = '\u2066';
const String _close = '\u2069';

/// The isolate marks, spelled out, are text and not a mark: a value that holds
/// them prints them.
final RegExp _spelledOut = RegExp(r'\\u206[6-9]');

/// True when every isolate in [s] is closed and none is left open.
bool balanced(String s) {
  int depth = 0;
  for (int i = 0; i < s.length; i++) {
    final String c = s[i];
    if (c == '\u2066' || c == '\u2067' || c == '\u2068') depth++;
    if (c == _close) {
      if (depth == 0) return false;
      depth--;
    }
  }
  return depth == 0;
}

void main() {
  test('no value carries an isolate mark spelled out', () {
    final List<String> offenders = <String>[];
    for (final MapEntry<String, String> e in <String, String>{
      ...translations,
      ...unitMap,
    }.entries) {
      if (_spelledOut.hasMatch(e.value)) offenders.add('${e.key} -> ${e.value}');
    }
    expect(offenders, isEmpty,
        reason: 'the escape was written twice, so the page prints it:\n${offenders.join('\n')}');
  });

  test('every isolate in the dictionary closes', () {
    final List<String> offenders = <String>[];
    for (final MapEntry<String, String> e in <String, String>{
      ...translations,
      ...unitMap,
    }.entries) {
      if (!balanced(e.value)) offenders.add('${e.key} -> ${e.value}');
    }
    expect(offenders, isEmpty,
        reason: 'an isolate opens and does not close, so it takes the rest of the line:\n${offenders.join('\n')}');
  });

  test('tr() closes what it opens, for every key, in both languages', () {
    final List<String> offenders = <String>[];
    for (final String key in translations.keys) {
      for (final String code in <String>['ar', 'en']) {
        currentLanguage = code;
        final String out = tr(key);
        if (!balanced(out)) offenders.add('$code: $key -> $out');
      }
    }
    currentLanguage = 'en';
    expect(offenders, isEmpty,
        reason: 'tr() returned an unclosed isolate:\n${offenders.join('\n')}');
  });

  test('a number filled into an Arabic sentence comes back isolated', () {
    const String key =
        'The column bar is anchored straight through the joint: L_d {0} mm against {1} mm offered.';
    expect(translations.containsKey(key), isTrue,
        reason: 'this guard stands on a key the dictionary holds; the sentence moved');
    currentLanguage = 'ar';
    final String out = trf(key, <String>['540', '600']);
    currentLanguage = 'en';
    expect(out.contains('${_open}540$_close'), isTrue,
        reason: 'the number reached the Arabic line without its mark: $out');
  });
}
