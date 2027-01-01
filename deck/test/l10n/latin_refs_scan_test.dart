// The scanner's own rule, on strings written for the question.
//
// The guard over `lib/` says what the tree holds; this says whether the rule
// can answer at all. It was written after the walls engine reported eleven
// isolated references as bare: the rule matched a span with a regular
// expression, and a regular expression closes at the first end mark, so an
// isolate inside an isolate ended the outer one early.
import 'package:flutter_test/flutter_test.dart';

import 'latin_refs_scan.dart';

/// A string the scanner would see, as `lib/` holds them: Arabic with Latin.
String _sentence(String body) => 'عدد الأسياخ $body في المقطع';

void main() {
  test('an isolate inside an isolate still counts as isolated', () {
    final String nested = _sentence('\u2066(\u2066fcu\u2069 و\u2066fy\u2069 25)\u2069');
    expect(stripIsolated(nested), isNot(contains('fcu')));
    expect(stripIsolated(nested), isNot(contains('fy')));
  });

  test('the escaped spelling nests the same way', () {
    const String nested = r'عدد الأسياخ \u2066(\u2066fcu\u2069 25)\u2069 في المقطع';
    expect(stripIsolated(nested), isNot(contains('fcu')));
  });

  test('an isolate over one reference leaves the next one bare', () {
    const String mixed = 'عدد الأسياخ \u2066fcu\u2069 و fy في المقطع';
    final String bare = stripIsolated(mixed);
    expect(bare, isNot(contains('fcu')));
    expect(bare, contains('fy'));
  });

  test('a closing mark with nothing open does not eat the rest', () {
    const String stray = 'عدد الأسياخ fy\u2069 و fcu في المقطع';
    final String bare = stripIsolated(stray);
    expect(bare, contains('fy'));
    expect(bare, contains('fcu'));
  });
}
