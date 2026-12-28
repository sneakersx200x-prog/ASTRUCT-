import 'dart:io';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// No sentence is left in Latin on an Arabic screen.
///
/// A sentence that never reached the dictionary prints in English inside an
/// Arabic page, and it is the one failure a reader sees at once and cannot
/// describe: the app looks half translated. A word is not a sentence and is
/// allowed - kN, mm, f_cu, Ld, a bar call, a product name - so the rule is a
/// run of four Latin words of two letters or more. Nothing in the dictionary is
/// a four-word Latin run today; the guard is there for the next one.
///
/// The two lists walked are the two places a sentence is printed from code
/// rather than from a screen's own key: the nav, which every screen shows, and
/// the painters, whose strings are drawn into a picture and so cannot be found
/// by reading a screen.
final RegExp _latinSentence = RegExp(r'\b[A-Za-z]{2,}(?:\s+[A-Za-z]{2,}){3,}\b');

/// Every string literal handed to tr() or trf() in [dir], as the source wrote
/// it. A literal built with an interpolation is skipped: the number in it is
/// filled at the call site.
List<String> _literals(String dir) {
  final List<String> out = <String>[];
  final RegExp call = RegExp(r'(?<![\w.])(?:tr|trf)\(\s*((?:\x27(?:[^\x27\\]|\\.)*\x27\s*)+)');
  final RegExp piece = RegExp(r"\x27((?:[^\x27\\]|\\.)*)\x27");
  for (final FileSystemEntity e in Directory(dir).listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    final String source = e.readAsStringSync();
    for (final RegExpMatch m in call.allMatches(source)) {
      final String literal = piece.allMatches(m.group(1)!).map((RegExpMatch p) => p.group(1)!).join();
      if (literal.contains(r'$')) continue;
      out.add(literal);
    }
  }
  return out;
}

void main() {
  test('no nav label is a Latin sentence', () {
    final List<String> offenders = <String>[];
    final List<String> labels = <String>[
      for (final NavGroup g in Nav.groups) g.en,
      for (final NavItem i in Nav.all) i.en,
    ];
    for (final String label in labels) {
      final String ar = translations[label] ?? label;
      final RegExpMatch? m = _latinSentence.firstMatch(ar);
      if (m != null) offenders.add('$label -> ${m.group(0)}');
    }
    expect(offenders, isEmpty,
        reason: 'a nav label is still an English sentence in Arabic:\n${offenders.join('\n')}');
  });

  test('no painter string is a Latin sentence in Arabic', () {
    final List<String> offenders = <String>[];
    for (final String key in _literals('lib/painters')) {
      final String ar = translations[key] ?? key;
      final RegExpMatch? m = _latinSentence.firstMatch(ar);
      if (m != null) offenders.add('$key -> ${m.group(0)}');
    }
    expect(offenders, isEmpty,
        reason: 'a string drawn into a picture is still English:\n${offenders.join('\n')}');
  });

  test('no dictionary value is a Latin sentence', () {
    final List<String> offenders = <String>[];
    for (final MapEntry<String, String> e in translations.entries) {
      final RegExpMatch? m = _latinSentence.firstMatch(e.value);
      if (m != null) offenders.add('${e.key} -> ${m.group(0)}');
    }
    expect(offenders, isEmpty,
        reason: 'an Arabic value is carrying an English sentence:\n${offenders.join('\n')}');
  });

  test('the sentence rule reads a sentence and leaves a symbol alone', () {
    expect(_latinSentence.hasMatch('Engineering Formula Library'), isFalse);
    expect(_latinSentence.hasMatch('RC Design Suite · ECP 203 / 2025'), isFalse);
    expect(_latinSentence.hasMatch('M cap sc x'), isFalse);
    expect(_latinSentence.hasMatch('φ16 @ 200 mm, As = 1200 mm2'), isFalse);
    expect(_latinSentence.hasMatch('the bar is anchored straight'), isTrue);
  });
}
