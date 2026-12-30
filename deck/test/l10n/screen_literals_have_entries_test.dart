// The dictionary test next door checks a hand-written list, so it cannot see a
// line a screen composes out of pieces: «No design: قسم التعرض …» passed every
// whole-sentence check while printing half its words in English.
//
// What this measures: every single-line string literal the screens hand to
// tr()/_ar() that reads as words (two or more runs of two letters or more) has
// an entry in the map, so tr() cannot fall back to the English.
// What it does not measure: literals built by interpolation or concatenation
// across lines (the ones that carry {0}), and whether the Arabic reads well.
import 'dart:io';

import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every literal a screen translates has an entry', () {
    final RegExp call = RegExp(r"(?:tr|_ar)\(\s*'((?:[^'\\]|\\.)*)'\s*\)");
    final List<String> missing = <String>[];
    for (final File f in Directory('lib/screens')
        .listSync(recursive: true)
        .whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final String src = f.readAsStringSync();
      for (final RegExpMatch m in call.allMatches(src)) {
        // The source writes some characters as escapes (\u00b7 for the middle
        // dot), and the map is keyed on the runtime string, so the escape has to
        // be decoded before the lookup or a translated label reads as missing.
        final String key = m
            .group(1)!
            .replaceAll(r"\'", "'")
            .replaceAllMapped(RegExp(r'\\u([0-9a-fA-F]{4})'),
                (Match e) => String.fromCharCode(int.parse(e.group(1)!, radix: 16)));
        if (key.trim().isEmpty) continue;
        // A symbol is not a word: R_A, P_u, M1, L/t and c/d have no entry and
        // must not have one. Two or more letter runs is what a sentence looks
        // like, and that is the line this guard draws.
        final int words = RegExp(r'[A-Za-z]{2,}').allMatches(key).length;
        if (words < 2) continue;
        if (arOf(key) == key) missing.add('${f.path}: $key');
      }
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
  });
}
