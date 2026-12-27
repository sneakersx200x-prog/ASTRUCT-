// A test that runs a screen in Arabic and then looks for an English string is
// looking for something the screen is right not to print.
//
// `arabic_digits_fields_test` searched for 'THE GRID' on a screen that renders
// `tr('THE GRID')` - «الشبكة» - and failed on a translation that was working.
// The screen was right and the test was asking the wrong question, which is the
// most expensive kind of red: it looks like a broken screen and it costs a
// reading of the screen to find out it is not.
//
// The rule this enforces: a file that sets the language to Arabic and then
// searches for an all-caps English literal is either testing a string that is
// not translated, or testing the wrong thing. Both are worth a line in a list.
//
// The nine below are the list as it stands. A new one fails by name; deleting a
// line is how the list shrinks. It only shrinks.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// file -> how many all-caps English lookups it makes while in Arabic.
///
/// Both files also switch to English for part of their run, so some of these
/// may be the English half. They are here because nobody has read them yet, not
/// because they are known to be right.
const Map<String, int> untriaged = {
  'test/layout_screen_golden_test.dart': 8,
  'test/start_screen_test.dart': 1,
};

final _englishLiteral = RegExp(r"find\.text\('([A-Z][A-Z0-9 /·\-]{2,})'\)");

void main() {
  test('no test searches English text on a screen set to Arabic', () {
    final offenders = <String>[];
    final counts = <String, int>{};
    for (final f in Directory('test').listSync().whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (!src.contains("setLanguage('ar')")) continue;
      final hits = _englishLiteral.allMatches(src).length;
      if (hits == 0) continue;
      final rel = f.path.replaceAll('\\', '/');
      counts[rel] = hits;
      if (untriaged[rel] != hits) {
        offenders.add('$rel: $hits English lookups in an Arabic run '
            '(the list says ${untriaged[rel] ?? 0})');
      }
    }
    // The list only shrinks: a file that is clean now comes off it.
    for (final e in untriaged.entries) {
      if (!counts.containsKey(e.key)) {
        offenders.add('${e.key}: no longer searches English in Arabic - '
            'delete its line');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
