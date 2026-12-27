// Arabic copy that is written, not typed: a letter held down, a tatweel left
// inside a word, two spaces where one belongs. The reader forgives a missing
// translation; he does not forgive text that looks like nobody read it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Arabic copy has no held letters, tatweels or double spaces', () {
    final source = File('lib/l10n.dart').readAsStringSync();
    final value = RegExp(r"^  '(?:[^'\\]|\\.)*': '(.*)',$", multiLine: true);
    final held = RegExp(r'([\u0621-\u064A])\1\1');
    // A kashida that joins a prefix to a Latin token - «الـQup», «لـ٣٠» - is
    // how the app writes a prefix on a symbol. A tatweel with an Arabic letter
    // on both sides is inside a word, and that is a typo.
    final tatweel = RegExp('[\u0621-\u064A]\u0640[\u0621-\u064A]');
    // The separator between two fields is « · » with its own spaces; two
    // spaces anywhere else are a typo.
    final doubleSpace = RegExp('[\u0621-\u064A]  [\u0621-\u064A]');

    final problems = <String>[];
    for (final m in value.allMatches(source)) {
      final s = m.group(1)!;
      for (final e in {
        'held letter': held,
        'tatweel': tatweel,
        'double space': doubleSpace,
      }.entries) {
        if (e.value.hasMatch(s)) {
          problems.add('${e.key}: $s');
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
