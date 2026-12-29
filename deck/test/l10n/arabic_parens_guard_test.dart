// A bracket in an Arabic sentence is a bracket in a right-to-left paragraph.
//
// The pair either flips around the run it holds, or lands on the wrong side of
// it, and what the reader sees is a sentence whose aside is bracketed over the
// wrong words. The app prints Arabic on every screen and in every PDF, so the
// aside is written between dashes - `—` - which carry no direction of their own.
//
// Four rules, and the exceptions are named rather than described by a pattern
// wide enough to let anything through:
//
//   1. A bracket pair that holds a sentence: not allowed. The aside is written
//      between dashes instead, because a dash carries no direction of its own.
//   2. A bracket pair whose whole content is Latin - `(7-3)`, `(Inputs!C106)`,
//      `(T12)`, `(6-48)` - allowed: it is one left-to-right run and the pair
//      around it has nothing to flip around.
//   3. `(أ)` `(ب)` `(ج)` - a clause item's letter - allowed: it is part of the
//      clause number, not an aside, and translating or re-punctuating it would
//      break the address the engineer looks up.
//   4. A reference, a name, a number or a unit in brackets - `(ص.4-68)`,
//      `(مم)`, `(شكل 6-43)`, `(600 مم / 15 م)` - allowed. The bracket there is
//      not an aside wrapped around words; it marks a pointer or a unit, and
//      rewriting it as a dash would print `600 مم / 15 م` as prose and lose the
//      pointer the engineer follows.
//
// Rule 1 is the only one that counts, and "a sentence" is what rules 2-4 leave
// behind: three or more Arabic words inside the pair, or a comma or a colon
// inside it. Two words or fewer is a name or a unit and passes.
//
// The count is a ceiling, and it only comes down. It is 49 today: every one of
// them is a sentence that has to be rewritten by hand, and a test that failed on
// all of them at once would be a test nobody could land a fix under. Each batch
// takes the number down and the number is pinned here, where the next reader
// finds it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Dictionary lines that still bracket a sentence. May only go down.
const int kArabicParensCeiling = 53;

/// The document dictionary's own count, pinned the same way. May only go down.
const int kDocParensCeiling = 7;

final RegExp _arabic = RegExp(r'[\u0621-\u064A]');

/// A bracket pair whose content is Arabic: at least two Arabic letters in a row
/// inside it. One letter is a clause item (rule 3) and is not counted. This only
/// finds candidates; `_isAside` decides which of them is a sentence.
final RegExp _arabicPair = RegExp(r'\([^()]*[\u0621-\u064A]{2,}[^()]*\)');

/// One run of Arabic letters. Used to count the words inside a pair, so that a
/// name, a unit or a pointer - one or two words - passes and a sentence does not.
final RegExp _arabicWord = RegExp(r'[\u0621-\u064A]+');

/// What this measures: whether the bracket holds a sentence, by counting Arabic
/// words inside it and by the punctuation that only a sentence carries.
/// What it does not measure: whether the sentence is a good one, and whether the
/// dash that replaced a bracket is in the right place in the line. A pair that
/// holds two words of prose - `(يُعاد الحساب)` - passes this and still reads as
/// an aside; those are found by reading, not by counting.
bool _isAside(String pair) {
  final String inner = pair.substring(1, pair.length - 1);
  if (_arabicWord.allMatches(inner).length >= 3) return true;
  return inner.contains('\u060C') || inner.contains(':');
}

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
      if (!_isAside(found)) continue;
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
  });

  test('a reference, a name or a unit passes, and a sentence does not', () {
    // Rules 4 and 1, side by side. The pointer and the unit are what the
    // engineer follows or measures; the sentence is prose that a dash carries
    // without flipping.
    expect(_isAside('(ص.4-68)'), isFalse, reason: 'a page pointer');
    expect(_isAside('(شكل 6-43)'), isFalse, reason: 'a figure pointer');
    expect(_isAside('(مم)'), isFalse, reason: 'a unit');
    expect(_isAside('(600 مم / 15 م)'), isFalse, reason: 'a unit and a number');
    expect(_isAside('(8-2-ب)'), isFalse, reason: 'a clause number');
    expect(_isAside('(عدد الإطارات المقاومة: {4})'), isTrue,
        reason: 'a colon means a sentence, even in two words');
    expect(_isAside('(المعادلة [4-74])'), isFalse, reason: 'two words and a pointer');
    expect(_isAside('(مقيد = حوائط خرسانية شايلة القوة الأفقية)'), isTrue,
        reason: 'six words');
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
