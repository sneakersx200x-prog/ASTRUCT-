// A unit is one script.
//
// `kN/م` and `kN·م²` are two scripts in one token: the metre is written in
// Arabic letters beside a Latin kilonewton, and the unit stops being a symbol
// and becomes a word the reader has to assemble. The rule this holds is the
// owner's: a unit is Latin - kN, kN/m, kN·m², mm, m - and the Arabic is the
// words around it, never inside it.
//
// What it measures: a unit token that carries an Arabic letter, in the layer
// that draws the cards - lib/screens, lib/widgets, lib/shell.
//
// What it does not measure: the dictionary and the engines. They hold 230 of
// these today (`م²`, `م³`, `كجم` and the unit map's `kN/م`), and a guard that
// failed on all of them at once would be a guard nobody could land a fix under.
// The UI layer holds zero, so the number here is zero and it stays zero: a card
// that writes a mixed unit fails on the commit that writes it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A Latin unit, a separator, and an Arabic letter: `kN/م`, `kN·م`.
final RegExp _latinThenArabic =
    RegExp(r'(?:kN|mm|cm|kg|m|MPa|N)[·./]\s*[\u0621-\u064A]');

/// An Arabic letter carrying a superscript: `مم²`, `م²`, `سم³`.
final RegExp _arabicSuperscript = RegExp(r'[\u0621-\u064A][\u00B2\u00B3]');

/// The layers that draw a card or a page.
const List<String> kUiRoots = <String>['lib/screens', 'lib/widgets', 'lib/shell'];

/// One line of one file, with whole-line comments dropped: a comment that
/// explains the rule is not a unit the reader sees.
List<String> mixedUnits(String path) {
  final List<String> out = <String>[];
  final List<String> lines = File(path).readAsLinesSync();
  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (line.trimLeft().startsWith('//')) continue;
    if (_latinThenArabic.hasMatch(line) || _arabicSuperscript.hasMatch(line)) {
      out.add('$path:${i + 1}');
    }
  }
  return out;
}

void main() {
  test('no card writes a unit in two scripts', () {
    final List<String> hits = <String>[];
    for (final String root in kUiRoots) {
      final Directory dir = Directory(root);
      if (!dir.existsSync()) continue;
      for (final FileSystemEntity e in dir.listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        hits.addAll(mixedUnits(e.path));
      }
    }
    expect(hits, isEmpty,
        reason: 'a unit carries an Arabic letter beside its Latin one; write '
            'kN/m, kN·m², mm, m and keep the Arabic to the words: '
            '${hits.join(', ')}');
  });

  test('the rule reads a mixed unit and leaves a Latin one alone', () {
    // The strings are assembled here so this file does not itself carry the
    // pattern the guard forbids.
    final String arabicM = String.fromCharCode(0x0645); // م
    final String arabicMim = String.fromCharCodes(<int>[0x0645, 0x0645]); // مم
    expect(_latinThenArabic.hasMatch('kN/$arabicM'), isTrue);
    expect(_latinThenArabic.hasMatch('kN·$arabicM\u00B2'), isTrue);
    expect(_arabicSuperscript.hasMatch('$arabicMim\u00B2'), isTrue);
    // What a card is allowed to write.
    expect(_latinThenArabic.hasMatch('kN/m'), isFalse);
    expect(_latinThenArabic.hasMatch('kN·m²'), isFalse);
    expect(_arabicSuperscript.hasMatch('kN·m²'), isFalse);
    expect(_arabicSuperscript.hasMatch('مم'), isFalse);
  });
}
