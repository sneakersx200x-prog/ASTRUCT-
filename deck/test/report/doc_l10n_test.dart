import 'dart:io';

import 'package:astruct/report/doc_l10n.dart';
import 'package:flutter_test/flutter_test.dart';

import '../l10n/arabic_scan.dart' show onlyCitationArabic;

/// The report dictionary is exempt from the Arabic guard, and an exempt file is
/// open ground. These are the two things that keep it a dictionary rather than a
/// place where a sentence can hide: every value is Arabic, and no writer beside it
/// carries Arabic of its own.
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
            !formula.hasMatch(e.value))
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
        // The boundary: a comment on a line of its own is skipped, a comment
        // at the end of a line of code is not. `(c >= 0x0660) || // ٠-٩` is
        // Arabic in a writer and is caught, and a reader who assumes "comments
        // are skipped" will write it again. Everything in a writer that a
        // reader can see is the writer's text, wherever it sits on the line.
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (!arabic.hasMatch(lines[i])) continue;
        // A clause's item letter belongs to the clause number, the same way
        // the hyphen does: `6-2-1-3-4-أ` is an address, not a sentence. The
        // engine guard reads it that way already (test/l10n/arabic_scan.dart),
        // and two guards on one rule have to agree on it or the writer is
        // caught by one and cleared by the other.
        if (onlyCitationArabic(lines[i])) continue;
        offenders.add('${e.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'Arabic in a writer, which belongs in doc_l10n.dart:\n${offenders.join('\n')}');
  });
}
