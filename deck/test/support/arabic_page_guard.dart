// What an Arabic page actually printed, read off the painted text.
//
// The language guards each watch one shape: `key_guard` reads the literals
// handed to `tr()`, and `note_keys_translated` reads the keys the engine passes.
// A sentence built in a builder and printed directly - `Text(someBuilder.basis)`
// - is neither, so it reaches an Arabic page in English and no guard sees it.
// That is not a guard that is broken; it is a guard watching two of three
// shapes, which is worse, because it reads as coverage.
//
// This watches the third shape and every other: it reads the paragraphs that
// were laid out, not the source that produced them.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

final RegExp _arabic = RegExp('[\u0621-\u064A]');

/// The words that carry a sentence rather than name a thing.
///
/// Latin is not the defect: a clause reference, a formula and a row of counts
/// are Latin by nature and belong on an Arabic page. Prose in the wrong
/// language is the defect, and prose is what these words mark. They are the
/// short words a sentence cannot do without, so a reference line carries almost
/// none of them and a sentence carries several.
const Set<String> _sentenceWords = <String>{
  'the', 'of', 'and', 'to', 'in', 'is', 'are', 'it', 'its', 'for', 'on', 'an',
  'as', 'at', 'by', 'or', 'if', 'no', 'so', 'not', 'this', 'that', 'with',
  'from', 'when', 'which', 'was', 'were', 'has', 'have', 'but', 'they',
  'there', 'their', 'would', 'should', 'could', 'into', 'than', 'then', 'them',
  'these', 'those', 'been', 'being', 'over', 'under', 'each', 'both', 'same',
  'only', 'also', 'more', 'most', 'such', 'what', 'where', 'while', 'yet',
  'every', 'any', 'all', 'one', 'two',
};

int _sentenceWordCount(String text) {
  final Iterable<Match> words = RegExp(r"[A-Za-z][A-Za-z']*").allMatches(text);
  return words.where((Match m) => _sentenceWords.contains(m.group(0)!.toLowerCase())).length;
}

int _wordCount(String text) =>
    RegExp(r'[A-Za-z]{4,}').allMatches(text).length;

/// A paragraph is prose when it is built out of sentence words, not when it is
/// written in Latin letters.
///
/// The threshold is where these six paragraphs separate, and they are the test
/// cases in `arabic_page_guard_test.dart`:
///   prose    'one verdict for every row it is checked on'                 4 words / 3 long
///   prose    'the width of a tie is not less than 1/20 of its clear span…' many
///   prose    'the row-by-row arrangement of the bars is not computed…'      many
///   not      'ECP 201-2012 · tables (7-1) (7-2) (7-3) (8-2-b)'             0 words / 1 long
///   not      'f_ct = … Eq [4-88]; t_v = 919 mm, eta = 1.4 from Table…'     1 word  / 2 long
///   not      '42 of 76 · 11 need an input · 23 not applicable'             3 words / 3 long
bool _isProse(String text) =>
    _sentenceWordCount(text) >= 4 && _wordCount(text) >= 3;

/// Every paragraph the page laid out, as the reader sees it.
List<String> _paragraphs(WidgetTester tester) => <String>[
  for (final Element e in find.byType(RichText).evaluate())
    (e.widget as RichText).text.toPlainText().trim(),
];

/// The English sentences an Arabic page printed.
///
/// A paragraph of at least [minLength] characters with no Arabic letter in it
/// is a sentence, not a symbol: `kN`, `M_w (kN.m)` and `6-2-4 p.6-16` are all
/// shorter than that or carry an Arabic letter beside them. Clause references
/// and Latin symbols inside an Arabic sentence are fine and are not returned.
///
/// Empty means the page speaks the language it is written in. The caller
/// asserts on the list so the failure prints the sentences themselves.
List<String> englishParagraphsOn(WidgetTester tester, {int minLength = 30}) =>
    <String>[
      for (final String text in _paragraphs(tester))
        if (text.isNotEmpty &&
            text.length >= minLength &&
            !_arabic.hasMatch(text) &&
            _isProse(text))
          text,
    ];

/// The paragraphs laid out shorter than the height their own text needs.
///
/// A card that clips its last line is a sentence the engineer cannot finish
/// reading. Empty means every paragraph got the room it asked for.
List<String> clippedParagraphs(WidgetTester tester) => <String>[
  for (final Element e in find.byType(RichText).evaluate())
    if (_isClipped(e)) (e.widget as RichText).text.toPlainText().trim(),
];

bool _isClipped(Element e) {
  final RenderParagraph p = e.renderObject! as RenderParagraph;
  if (p.hasSize == false) return false;
  return p.size.height + 0.5 < p.getMaxIntrinsicHeight(p.size.width);
}

/// Fails when the page printed an English sentence or clipped a paragraph.
///
/// [atLeastArabic] is the floor on how much the guard must have read: a page
/// that rendered nothing passes every scan, and a guard that examined nothing
/// proves nothing. Eight is where the census measured it: on a 360-wide phone
/// page laid out at 360x3000 the thinnest screen that does read (the plan page)
/// carries 9 Arabic paragraphs, and the number is a floor on reading, not a
/// claim about how much a page should say.
void expectArabicPage(WidgetTester tester, {int minLength = 30, int atLeastArabic = 8}) {
  final List<String> latin = englishParagraphsOn(tester, minLength: minLength);
  final List<String> clipped = clippedParagraphs(tester);
  final int arabic = _paragraphs(tester).where(_arabic.hasMatch).length;

  expect(arabic, greaterThanOrEqualTo(atLeastArabic),
      reason: 'the guard read $arabic Arabic paragraphs; it needs at least '
          '$atLeastArabic before its silence means anything');
  expect(latin, isEmpty,
      reason: '${latin.length} paragraphs print English on an Arabic page: '
          '$latin');
  expect(clipped, isEmpty,
      reason: '${clipped.length} paragraphs are laid out shorter than their '
          'own text needs, so their last line is cut: $clipped');
}
