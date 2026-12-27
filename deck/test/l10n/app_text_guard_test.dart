import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No screen builds its own `Text`.
///
/// A bare `Text` in a screen is a line that skipped `display()`, so its
/// references can print with the dash flipped - and a mixed state (one screen
/// converted, one not) is what produced four copies of `_ltr()` in the first
/// place. `AppText` takes `Text`'s own parameters, so moving a line is
/// mechanical; this test is what keeps it moved.
void main() {
  test('screens and widgets print through AppText', () {
    final List<String> bare = <String>[];
    for (final String dir in <String>['lib/screens', 'lib/widgets']) {
      for (final FileSystemEntity e
          in Directory(dir).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final List<String> lines = e.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final String line = lines[i];
          if (line.trimLeft().startsWith('//')) continue;
          // `Text(` at the start of a widget, not `AppText(`, and not one of
          // the many `TextStyle`/`TextEditing`-shaped names.
          if (!RegExp(r'(?<![A-Za-z0-9_.])Text\(').hasMatch(line)) continue;
          bare.add('${e.path}:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(
      bare,
      isEmpty,
      reason: 'these lines print text without display():\n${bare.join('\n')}',
    );
  });
}
