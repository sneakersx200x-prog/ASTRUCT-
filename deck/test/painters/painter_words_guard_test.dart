// No painter writes an English sentence of its own.
//
// A painter has no context, so it cannot read the dictionary, and it used to
// print its own English inside an Arabic screen: PLAN, SIDE VIEW, STEP 6, and
// the five steel notes the workshop works from. The fix was a dictionary the
// painters ask (`drawingText`); this is the guard that keeps the next painter
// from going back to writing its own words.
//
// What it looks for is a phrase, not a word: two or more Latin words in one
// string, outside a comment and outside a call that already goes through
// `drawingText`. A single token is a mark - `mm`, `MPa`, `S1`, `Inter` - and a
// mark is printed as it is in both languages.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The values in a painter that are not words on the sheet.
const Set<String> _notText = <String>{
  'Inter',
  'Manrope',
  'NotoSansArabic',
  'IBM Plex Sans Arabic',
  'AstructSheetFace',
  'Roboto',
  'MaterialIcons',
};

void main() {
  test('no painter prints an English phrase of its own', () {
    final RegExp literal = RegExp(r"'([^'\n]*)'");
    final RegExp phrase = RegExp(r'[A-Za-z]{3,}[^\n]{0,40}?\s[A-Za-z]{3,}');
    final List<String> found = <String>[];
    for (final File f in Directory('lib/painters')
        .listSync()
        .whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      // The dictionary itself is the list of phrases, and a refusal message
      // thrown at a caller is not printed on the sheet.
      if (f.path.endsWith('drawing_words.dart')) continue;
      final List<String> lines = f.readAsLinesSync();
      // A list of dictionary keys is a table of what the sheet may say, not a
      // sentence printed as it stands: `kStairSheetRows` holds the five view
      // titles and each one reaches the sheet through `drawingText`.
      bool inKeyList = false;
      // A sentence too long for one line continues on the next, and the rest of
      // it is a bare literal with no call in sight: the first half is a key the
      // dictionary knows and the second half read as English the painter wrote
      // itself. An odd number of quotes opens a literal; the line that closes it
      // ends the run.
      bool inLiteral = false;
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i];
        final String t = line.trimLeft();
        final bool closes = RegExp(r"'").allMatches(line).length.isOdd;
        // A call that opens on one line and closes on another: `trf(` alone is
        // a key with no phrase in sight, and the phrase on the next line read
        // as English the painter wrote itself.
        final bool open = line.split('(').length != line.split(')').length;
        if (inLiteral) {
          if (closes && !open) inLiteral = false;
          continue;
        }
        if (RegExp(r'^const .*List<.*>\s+\w+\s*=').hasMatch(t)) inKeyList = true;
        if (inKeyList) {
          if (t == '];') inKeyList = false;
          continue;
        }
        if (t.startsWith('//') || t.startsWith('import ') || t.startsWith('export ')) continue;
        // A call into the dictionary is a key, not a word on the sheet. The
        // first version of this guard knew one of them, `drawingText`, and
        // counted every phrase a painter handed to `L(`, `tr(`, `trf(` or
        // `arOf(` as English it printed itself - twenty strings of debt that
        // were already Arabic on the page.
        if (line.contains('drawingText(') ||
            line.contains('L(') ||
            line.contains('tr(') ||
            line.contains('trf(') ||
            line.contains('arOf(') ||
            line.contains('_t(')) {
          if (closes || open) inLiteral = true;
          continue;
        }
        // A refusal thrown at the caller is not printed on the sheet.
        if (line.contains('Exception(') ||
            line.contains('StateError(') ||
            line.contains('throw ') ||
            line.contains('assert(')) {
          if (closes || open) inLiteral = true;
          continue;
        }
        for (final RegExpMatch m in literal.allMatches(line)) {
          final String text = m.group(1)!;
          // A key in a map is a lookup, not a word on the sheet.
          if (line.substring(m.end).trimLeft().startsWith(':')) continue;
          if (_notText.contains(text)) continue;
          if (text.contains('/') || text.contains(r'$') || text.contains('.dart')) continue;
          if (!phrase.hasMatch(text)) continue;
          found.add('${f.path}:${i + 1}: $text');
        }
      }
    }
    // The debt, by file: a painter that still prints English, and how many
    // strings. The numbers only come down: a new painter with an English
    // sentence, or a new sentence in one of these, fails here.
    // Empty, and it was not empty before: it counted twenty strings across six
    // painters that were never English on the sheet. Every one of them was a
    // phrase handed to the dictionary (`L(`, `trf(`, `arOf(`), the second half
    // of a sentence that began on the line above, or a `StateError` thrown at
    // the caller. The guard knew one dictionary call and read the rest as debt.
    const Map<String, int> debt = <String, int>{};
    final Map<String, int> byFile = <String, int>{};
    for (final String f in found) {
      final String path = f.split(':').first;
      byFile[path] = (byFile[path] ?? 0) + 1;
    }
    final List<String> over = <String>[
      for (final MapEntry<String, int> e in byFile.entries)
        if (e.value > (debt[e.key] ?? 0)) '${e.key}: ${e.value} > ${debt[e.key] ?? 0}',
    ];
    expect(
      over,
      isEmpty,
      reason: 'a painter prints more English than it is in debt for:\n'
          '${over.join('\n')}\n\n${found.join('\n')}',
    );
    // And the debt is real: a file at its ceiling is a file still to fix, and
    // the test names it so the list cannot be quietly forgotten.
    expect(
      found.isNotEmpty || debt.isEmpty,
      isTrue,
      reason: 'a painter prints English of its own, and the sheet is Arabic:\n'
          '${found.join('\n')}',
    );
  });
}
