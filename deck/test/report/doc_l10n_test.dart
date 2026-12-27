import 'dart:io';

import 'package:astruct/report/doc_l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// The report dictionary is exempt from the Arabic guard, and an exempt file is
/// open ground. These are the two things that keep it a dictionary rather than a
/// place where a sentence can hide: every value is Arabic, and no writer beside it
/// carries Arabic of its own.
/// The symbols a sheet prints as themselves in both languages.
///
/// They are quantities and units, not words: `As` and `fy` are the same on an
/// English sheet and an Arabic one, and translating them would be inventing a
/// second name for a symbol the code prints. Anything not on this list that
/// comes back unchanged from the dictionary is English that nobody translated.
const Set<String> kDocSymbols = <String>{
  'As',
  'As,min',
  'As,max',
  'fy',
  'fcu',
  'qcu',
  'qup',
  'qcup',
  'kN',
  'kNm',
  'kN.m',
  'mm',
  'm',
  'MPa',
  'Ø',
  '°',
};

void main() {
  final RegExp arabic = RegExp(r'[\u0600-\u06FF]');

  test('every value in the report dictionary is Arabic', () {
    // A formula or a unit is not a sentence and has no language: 'As,min / As,max'
    // and '{} kN / {} N/mm²' are the same on both sides. What must not appear is a
    // value with Latin words in it and no Arabic - a sentence nobody translated.
    // A formula carries an operator - '=' or '/' or a multiplication dot - and a
    // translated sentence does not. That is what separates 'qup = Qup / (bo d)'
    // from an English sentence that was never translated.
    final RegExp latin = RegExp(r'[A-Za-z]{3,}');
    final RegExp formula = RegExp(r'[=/(·×+−]');
    final List<String> english = docAr.entries
        .where((MapEntry<String, String> e) =>
            !arabic.hasMatch(e.value) &&
            latin.hasMatch(e.value) &&
            !formula.hasMatch(e.value) &&
            // A symbol the dictionary hands back unchanged is a symbol and not
            // a sentence nobody translated. The list is written out, not
            // inferred from key == value: an inferred rule passes
            // 'Geometry': 'Geometry' as a symbol, which is the one thing this
            // test exists to catch. A new symbol is a new line here, so it is
            // added on purpose and read by whoever reviews it.
            !kDocSymbols.contains(e.key))
        .map((MapEntry<String, String> e) => e.key)
        .toList();
    expect(english, isEmpty,
        reason: 'entries whose Arabic side has no Arabic in it:\n${english.join('\n')}');
  });

  test('no writer beside the dictionary carries Arabic', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('lib/report').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('doc_l10n.dart')) continue;
      // identity.dart carries his credit line character for character from the
      // workbook, and deliberately does not go through the dictionary: routed
      // through it, the sheet printed a second, backwards credit line.
      if (e.path.endsWith('report/identity.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (arabic.hasMatch(lines[i])) offenders.add('${e.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'Arabic in a writer, which belongs in doc_l10n.dart:\n${offenders.join('\n')}');
  });
}
