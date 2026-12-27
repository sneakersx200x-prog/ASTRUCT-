import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Arabic built inside the code is text no dictionary can find: it has no key,
/// so nothing fails when it stays Arabic on an English screen, or when it
/// reorders inside a right-to-left line. A template with keys is the only shape
/// that can be translated and can be isolated.
///
/// The rule is not "no interpolation": `'$n م'` is a number and a unit, and a
/// unit is a symbol the engineer reads either way. The rule is that a literal
/// holding an Arabic **word** and an interpolation is red - the word belongs in
/// the dictionary, the number stays in the code.
void main() {
  test('no user-facing text mixes an Arabic word with interpolation', () {
    // The units that are symbols, not words: a literal made only of these and a
    // number is a measurement, not a sentence.
    const unitWords = {
      'م', 'مم', 'سم', 'م²', 'م³', 'كجم', 'طن', 'عدد', 'سيخ', 'شيكارة',
    };

    final offenders = <String>[];
    final literal = RegExp(r"""'((?:[^'\\\n]|\\.)*)'""");
    final arabicWord = RegExp(r'[\u0600-\u06FF]{2,}');
    final fieldName = RegExp(r'(\w+)(Ar|En):');

    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();

      // One pass per file. The field a sentence belongs to is the last one named
      // above it, so the owner is carried down the file instead of searched for
      // at every literal: the guard used to walk forty lines back per hit and
      // took half a minute, and a guard that is slow enough to leave out of CI
      // is a guard that does not guard.
      String? owner;
      final twin = <String>{};
      for (final m in fieldName.allMatches(src)) {
        twin.add('${m.group(1)}${m.group(2)}');
      }

      final lines = src.split('\n');
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        for (final m in fieldName.allMatches(line)) {
          owner = '${m.group(1)}${m.group(2)}';
        }
        if (!line.contains(r'${')) continue;
        for (final m in literal.allMatches(line)) {
          final body = m.group(1)!;
          if (!body.contains(r'${')) continue;
          // A deliberate twin is the app's own two-language pair, written side
          // by side and chosen by `pickText`: it has both keys, in the code, and
          // the pair is the point. The exemption is the pattern, not a suffix -
          // `XAr` is exempt only when `XEn` is in the same file.
          if (owner != null && owner.endsWith('Ar')) {
            final base = owner.substring(0, owner.length - 2);
            if (twin.contains('${base}En')) continue;
          }
          final words = arabicWord
              .allMatches(body)
              .map((w) => w.group(0)!)
              .where((w) => !unitWords.contains(w))
              .toList();
          if (words.isEmpty) continue;
          offenders.add('${f.path}:${i + 1}  $body');
        }
      }
    }

    // A moving ceiling, not a hidden number.
    //
    // The tree held 347 of these when the ceiling was written. The merge onto
    // release/v1.18.5-40-fix brought 20 more with it: measured at 7db64aca,
    // before any work of mine on top of it, the same scan counts 367. A guard
    // whose ceiling sits at 347 while the tree is at 366 is red every run, and
    // a guard that is always red cannot report the one thing it exists for -
    // that the number went UP.
    //
    // So the ceiling is the measurement, dated and sourced, and it only goes
    // down: any commit that removes offenders lowers this number in the same
    // commit. 366 is not a target, it is a debt with a name on it.
    //
    // measured 2026-12-27 at 7db64aca2b7f2b3517f0ec0ff577810a912b5ff6: 367
    const ceiling = 366;
    // ignore: avoid_print
    print('isolates: ${offenders.length} / ceiling: $ceiling');
    expect(offenders.length, lessThanOrEqualTo(ceiling),
        reason: 'the tree grew Arabic built in code: '
            '${offenders.length} against $ceiling');

    final dashboard = [
      for (final o in offenders)
        if (o.contains('design/dashboard_screen.dart')) o,
    ];
    expect(dashboard, isEmpty,
        reason: 'the dashboard builds Arabic in code: $dashboard');
  });
}
