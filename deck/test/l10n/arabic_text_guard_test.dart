import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'arabic_scan.dart';

/// No new Arabic inside a source file that is not the dictionary.
///
/// A word typed into a widget is a word the key table never sees, so it cannot
/// be translated, counted, or checked. The deck arrived with Arabic already
/// written into its engines - wind tables, seismic inputs, the case contract -
/// and that debt is recorded in `arabic_baseline.txt` rather than fixed in one
/// commit that would touch a thousand lines. This test fails on a line that is
/// not in the baseline, so the debt cannot grow.
/// One baseline entry: the file, then the text of the line, whitespace
/// collapsed so that re-indenting a block is not a new sentence.
String keyOf(String path, String line) =>
    '$path\t${line.replaceAll(RegExp(r'\s+'), ' ')}';

void main() {
  test('no Arabic literal outside the dictionary and outside the baseline', () {
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final Set<String> baseline = File('test/l10n/arabic_baseline.txt')
        .readAsLinesSync()
        .where((String l) => l.trim().isNotEmpty)
        .toSet();
    final List<String> fresh = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      // The two dictionaries. A dictionary is where the Arabic belongs: the
      // interface's is l10n.dart, and the report's is doc_l10n.dart, because a
      // sheet carries its own language - a man reading the app in English may
      // hand the page to an Arabic-speaking site engineer.
      // The walls guide is generated from guide/walls-guide.json, which is where
      // its Arabic lives. Guarding the generated copy would baseline the same
      // sentence twice and freeze it in the file that is not the source.
      // The dictionary is where Arabic belongs; the rule is about Arabic
      // outside it, and this is the file that holds it.
      if (e.path.endsWith('l10n/l10n.dart')) continue;
      if (e.path.endsWith('lib/wall_guide.dart')) continue;
      if (e.path.endsWith('report/doc_l10n.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (!arabic.hasMatch(lines[i])) continue;
        // A clause item's letter is part of the number it is printed in:
        // 4-2-5-1-ج is a citation and 4-2-5-1 is a shorter one. Every other
        // Arabic letter on the line still fails. The rule is arabic_scan.dart.
        if (onlyCitationArabic(lines[i])) continue;
        // Keyed by the line's own text, not by its number: an insertion
        // above an Arabic line is not new Arabic. See tool/arabic_baseline.py.
        final String at = keyOf(e.path, lines[i].trim());
        if (!baseline.contains(at)) fresh.add(at);
      }
    }
    expect(fresh, isEmpty, reason: 'new Arabic outside the dictionary:\n${fresh.join('\n')}');
  });
}
