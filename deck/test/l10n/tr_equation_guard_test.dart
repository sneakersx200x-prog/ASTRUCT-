// An equation is not a word, and tr is not a translator for it.
//
// tr() isolates what it returns for right-to-left text, so an equation handed to
// it prints with its bracket on the wrong side: 'CHOOSE(fire band, 20,25,30,
// 40,50)' came out '(20,25,30,40,50 band, fire)CHOOSE'. The screen that found it
// had been fixed by hand; a hand fix in one screen is a fix that comes back in
// the next one.
//
// Two guards: tr refuses an equation it is not a key for, and no screen passes a
// formula field to tr - those fields carry both an equation and a sentence, so
// they go through trKey, which asks the dictionary first.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/text/l10n.dart';

void main() {
  test('tr refuses an equation it is not a key for', () {
    expect(
      () => tr('CHOOSE(fire band, 20,25,30,40,50)'),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => tr('MAX(0.6·1000·t/fy, 0.0015·1000·t)'),
      throwsA(isA<AssertionError>()),
    );
  });

  test('a word or a sentence still goes through tr', () {
    expect(() => tr('Not entered'), returnsNormally);
    expect(() => tr('missing'), returnsNormally);
  });

  test('trKey returns an equation exactly as written', () {
    const String equation = 'CHOOSE(fire band, 20,25,30,40,50)';
    expect(trKey(equation), equation);
  });

  test('no screen hands a formula field to tr', () {
    // The fields an engine fills with a formula, an equation or a sentence.
    final RegExp direct = RegExp(
      r'tr\(\s*[A-Za-z_][A-Za-z0-9_]*\.(formula|note|basis|equation|expression)\b',
    );
    final List<String> hits = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (direct.hasMatch(lines[i])) hits.add('${e.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty, reason: 'these pass a formula field to tr; use trKey');
  });
}
