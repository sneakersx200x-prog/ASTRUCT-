// A bracket in an Arabic sentence is a bracket in a right-to-left paragraph.
//
// The pair either flips around the run it holds, or lands on the wrong side of
// it, and what the reader sees is a sentence whose aside is bracketed over the
// wrong words. The app prints Arabic on every screen and in every PDF, so the
// aside is written between dashes - `—` - which carry no direction of their own.
//
// Three rules, and the exceptions are named rather than described by a pattern
// wide enough to let anything through:
//
//   1. Arabic letters inside a bracket pair: not allowed.
//   2. A bracket pair whose whole content is Latin - `(7-3)`, `(Inputs!C106)`,
//      `(T12)`, `(6-48)` - allowed: it is one left-to-right run and the pair
//      around it has nothing to flip around.
//   3. `(أ)` `(ب)` `(ج)` - a clause item's letter - allowed: it is part of the
//      clause number, not an aside, and translating or re-punctuating it would
//      break the address the engineer looks up.
//
// The count is a ceiling, and it only comes down. It is 104 today: every one of
// them is a sentence or a unit that has to be rewritten by hand, and a test that
// failed on all 114 at once would be a test nobody could land a fix under. Each
// batch takes the number down and the number is pinned here, where the next
// reader finds it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Dictionary lines that still bracket Arabic. May only go down.
const int kArabicParensCeiling = 104;

/// The document dictionary's own count, pinned the same way. May only go down.
const int kDocParensCeiling = 28;

final RegExp _arabic = RegExp(r'[\u0621-\u064A]');

/// A bracket pair whose content is Arabic: at least two Arabic letters in a row
/// inside it. One letter is a clause item (rule 3) and is not counted.
final RegExp _arabicPair = RegExp(r'\([^()]*[\u0621-\u064A]{2,}[^()]*\)');

/// A clause item's letter on its own: (أ), (ب), (ج) ... the print's own marking.
final RegExp _itemLetter = RegExp(r'^\(\s*[\u0621-\u064A]\s*\)$');

/// Lines of the dictionary that bracket Arabic, one per line, as `line: text`.
/// The line with its escapes resolved and its isolate marks removed.
String _clean(String raw) => raw
    .replaceAll(r'\u2066', '\u2066')
    .replaceAll(r'\u2068', '\u2068')
    .replaceAll(r'\u2069', '\u2069')
    .replaceAll('\u2066', '')
    .replaceAll('\u2068', '')
    .replaceAll('\u2069', '');

List<String> bracketedArabic(String path) {
  final List<String> out = <String>[];
  if (!File(path).existsSync()) return out;
  final List<String> lines = File(path).readAsLinesSync();
  for (int i = 0; i < lines.length; i++) {
    // The line as the compiler reads it, with the bidi marks taken out. An
    // isolate is formatting, not text: counted as part of the brackets it made
    // the number move whenever someone isolated a group, and a guard whose
    // number moves for a fix it never asked about is a guard nobody trusts.
    final String line = _clean(lines[i]);
    if (!line.trimLeft().startsWith("'")) continue;
    for (final RegExpMatch m in _arabicPair.allMatches(line)) {
      final String found = m.group(0)!;
      if (_itemLetter.hasMatch(found)) continue;
      if (!_arabic.hasMatch(found)) continue;
      out.add('${i + 1}: ${found.trim()}');
      break;
    }
  }
  return out;
}

void main() {
  test('the Arabic dictionary brackets no Arabic, and the count only comes down', () {
    final List<String> hits = bracketedArabic('lib/l10n/l10n.dart');
    expect(hits.length, lessThanOrEqualTo(kArabicParensCeiling),
        reason: 'the dictionary brackets Arabic on ${hits.length} lines against a '
            'ceiling of $kArabicParensCeiling. Write the aside between dashes, or '
            'write it as its own sentence. The first ones:\n'
            '${hits.take(15).join('\n')}');
  });

  test('a clause item letter is not an aside', () {
    // The exception is a letter alone in the pair, and it is the print's own
    // marking of a clause item. It is not Arabic prose and it must not count.
    expect(_itemLetter.hasMatch('(أ)'), isTrue);
    expect(_itemLetter.hasMatch('(ب)'), isTrue);
    expect(_itemLetter.hasMatch('(شكل 6-43)'), isFalse);
    expect(_arabicPair.hasMatch('(7-3)'), isFalse,
        reason: 'a Latin number in brackets is one left-to-right run');
    expect(_arabicPair.hasMatch('(Inputs!C106)'), isFalse);
    // A unit in brackets is the rule too: `قطر الخازوق (مم)` prints as
    // `قطر الخازوق، مم`. It is the second batch, and it is counted.
    expect(_arabicPair.hasMatch('(مم)'), isTrue);
    expect(_arabicPair.hasMatch('(شكل 6-43)'), isTrue);
  });

  test('the report and the PDF read the same rule', () {
    // The document dictionary is a second file with the same job. It is counted
    // the same way, and its own ceiling is not raised by this one: if the count
    // there is zero today, it stays zero.
    final List<String> hits = bracketedArabic('lib/report/doc_l10n.dart');
    expect(hits.length, lessThanOrEqualTo(kDocParensCeiling),
        reason: 'the document dictionary brackets Arabic on ${hits.length} lines '
            'against a ceiling of $kDocParensCeiling:\n${hits.take(10).join('\n')}');
  });
}
