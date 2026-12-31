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
        if (text.isNotEmpty && text.length >= minLength && !_arabic.hasMatch(text))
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
/// proves nothing.
void expectArabicPage(WidgetTester tester, {int minLength = 30, int atLeastArabic = 20}) {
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
