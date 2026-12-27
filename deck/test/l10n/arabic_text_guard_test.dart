import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No new Arabic inside a source file that is not the dictionary.
///
/// A word typed into a widget is a word the key table never sees, so it cannot
/// be translated, counted, or checked. The deck arrived with Arabic already
/// written into its engines - wind tables, seismic inputs, the case contract -
/// and that debt is recorded in `arabic_baseline.txt` rather than fixed in one
/// commit that would touch a thousand lines. This test fails on a line that is
/// not in the baseline, so the debt cannot grow.
///
/// The key is the file and the text, not the line number. It used to be
/// `path:line`, and one removed `import` in `sidebar.dart` shifted sixty-three
/// entries below it: the guard then failed on lines nobody had touched, and a
/// real new sentence could hide in the noise. A line that moves is the same
/// sentence; a line whose words change is a new one, and this says so.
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
      if (e.path.endsWith('engine/input/text/l10n.dart')) continue;
      // The walls guide is generated from guide/walls-guide.json, which is where
      // its Arabic lives. Guarding the generated copy would baseline the same
      // sentence twice and freeze it in the file that is not the source.
      if (e.path.endsWith('lib/wall_guide.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i].trim();
        if (line.startsWith('//')) continue;
        if (!arabic.hasMatch(line)) continue;
        if (!baseline.contains(keyOf(e.path, line))) {
          fresh.add('${e.path}:${i + 1}  $line');
        }
      }
    }
    expect(fresh, isEmpty, reason: 'new Arabic outside the dictionary:\n${fresh.join('\n')}');
  });
}

/// One baseline entry: the file, then the text of the line, whitespace
/// collapsed so that re-indenting a block is not a new sentence.
String keyOf(String path, String line) =>
    '$path\t${line.replaceAll(RegExp(r'\s+'), ' ')}';
