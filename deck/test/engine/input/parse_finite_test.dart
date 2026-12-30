// The number gate.
//
// `double.tryParse` answers a number for 'NaN' and for 'Infinity', and for a
// value too large for a double such as '1e400'. None of the three is null, so a
// field holding one handed the engine a number nobody typed: rows printed NaN,
// and the first `.round()` on the way to a drawing threw
// `Unsupported operation: Infinity or NaN toInt` and took the page with it.
//
// [parseFinite] is the one reader every screen's number goes through now. These
// tests hold the two halves of it: the words that are not numbers come back
// null, and every number that was right before is still the same number.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/number_input.dart';

void main() {
  group('parseFinite: what is not a number is null', () {
    for (final String word in <String>[
      'NaN',
      'Infinity',
      '-Infinity',
      '+Infinity',
      // A double cannot hold this, so it parses to Infinity. The gate is not
      // only about the two words.
      '1e400',
      '-1e400',
    ]) {
      test('"$word" is not entered', () {
        expect(parseFinite(word), isNull, reason: word);
        expect(parseFinite(' $word '), isNull, reason: 'padded $word');
      });
    }

    test('the crash the gate removes is real, and it is what these words do', () {
      // Not a test of Dart: a test of the reason the gate exists. A rounded
      // Infinity throws, so the value has to stop here.
      expect(
        () => double.tryParse('Infinity')!.ceil(),
        throwsA(isA<UnsupportedError>()),
      );
      expect(() => double.tryParse('NaN')!.round(), throwsA(isA<UnsupportedError>()));
      expect(parseFinite('Infinity'), isNull);
      expect(parseFinite('NaN'), isNull);
    });

    test('nothing, and text, are not entered', () {
      expect(parseFinite(null), isNull);
      expect(parseFinite(''), isNull);
      expect(parseFinite('   '), isNull);
      expect(parseFinite('abc'), isNull);
      expect(parseFinite('1.2.3'), isNull);
      expect(parseFinite('--1'), isNull);
    });
  });

  group('parseFinite: every number that was right is the same number', () {
    test('a plain number, with the spaces around it', () {
      expect(parseFinite('12.5'), 12.5);
      expect(parseFinite(' 12.5 '), 12.5);
      expect(parseFinite('0'), 0);
      expect(parseFinite('-3'), -3);
      expect(parseFinite('1e3'), 1000);
    });

    test('the text is taken as written: no separator is rewritten here', () {
      // Each screen normalizes its own way before it gets here, and a shared
      // normalizer would move numbers that are right today. '1,5' is the
      // decimal comma a keypad produces; the screens that accept it map it to a
      // point first, and this reader does not.
      expect(parseFinite('1,5'), isNull);
      expect(parseFinite('1.5'), 1.5);
    });
  });

  group('parseNumber keeps its own rules, and gains the gate', () {
    test('the words are not numbers here either', () {
      expect(parseNumber('NaN'), isNull);
      expect(parseNumber('Infinity'), isNull);
      expect(parseNumber('1e400'), isNull);
    });

    test('the Arabic keyboard still reads', () {
      // The decimal separator the Arabic keyboard produces is mapped, and so
      // are the extended-Indic digits.
      expect(parseNumber('12\u066B5'), 12.5); // arabic decimal separator
      expect(parseNumber('\u06F1\u06F2'), 12); // extended-indic one, two
      // The Arabic-Indic digits (U+0660-U+0669) are NOT read: `_arabicIndic` in
      // number_input.dart holds the Latin digits, so `indexOf` never matches
      // them and a field typed in Arabic digits answers null. That is a defect
      // of its own, older than this gate and outside it; it is reported, not
      // asserted here, because a test that pinned it would make it permanent.
    });

    test('a decimal comma is a decimal comma, three digits are thousands', () {
      expect(parseNumber('6,5'), 6.5);
      expect(parseNumber('1,250'), 1250);
      expect(parseNumber('1,250,000'), 1250000);
    });

    test('and it still answers null for text that is not a number', () {
      expect(parseNumber(null), isNull);
      expect(parseNumber(''), isNull);
      expect(parseNumber('abc'), isNull);
    });
  });
}
