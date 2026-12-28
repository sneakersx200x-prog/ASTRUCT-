import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'arabic_scan.dart';

/// The engines carry no new Arabic.
///
/// An engine that prints a sentence in one language is an engine no other
/// language can use: it returns a key the screen translates, or it carries both
/// fields and the screen picks one by the page's language. The deck's engines
/// arrived with Arabic already in them and that debt is in
/// `engine_arabic_baseline.txt`; a new line is what this test stops.
/// One baseline entry: the file, then the text of the line, whitespace
/// collapsed so that re-indenting a block is not a new sentence.
String keyOf(String path, String line) =>
    '$path\t${line.replaceAll(RegExp(r'\s+'), ' ')}';

/// The Arabic this tree already carries, as a ceiling that only comes down.
///
/// The baseline is a debt, and a debt with no ceiling is a licence: the tool
/// that rewrites it (`tool/arabic_baseline.py`) is run by hand, so any new
/// Arabic can be absorbed by running it, and the only record is a sentence in
/// a commit message. The number below is what the tree held when the ceiling
/// was written (1201 lines, after the citation letters that were never
/// Arabic came out of it). The test fails if the baseline grows past it, and
/// a raise has to be argued for here, in this file, where the next reader
/// finds it - not in a commit nobody opens again.
const int _arabicCeiling = 1192;

void main() {
  test('the Arabic baseline only comes down', () {
    final Set<String> baseline = File('test/l10n/engine_arabic_baseline.txt')
        .readAsLinesSync()
        .where((String l) => l.trim().isNotEmpty)
        .toSet();
    expect(
      baseline.length,
      lessThanOrEqualTo(_arabicCeiling),
      reason: 'the baseline grew to ${baseline.length} lines against a ceiling '
          'of $_arabicCeiling. New Arabic in an engine is what the guard below '
          'exists to stop; if this raise is intended, say why here and raise '
          'the ceiling in the same commit.',
    );
  });

  test('no new Arabic in lib/engine', () {
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final Set<String> baseline = File('test/l10n/engine_arabic_baseline.txt')
        .readAsLinesSync()
        .where((String l) => l.trim().isNotEmpty)
        .toSet();
    final List<String> fresh = <String>[];
    for (final FileSystemEntity e in Directory('lib/engine').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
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
    expect(fresh, isEmpty, reason: 'new Arabic in an engine:\n${fresh.join('\n')}');
  });
}
