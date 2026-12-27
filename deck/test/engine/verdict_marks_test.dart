// Seven states, seven shapes.
//
// A screen that paints a pass green and a failure red has said two things and
// hidden five: "the code is silent", "the engine does not check it", "nothing
// was computed", "the engineer has to answer" and "this check is not for this
// element" are five different facts, and none of them is a failure.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/source_ref.dart';

void main() {
  test('the seven verdicts have seven distinct marks', () {
    final marks = CheckVerdict.values.map((v) => v.mark).toList();
    expect(marks.length, 7);
    expect(marks.toSet().length, 7);
    for (final m in marks) {
      expect(m.trim(), isNotEmpty);
      // one glyph, not a word: a word in a cell is a word nobody translated
      expect(m.runes.length, lessThanOrEqualTo(2));
    }
  });

  test('and each still has its own label in both languages', () {
    final en = CheckVerdict.values.map((v) => v.label()).toList();
    currentLanguage = 'en';
    final en2 = CheckVerdict.values.map((v) => v.label()).toList();
    currentLanguage = 'ar';
    final ar = CheckVerdict.values.map((v) => v.label()).toList();
    currentLanguage = 'en';
    expect(en.length, 7);
    expect(en2.toSet().length, 7);
    expect(ar.toSet().length, 7);
    for (var i = 0; i < 7; i++) {
      expect(ar[i], isNot(en2[i]));
    }
  });

  test('a note carried as a key prints in the reader\'s language', () {
    const s = SourceRef.office(
      'the code is silent on a plain-concrete layer: chapters 1-9 were mapped and none is about plain concrete. Sized as site practice, not as a code check',
    );
    currentLanguage = 'en';
    expect(s.line, contains('plain concrete'));
    currentLanguage = 'ar';
    expect(s.line, contains('الخرسانة العادية'));
    currentLanguage = 'en';
  });

  test('a clause reference is never translated: it is an address', () {
    const s = SourceRef.code('6-11-3-2-2-هـ', page: '6-108');
    currentLanguage = 'ar';
    expect(s.referenceText, '6-11-3-2-2-هـ');
    expect(s.line, contains('6-11-3-2-2-هـ'));
    currentLanguage = 'en';
  });
}
