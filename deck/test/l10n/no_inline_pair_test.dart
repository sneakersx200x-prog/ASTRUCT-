// A screen that picks its own Arabic is a second dictionary beside the one
// table.
//
// lib/screens/walls_clause_guide_screen.dart carried fourteen `ar ? 'عربي' :
// 'English'` pairs. Every one of them drew the right words in both languages,
// so nothing looked broken - but the Arabic lived in the page and not in
// lib/l10n/l10n.dart, which means the key guard could not see it, a new screen
// could copy the pattern, and the two spellings of one sentence could drift
// apart with no test between them. The screen was translated and still wrong.
//
// The rule: a visible pair is chosen by the dictionary (tr) or by pickText, the
// one helper for a sentence the dictionary cannot hold because the engine built
// its numbers into it. A ternary on the language flag is neither.
//
// The flag is spelled `ar` in some files and `isAr` in others; the word
// boundary matters, or `linear ?` and `bar ?` would read as a language test.
//
// A locale code is not a sentence: `isAr ? 'ar' : 'en'` picks a value, and the
// font family beside it picks a face. The guard asks for an Arabic letter on
// the Arabic side, so those pass and only prose is refused.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Where a hand-rolled pair is a second dictionary: the layers that draw words.
const List<String> kUiRoots = <String>[
  'lib/screens/',
  'lib/splash/',
  'lib/widgets/',
  'lib/shell/',
];

final RegExp _pair =
    RegExp(r"\b(?:isAr|isArabic|arabic|ar)\b\s*\?\s*'([^']*)'");
final RegExp _arabicLetter = RegExp(r'[\u0621-\u064A]');

/// Pairs held out of the rule by name, each with the decision they wait on.
///
/// The guard fails if a listed pair disappears or is translated, so this is a
/// question on the record and not a permanent allowance: an entry that stays an
/// entry after its decision is a hole.
///
/// It held the start screen's two buttons for one commit. They read their
/// Arabic from the Directionality the parent gave the page while tr() read the
/// l10n global - two sources for one fact - and the Arabic goldens moved 0.31%
/// when they were converted. The screen now reads the dictionary and the test
/// sets the global the app sets, so the map is empty again.
const Map<String, Set<String>> kDeferred = <String, Set<String>>{};

/// Every hand-rolled pair in [src]: the Arabic side has a letter in it.
List<String> inlinePairs(String src) => <String>[
      for (final RegExpMatch m in _pair.allMatches(src))
        if (_arabicLetter.hasMatch(m.group(1)!)) m.group(0)!,
    ];

void main() {
  test('no page picks its own Arabic beside the dictionary', () {
    final List<String> hits = <String>[];
    int read = 0;
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (!kUiRoots.any((String r) => e.path.startsWith(r))) continue;
      read++;
      final String src = e.readAsStringSync();
      final Set<String> deferred = kDeferred[e.path] ?? const <String>{};
      for (final String p in inlinePairs(src)) {
        if (deferred.any(p.contains)) continue;
        hits.add('${e.path}: $p');
      }
    }
    expect(read, greaterThan(10), reason: 'the guard read almost no ui files');
    for (final MapEntry<String, Set<String>> e in kDeferred.entries) {
      final String src = File(e.key).readAsStringSync();
      for (final String ar in e.value) {
        expect(src.contains(ar), isTrue,
            reason: '${e.key} no longer holds "$ar": drop it from kDeferred');
      }
    }
    expect(
      hits,
      isEmpty,
      reason: 'a pair chosen in the page instead of the dictionary: put the '
          'English in lib/l10n/l10n.dart and read it through tr(), or use '
          'pickText for a sentence the engine built numbers into:\n'
          '${hits.join('\n')}',
    );
  });

  test('a locale code is not a pair, a sentence is', () {
    expect(inlinePairs("isAr ? 'ar' : 'en'"), isEmpty);
    expect(inlinePairs("fontFamily: isAr ? 'IBM Plex Sans Arabic' : 'Inter'"),
        isEmpty);
    expect(inlinePairs("isAr ? 'ابدأ' : 'Start'"), <String>["isAr ? 'ابدأ'"]);
    expect(inlinePairs("pickText('ابدأ', 'Start')"), isEmpty);
  });
}
