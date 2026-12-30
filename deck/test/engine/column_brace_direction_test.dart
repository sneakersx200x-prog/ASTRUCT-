// The bracing question is asked per direction, and the row says which answer
// it used and which one it is still waiting for.
//
// A building is braced by the walls that carry the horizontal force in that
// direction, and it can have them in X and not in Y. One H0 is used about both
// axes today, so the pair is reduced to the longer one - and the row says so,
// because an engineer who knows his building has walls in X reads "unbraced"
// as the app being wrong unless the row tells him which direction it means.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/l10n/l10n.dart';
import '../fixtures/cover_fixture.dart';

ColumnsConfig _config({
  BraceState x = BraceState.unknown,
  BraceState y = BraceState.unknown,
  bool conditions = false,
}) => ColumnsConfig(coverMm: testCoverMm, 
  fcu: 30,
  fy: 420,
  braceX: x,
  braceY: y,
  braceWallsConcrete: conditions,
  braceSymmetric: conditions,
  braceNoLargeOpenings: conditions,
  braceNoSuddenStiffness: conditions,
  braceUniformLoads: conditions,
);

void main() {
  test('braced in X and unbraced in Y is designed on the unbraced state, and '
      'the row says why', () {
    final ColumnsConfig c = _config(
      x: BraceState.braced,
      y: BraceState.unbraced,
      conditions: true,
    );
    expect(c.braceResolved, BraceState.unbraced);
    expect(c.isBraced, isFalse);
    final String note = c.braceNote ?? '';
    expect(note, contains('X'));
    expect(note, contains('Y'));
    expect(note, contains('designed on the unbraced'));
  });

  test('a direction nobody answered keeps the design unknown, and the note '
      'names the direction and what to answer', () {
    final ColumnsConfig c =
        _config(x: BraceState.unknown, y: BraceState.unbraced);
    expect(c.braceResolved, BraceState.unknown);
    final String note = c.braceNote ?? '';
    expect(note, contains('not stated in direction X'));
    expect(note, contains('say whether the building is braced'));
  });

  test('braced in both directions, with the conditions confirmed, is braced '
      'and carries no note', () {
    final ColumnsConfig c = _config(
      x: BraceState.braced,
      y: BraceState.braced,
      conditions: true,
    );
    expect(c.braceResolved, BraceState.braced);
    expect(c.braceNote, isNull);
    expect(c.lambdaLimit, 15);
  });

  test('a braced claim without the five conditions is still unknown, and the '
      'cap is not filled in with the unbraced one', () {
    final ColumnsConfig c = _config(x: BraceState.braced, y: BraceState.braced);
    expect(c.braceResolved, BraceState.unknown);
    // null, not false: the building is neither braced nor unbraced, and the
    // old `isFalse` was the unbraced table standing in for the missing answer.
    expect(c.isBraced, isNull);
    expect(c.lambdaLimit, isNull);
  });

  test('every English sentence the screen shows carries no Arabic, and every '
      'Arabic one carries no English word', () {
    // A sentence that names an Arabic table inside an English clause came back
    // from the merge as a run of text with two scripts in it, and the bidi
    // reordering broke it on a phone. One language per sentence: the English
    // template holds no Arabic letters, and the Arabic entry holds no Latin
    // word. A single Latin letter (X, Y) or a clause number (6-10-1-a) is a
    // symbol, not a word, and is allowed on either side.
    final List<String> english = <String>[
      kEffectiveLengthUnstated,
      kEffectiveLengthDash,
      kEffectiveLengthTopNotInTable,
      kEffectiveLengthBottomNotInTable,
      kEffectiveLengthManualInvalid,
      kEffectiveLengthBelowTable,
      kEffectiveLengthTableBraced,
      kEffectiveLengthTableUnbraced,
      kEffectiveLengthManual,
      kBraceNoteUnstatedOne,
      kBraceNoteFold,
    ];
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final RegExp latinWord = RegExp(r'[A-Za-z]{3,}');
    for (final String text in english) {
      expect(arabic.hasMatch(text), isFalse, reason: text);
      expect(translations.containsKey(text), isTrue,
          reason: 'no Arabic entry: $text');
      final String ar = translations[text]!;
      expect(latinWord.hasMatch(ar), isFalse,
          reason: 'an English word inside the Arabic: $ar');
    }
  });

  test('the bracing note names the direction it is waiting for', () {
    final ColumnsConfig one =
        _config(x: BraceState.unknown, y: BraceState.unbraced);
    expect(one.braceNoteKey, kBraceNoteUnstatedOne);
    expect(one.braceNoteArgs, <String>['X']);
    expect(one.braceNote, contains('direction X'));
    expect(one.braceNote, isNot(contains('direction Y')));

    final ColumnsConfig both = _config();
    expect(both.braceNoteKey, kBraceNoteUnstatedBoth);
    expect(both.braceNoteArgs, <String>['X', 'Y']);
    expect(both.braceNote, contains('directions X and Y'));
  });

  test('the two directions registered and different: the card appears, and it '
      'says which state the column was designed on', () {
    // The case the card used to lose: both directions answered, and the answers
    // disagree. Nothing was unknown, so the unstated sentence did not apply -
    // and the row went quiet on a column designed on the longer of the two.
    final ColumnsConfig c = _config(
      x: BraceState.braced,
      y: BraceState.unbraced,
      conditions: true,
    );
    expect(c.braceNoteKey, kBraceNoteFold);
    expect(c.braceNoteArgs, <String>['braced', 'unbraced', 'unbraced']);
    // The page fills the slots with the dictionary's own words for the two
    // states, so the sentence is Arabic on an Arabic page without carrying an
    // English word inside it.
    expect(translations['braced'], 'مقيد');
    expect(translations['unbraced'], 'غير مقيد');
    final String template = translations[c.braceNoteKey!]!;
    final String sentence = fillSlots(template, <String>[
      for (final String a in c.braceNoteArgs) translations[a]!,
    ]);
    expect(sentence, contains('غير مقيد'));
    expect(sentence, contains('مقيد في X'));
  });

  test('the two directions registered and equal: no card at all', () {
    final ColumnsConfig c = _config(
      x: BraceState.unbraced,
      y: BraceState.unbraced,
    );
    expect(c.braceNoteKey, isNull);
    expect(c.braceNote, isNull);
  });
}
