// The sentences the plan's new tools print, and their Arabic, in the dictionary.
//
// `tr()` answers with the English when the key has no entry (`_ar[en] ?? en`),
// so a missing key is not a missing feature: it is an English sentence in the
// middle of an Arabic page, and it reads as a page nobody translated. A side
// file of keys was the old way round this while another change held the
// dictionary; the side file is gone, because nothing read it at run time and a
// list that is not the dictionary proves nothing about what the screen prints.
//
// This holds the dictionary itself to the sentences the canvas hands to `tr`,
// and holds each value to being Arabic rather than the key repeated.
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// The sentences the plan editor and the canvas hand to `tr`/`trf`, written
/// here as the bytes the code uses.
const List<String> _used = <String>[
  'a column stands where the grid crosses, and the grid is not entered: {0}',
  'a beam runs on the grid, and the grid is not entered: {0}',
  'the grid was taken from the drawing: edit it on the grid screen',
];

void main() {
  test('every sentence the new tools print has Arabic in the dictionary', () {
    for (final String s in _used) {
      final String ar = arOf(s);
      expect(ar, isNot(s), reason: 'no entry for: $s');
      expect(RegExp(r'[\u0600-\u06FF]').hasMatch(ar), isTrue,
          reason: 'the entry carries no Arabic: $s');
    }
  });

  test('a template and its entry are the same bytes', () {
    // A template is translated before its slots are filled, so a key that
    // differs from its entry by one word prints English and looks translated
    // in the source.
    expect(arOf('a column stands where the grid crosses, and the grid is not entered: {0}'),
        contains('{0}'));
    expect(arOf('a beam runs on the grid, and the grid is not entered: {0}'), contains('{0}'));
  });
}
