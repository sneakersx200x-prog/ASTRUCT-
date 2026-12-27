import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The engines carry no new Arabic.
///
/// An engine that prints a sentence in one language is an engine no other
/// language can use: it returns a key the screen translates, or it carries both
/// fields and the screen picks one by the page's language. The deck's engines
/// arrived with Arabic already in them and that debt is in
/// `engine_arabic_baseline.txt`; a new line is what this test stops.
void main() {
  test('no new Arabic in lib/engine', () {
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final Set<String> baseline = File('test/l10n/engine_arabic_baseline.txt')
        .readAsLinesSync()
        .where((String l) => l.trim().isNotEmpty)
        .map((String l) => l.trim())
        .toSet();
    final List<String> fresh = <String>[];
    for (final FileSystemEntity e in Directory('lib/engine').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('input/text/l10n.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String t = lines[i].trim();
        if (t.isEmpty || t.startsWith('//')) continue;
        if (!arabic.hasMatch(t)) continue;
        if (!baseline.contains(t)) fresh.add('${e.path}:${i + 1}  $t');
      }
    }
    expect(fresh, isEmpty, reason: 'new Arabic in an engine:\n${fresh.join('\n')}');
  });
}
