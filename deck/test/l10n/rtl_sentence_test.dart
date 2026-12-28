import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// `rtlSentence` and `latinItem` have a consumer: `seismic_screen.dart`, which
/// draws the engine's Arabic sentences and the printed item letters on a page
/// whose direction the interface chooses. A function with no consumer is dead
/// code, so these two arrived with that screen and are checked here.
void main() {
  group('rtlSentence', () {
    test('an Arabic sentence is opened and closed with the direction marks', () {
      final String out = rtlSentence('المناطق الزلزالية');
      expect(out.startsWith('\u2067'), isTrue, reason: 'no right-to-left mark at the start');
      expect(out.endsWith('\u2069'), isTrue, reason: 'no pop directional mark at the end');
      expect(out.contains('المناطق الزلزالية'), isTrue);
    });

    test('a Latin sentence is left alone', () {
      expect(rtlSentence('Seismic zones'), 'Seismic zones');
    });

    test('an empty string stays empty', () {
      expect(rtlSentence(''), '');
    });

    test('a sentence already marked is not marked twice', () {
      final String once = rtlSentence('البند (8-2-1)');
      final String twice = rtlSentence(once);
      expect(twice, once);
      expect('\u2067'.allMatches(twice).length, 1);
    });

    test('the Latin run inside the sentence keeps its own isolation', () {
      final String out = rtlSentence('البند (8-2-1)');
      expect(out, contains(ltrRefs('8-2-1')));
    });
  });

  group('latinItem', () {
    test('every printed item letter reads in the Latin alphabet', () {
      expect(latinItem('أ'), 'a');
      expect(latinItem('ب'), 'b');
      expect(latinItem('ج'), 'c');
      expect(latinItem('د'), 'd');
      expect(latinItem('هـ'), 'e');
      expect(latinItem('ه'), 'e');
    });

    test('a letter that is already Latin is returned unchanged', () {
      expect(latinItem('a'), 'a');
      expect(latinItem('e'), 'e');
    });

    test('anything else is returned unchanged rather than guessed', () {
      expect(latinItem(''), '');
      expect(latinItem('1'), '1');
    });
  });
}
