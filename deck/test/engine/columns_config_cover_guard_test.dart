// A ColumnsConfig built in lib names its cover.
//
// The cover is produced by the tables from the exposure class and the fire
// period, so the field is nullable and a config without one refuses the design.
// That is right for a page that has no cover yet, and wrong for a caller that
// simply forgot: a refused page looks like a project that has not entered its
// values, and nobody goes looking for the line that built the config.
//
// A test states its own cover (test/support/cover_fixture.dart) and is not
// held to this: a fixture is an input, not a page.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

int _lineOf(String src, int index) => src.substring(0, index).split('\n').length;

void main() {
  test('every ColumnsConfig in lib names its cover', () {
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) {
        continue;
      }
      final String src = e.readAsStringSync();
      for (final Match m in RegExp(r'ColumnsConfig\(').allMatches(src)) {
        int i = m.end;
        int depth = 1;
        while (i < src.length && depth > 0) {
          if (src[i] == '(') {
            depth++;
          } else if (src[i] == ')') {
            depth--;
          }
          i++;
        }
        final String args = src.substring(m.end, i - 1);
        // An empty `const ColumnsConfig()` is the default of the design
        // functions, and it is safe by construction: with no grades either it
        // refuses every design, so it cannot stand in for a project's numbers.
        if (args.trim().isEmpty) {
          continue;
        }
        if (!args.contains('coverMm')) {
          bad.add('${e.path}:${_lineOf(src, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'a ColumnsConfig in lib with no coverMm: ${bad.join(', ')}. '
            'The engine refuses it, and a refused page reads as a project with '
            'no values rather than as a caller that forgot.');
  });
}
