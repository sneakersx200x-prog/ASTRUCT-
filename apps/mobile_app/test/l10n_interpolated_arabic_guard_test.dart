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
    // The units that are symbols, not words: a literal made only of these and
    // a number is a measurement, not a sentence.
    const unitWords = {'م', 'م²', 'م³', 'كجم', 'طن', 'عدد'};

    final offenders = <String>[];
    final literal = RegExp(r"""'((?:[^'\\\n]|\\.)*)'""");
    final arabicWord = RegExp(r'[\u0600-\u06FF]{2,}');

    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      final lines = src.split('\n');
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        // A sentence that runs over several lines starts with a fragment, so
        // the field that owns it is above - however far above. The nearest
        // field name going backwards is the one this literal belongs to.
        String? owner;
        for (var j = i; j >= 0 && j > i - 40; j--) {
          final m = RegExp(r'(\w+)(Ar|En):').allMatches(lines[j]).toList();
          if (m.isEmpty) continue;
          owner = '${m.last.group(1)}${m.last.group(2)}';
          break;
        }
        if (!line.contains(r'${')) continue;
        for (final m in literal.allMatches(line)) {
          final body = m.group(1)!;
          if (!body.contains(r'${')) continue;
          // A deliberate twin is the app's own two-language pair, written side
          // by side and chosen by `pickText`: it has both keys, in the code,
          // and the pair is the point.
          //
          // The exemption is the pattern, not a suffix: a field named `XAr`
          // whose `XEn` is in the same file is a pair, whatever X is called.
          // Matching `Ar:` alone would let a `labelAr` with no English beside
          // it pass, which is the defect this guard exists for.
          if (owner != null && owner.endsWith('Ar')) {
            final twin = '${owner.substring(0, owner.length - 2)}En:';
            if (src.contains(twin)) continue;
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

    // A ratchet, not a wall. The tree holds 375 of these - 467 before the
    // deliberate `noteAr`/`noteEn` twins were taken out of the count (a twin
    // written beside its English is a pair, not text with no key), 440 before a
    // sentence running over several lines was traced back to the field that
    // names it, and 387 before the search went far enough up to find it - and
    // they are the same
    // defect one file at a time; a test that goes red on all of them today is a
    // test somebody switches off. The dashboard - the first screen the man
    // opens - is at zero, and the total only goes down: lower the ceiling in
    // the same commit that removes any.
    const ceiling = 375;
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
