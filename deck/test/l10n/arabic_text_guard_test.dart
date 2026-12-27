import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No new Arabic inside a source file that is not the dictionary.
///
/// A word typed into a widget is a word the key table never sees: it cannot be
/// translated, counted, or checked. The deck arrived with Arabic written into
/// its engines and its tools - wind tables, seismic inputs, the case contract -
/// and that debt is recorded in `arabic_baseline.txt` rather than fixed in one
/// commit that would touch a thousand lines.
///
/// The baseline holds the *text* of each line, not its position. A position is
/// useless here: delete one line and every line under it shifts, so a guard
/// keyed on `file:line` either reports the whole file as new or, worse, lets a
/// new Arabic line sit at a number an old one has vacated. A line that is not in
/// the baseline fails this test, and the count printed here is the number that
/// must come down.
void main() {
  test('no Arabic literal outside the dictionary and outside the baseline', () {
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final Set<String> baseline = File('test/l10n/arabic_baseline.txt')
        .readAsLinesSync()
        .where((String l) => l.trim().isNotEmpty)
        .map((String l) => l.trim())
        .toSet();
    final List<String> fresh = <String>[];
    int total = 0;
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('engine/input/text/l10n.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String t = lines[i].trim();
        if (t.isEmpty || t.startsWith('//')) continue;
        if (!arabic.hasMatch(t)) continue;
        total++;
        if (!baseline.contains(t)) fresh.add('${e.path}:${i + 1}  $t');
      }
    }
    // ignore: avoid_print
    print('Arabic lines outside the dictionary: $total (baseline ${baseline.length})');
    expect(fresh, isEmpty, reason: 'new Arabic outside the dictionary:\n${fresh.join('\n')}');
  });
}
