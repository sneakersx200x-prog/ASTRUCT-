import 'dart:io';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// A formula is not a sentence, and tr() is for sentences.
///
/// `CHOOSE(fire band, 0.5, 1)` reached tr() as if it were words: the lookup
/// missed, the Arabic branch isolated the whole string, and the band printed
/// reversed. A formula has to be read as one thing, which is what [trKey]
/// does, so the three things checked here are the three ways it can go wrong
/// again: tr() taking one, trKey() changing one, and a screen writing one into
/// a tr() call.
///
/// The literal is read from the source the way Dart reads it, because a guard
/// that compares escaped text with a decoded string reports a key as missing
/// that is present and correct - the lesson in key_guard_test.dart.
String _unescape(String s) {
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (s[i] != r'\' || i + 1 >= s.length) {
      out.write(s[i]);
      continue;
    }
    final String next = s[i + 1];
    switch (next) {
      case 'n':
        out.write('\n');
        i++;
        break;
      case 't':
        out.write('\t');
        i++;
        break;
      case 'u':
        final String hex = s.substring(i + 2, i + 6);
        out.write(String.fromCharCode(int.parse(hex, radix: 16)));
        i += 5;
        break;
      default:
        out.write(next);
        i++;
    }
  }
  return out.toString();
}

void main() {
  test('tr() refuses a formula and names trKey()', () {
    expect(isFormula('CHOOSE(fire band, 0.5, 1)'), isTrue);
    expect(isFormula('2R + T = 630'), isTrue);
    expect(isFormula('f_cu = 30 MPa'), isTrue);
    // A sentence that carries an equation is a sentence.
    expect(isFormula('the riser and the going: 2R + T = 630 mm, read off the sheet.'),
        isFalse);
    expect(isFormula('Plan drawing'), isFalse);
    expect(() => tr('CHOOSE(fire band, 0.5, 1)'), throwsAssertionError);
  });

  test('trKey() returns a formula exactly as it was written', () {
    const String formula = 'CHOOSE(fire band, 0.5, 1)';
    for (final bool ar in <bool>[false, true]) {
      currentLanguage = ar ? 'ar' : 'en';
      final String out = trKey(formula);
      expect(out, formula, reason: 'a formula came back changed in ${ar ? 'Arabic' : 'English'}');
      expect(out.contains('\u2066') || out.contains('\u2069'), isFalse,
          reason: 'a formula came back with an isolate in it');
    }
    currentLanguage = 'en';
  });

  test('trKey() still translates a sentence it holds', () {
    const String key = 'Slabs';
    currentLanguage = 'en';
    expect(trKey(key), key);
    currentLanguage = 'ar';
    expect(trKey(key), tr(key));
    currentLanguage = 'en';
  });

  test('no screen or engine hands a formula literal to tr()', () {
    final List<String> offenders = <String>[];
    final RegExp call = RegExp(r'(?<![\w.])(?:tr|trf)\(\s*((?:\x27(?:[^\x27\\]|\\.)*\x27\s*)+)');
    final RegExp piece = RegExp(r"\x27((?:[^\x27\\]|\\.)*)\x27");
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      for (final RegExpMatch m in call.allMatches(source)) {
        final String literal = _unescape(
            piece.allMatches(m.group(1)!).map((RegExpMatch p) => p.group(1)!).join());
        if (literal.contains(r'$')) continue;
        // A key is a sentence by the dictionary's own decision: the
        // dictionary translated it, so it is prose with an equation in it.
        if (translations.containsKey(literal)) continue;
        if (!isFormula(literal)) continue;
        final int line = source.substring(0, m.start).split('\n').length;
        offenders.add('${e.path}:$line: $literal');
      }
    }
    expect(offenders, isEmpty,
        reason: 'a formula was handed to tr(), which cannot read it:\n${offenders.join('\n')}');
  });
}
