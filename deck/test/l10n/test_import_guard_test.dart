// A test file imports the test library this project has, which is flutter_test.
//
// `package:test` is not a dependency here. Nine test files under test/ imported
// it anyway - the plate kernel's eight and one more - and none of them could
// compile: 299 analyzer errors that said `group`, `test` and `expect` are
// undefined, on files whose assertions were never wrong. The count is what
// matters: one import in one file is one line, and nine is a family, so the
// guard reads every file rather than the one that failed today.
//
// The rule is the import, not the file: a file that imports `package:test`
// cannot run here whatever it asserts.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no test file imports package:test, which this project does not have', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i].trim();
        if (line.startsWith("import 'package:test/") ||
            line.startsWith('import "package:test/')) {
          offenders.add('${e.path}:${i + 1}: $line');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'these files import package:test, which is not a dependency of '
            'this project. Every assertion in them is unreachable: the file '
            'fails to compile before a single test runs. Import '
            'package:flutter_test/flutter_test.dart instead');
  });
}
