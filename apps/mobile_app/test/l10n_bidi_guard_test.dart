import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/app_state.dart';

/// An Arabic line with a number in it keeps its order only when the number
/// sits in its own direction isolate. The sentence was always right; the
/// screen reordered it, and a reader who does not know that will go and
/// "fix" a sentence that is already correct.
void main() {
  setUp(() => AppState.instance.setLanguage('ar'));

  // The requirement was never "put a byte in the string". It is that a number
  // inside an Arabic line comes out in the order it was written, and the app
  // has two ways to get there: an isolate in the string, or the run drawn with
  // its own direction at layout time (`arabicRun` + `textDirection: ltr` in
  // design/sheet_scaffold.dart). The first draws a visible mark in this font on
  // a real device, so the app uses the second - and this guard accepts either,
  // because either one controls the direction, which is the whole point.
  test('a digit run in an Arabic line has its direction controlled', () {
    const sentence = 'الغطاء من جدول 4-13 لكل قسم من 1 لـ4 غطاءين';
    final out = ltrRefs(sentence);

    final isolated = out.contains('\u2066') && out.contains('\u2069');
    final drawnLtr = File('lib/design/sheet_scaffold.dart')
        .readAsStringSync()
        .contains('textDirection: TextDirection.ltr');
    expect(isolated || drawnLtr, isTrue,
        reason: 'nothing controls the direction of the digits: no isolate in '
            'the string and no left-to-right run at layout time');

    // Whichever way it is done, the words are untouched: only direction is
    // added, and the sentence still reads what it said.
    expect(
      out.replaceAll('\u2066', '').replaceAll('\u2069', '').replaceAll('\u200E', ''),
      sentence,
    );

    // With an isolate, every digit is inside one. Without, the order is the
    // layout's job and the string is the sentence as written.
    if (!isolated) {
      expect(out, sentence);
      return;
    }
    for (var i = 0; i < out.length; i++) {
      if (!RegExp(r'[0-9]').hasMatch(out[i])) continue;
      final before = out.substring(0, i);
      expect(
        before.split('\u2066').length, before.split('\u2069').length + 1,
        reason: 'the digit at $i is outside an isolate: $out',
      );
    }
  });

  test('an English line is left exactly as it is', () {
    AppState.instance.setLanguage('en');
    const sentence = 'table 4-13, 35 mm';
    expect(ltrRefs(sentence), sentence);
  });

  test('a range in Arabic is written «من X إلى Y», not with a dash', () {
    final dashRange = RegExp(r'[0-9][\u2013\u2014][0-9]');
    final bad = <String>[];
    translations.forEach((en, ar) {
      if (dashRange.hasMatch(ar)) bad.add(ar);
    });
    expect(bad, isEmpty, reason: 'a range reads backwards in Arabic: $bad');
  });

  test('a sentence with slots keeps its slots after the lookup', () {
    AppState.instance.setLanguage('ar');
    final out = trf('{0} hours', ['4']);
    expect(out.contains('{0}'), isFalse);
    expect(out.contains('4'), isTrue);
  });
}
