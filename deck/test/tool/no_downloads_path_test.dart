// A test writes where the runner can write.
//
// `test/support/out.dart` says it in full: /downloads is one machine's folder,
// on CI it does not exist, and eleven tests failed there on every run before
// the helper existed - each of them before the check it exists for, so the red
// they printed hid whatever was behind them.
//
// The helper existed and twenty files went on writing the path themselves. A
// rule written in a comment is a rule with no reader, so the rule is this test.
//
// The unit is the line, not the file: a file can be migrated except for one
// print, and a file-level rule would pass it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The files the rule does not apply to: the helper that owns the decision,
/// and this test, which has to name the path to forbid it.
const List<String> _allowed = <String>[
  'test/support/out.dart',
  'test/tool/no_downloads_path_test.dart',
];

void main() {
  test('no test writes to a folder that exists on one machine only', () {
    final List<String> offenders = <String>[];
    int files = 0;
    for (final FileSystemEntity e
        in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (_allowed.any(e.path.endsWith)) continue;
      files += 1;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].contains('/downloads')) {
          offenders.add('${e.path}:${i + 1} writes to /downloads');
        }
      }
    }
    print('output path: $files test files read, ${offenders.length} write to '
        '/downloads, ${_allowed.length} allowed to name it');
    expect(
      offenders,
      isEmpty,
      reason: 'a test that writes to /downloads passes on this machine and '
          'fails on the runner, and it fails before the check it exists for. '
          'Write through test/support/out.dart instead:\n'
          '${offenders.join('\n')}',
    );
  });
}
