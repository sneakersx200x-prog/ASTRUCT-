import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A dictionary nothing reads is worse than no dictionary: every key in it
/// looks translated in a diff and prints English on the screen.
///
/// This tree carried two maps - `_ar`, which `tr` reads, and `_statusAr`, which
/// `statusText` reads - and keys added to the wrong one were dead with nothing
/// failing. So the guard is on the tree: a String-to-String map holding Arabic
/// that no reader names is a red test.
void main() {
  test('every map of Arabic strings has a reader', () {
    // The maps a reader names, and the reader for each. Adding a map means
    // adding it here with the function that reads it - which is the point.
    const readers = <String, String>{
      '_ar': 'tr',
      '_statusAr': 'statusText',
      'translations': '_ar (alias of tr)',
    };

    final offenders = <String>[];
    // Every source file, read once: a map is alive when its name is used
    // somewhere other than its own declaration.
    final all = <String, String>{
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
      // A map a test reads is alive: `kCitationRestsOn` is checked against
      // `kCitationStanding` by its own test, and the app never names it. Read
      // as dead, it would be deleted along with the check that keeps the two
      // in step.
      for (final f in Directory('test').listSync())
        if (f is File && f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
    };
    final arabic = RegExp(r'[\u0600-\u06FF]');
    final decl = RegExp(
      r'(?:const|final)\s+Map<\s*String\s*,\s*String\s*>\s+(\w+)\s*=\s*\{',
    );

    for (final entry in all.entries) {
      final src = entry.value;
      for (final m in decl.allMatches(src)) {
        final name = m.group(1)!;
        if (readers.containsKey(name)) continue;
        // Only a map that actually holds Arabic is a dictionary.
        final tail = src.substring(m.end, (m.end + 4000).clamp(0, src.length));
        if (!arabic.hasMatch(tail)) continue;
        // Read somewhere else? Then it is alive, whatever reads it.
        final uses = RegExp('\\b$name\\b').allMatches(all.values.join('\n')).length;
        if (uses > 1) continue;
        offenders.add('${entry.key}: $name');
      }
    }

    expect(offenders, isEmpty, reason: 'maps nothing reads: $offenders');
  });
}
