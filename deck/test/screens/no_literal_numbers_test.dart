// A number on a screen comes from an engine or from the engineer's field.
//
// A number written into a widget is a number with no source: it cannot be
// checked, it does not move when the input moves, and it reads as a result. The
// deck has had the same value typed in three places before, so this stops the
// smallest version of it - a literal number in a Text.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no screen prints a number written into the widget', () {
    final RegExp literal = RegExp(r"Text\(\s*'[0-9][0-9.,]*'\s*[,)]");
    final List<String> bad = <String>[];
    for (final FileSystemEntity e
        in Directory('lib/screens').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (literal.hasMatch(lines[i])) {
          bad.add('${e.path}:${i + 1}  ${lines[i].trim()}');
        }
      }
    }
    expect(bad, isEmpty, reason: 'a number with no source:\n${bad.join('\n')}');
  });
}
