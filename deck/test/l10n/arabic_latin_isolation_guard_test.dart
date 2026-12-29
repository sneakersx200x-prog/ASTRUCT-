// A Latin run inside an Arabic sentence is laid out by the line's direction
// unless it is isolated: the brackets around it swap sides and the separator
// lands between the wrong two names. It happened on the crack card -
// «(f_cu · f_y)» printed with its opening bracket after the first name.
//
// The guard reads the library's own Arabic strings and counts the ones that
// carry a bracketed Latin group with no isolate around it. It is not a proof
// that every remaining one is wrong: the count is measured here, the cap below
// is that number, and it may only go down. A string built by interpolation
// cannot be decided from source, so it is counted and printed too.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');
final RegExp _isolated = RegExp(r'[\u2066\u2068][^\u2069]*[\u2069]');
final RegExp _bracketedLatin =
    RegExp(r'\([^)]{0,80}[A-Za-z][^)]{0,80}\)|\[[^\]]{0,80}[A-Za-z][^\]]{0,80}\]');
final RegExp _literal = RegExp(r"'([^'\\\n]{4,400})'");

void main() {
  test('a bracketed Latin group in an Arabic string is isolated', () {
    var offences = 0;
    var undecidable = 0;
    final worst = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      // An interpolated string cannot be decided from source: the value is
      // built at run time, and the guard says so instead of guessing.
      for (final m in RegExp(r"'[^'\n]*\$[^'\n]*'").allMatches(src)) {
        final lit = m.group(0)!;
        if (_arabic.hasMatch(lit) && RegExp(r'[A-Za-z]').hasMatch(lit)) {
          undecidable++;
        }
      }
      for (final m in _literal.allMatches(src)) {
        final lit = m.group(1)!;
        if (!_arabic.hasMatch(lit)) continue;
        if (!_bracketedLatin.hasMatch(lit.replaceAll(_isolated, ''))) continue;
        offences++;
        worst[f.path] = (worst[f.path] ?? 0) + 1;
      }
    }
    // Measured on this tree. The cap may only go down: a new un-isolated group
    // fails here until someone looks at it.
    const int kOffenceCap = 354;
    const int kUndecidableCap = 363;
    // ignore: avoid_print
    print('isolation guard: offences=$offences cap=$kOffenceCap '
        'undecidable=$undecidable cap=$kUndecidableCap');
    final top = worst.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in top.take(10)) {
      // ignore: avoid_print
      print('  ${e.value}  ${e.key}');
    }
    expect(undecidable, lessThanOrEqualTo(kUndecidableCap));
    expect(offences, lessThanOrEqualTo(kOffenceCap));
  });
}
