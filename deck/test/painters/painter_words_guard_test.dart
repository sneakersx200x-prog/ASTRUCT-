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
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i];
        final String t = line.trimLeft();
        if (t.startsWith('//') || t.startsWith('import ') || t.startsWith('export ')) continue;
        if (line.contains('drawingText(')) continue;
        if (line.contains('Exception(') || line.contains('throw ') || line.contains('assert(')) continue;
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
    const Map<String, int> debt = <String, int>{
      'lib/painters/flat_slab_section_painter.dart': 6,
      'lib/painters/slab_panel_3d_painter.dart': 3,
      'lib/painters/stair_view_painter.dart': 4,
      'lib/painters/frame_section_painter.dart': 5,
      'lib/painters/aggregate_iso_painter.dart': 1,
      'lib/painters/water_section_painter.dart': 1,
    };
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
