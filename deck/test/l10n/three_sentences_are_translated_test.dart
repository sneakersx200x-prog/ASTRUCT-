// Three sentences the census found by rendering the Arabic page.
//
// The pages handed them to `tr()` and the dictionary had no entry, so each
// printed English on an Arabic screen. A guard that reads call sites sees the
// literal and cannot see the missing entry; the page can. These are the three
// it found on beams, tie beams and the results rows.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

const List<String> _sentences = <String>[
  'one verdict for every row it is checked on',
  'the width of a tie is not less than 1/20 of its clear span, subject to the '
      'slenderness limit of 6-7-1-3, and it need not exceed 450 mm. The design '
      'takes the tie as part of the resisting system, under 6-8',
  'the row-by-row arrangement of the bars is not computed in the engine yet: '
      'the schedule prints each bar as text, and the clear spacing is a '
      'distance between rows',
];

void main() {
  final RegExp arabic = RegExp('[\u0621-\u064A]');

  test('each of the three prints Arabic on an Arabic page', () {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    for (final String sentence in _sentences) {
      final String shown = tr(sentence);
      expect(shown, isNot(sentence),
          reason: 'the dictionary has no entry, so the page prints it as it '
              'stands: "$sentence"');
      expect(arabic.hasMatch(shown), isTrue,
          reason: 'the sentence prints without an Arabic letter: "$shown"');
    }
  });

  test('the tie beam keeps its clause reference in Latin digits', () {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    final String shown = tr(_sentences[1]);
    // The clause is a book reference: the reader opens 6-7-1-3 in the code, so
    // the number stays as the book prints it.
    expect(shown, contains('6-7-1-3'));
    expect(shown, contains('450'));
  });
}
