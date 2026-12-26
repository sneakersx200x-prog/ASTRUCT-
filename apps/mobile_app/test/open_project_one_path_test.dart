// One path opens a project, and no screen writes the open project itself.
//
// `AppState.project = p` was written from two screens, and neither of them got
// what `openProject` does: adopt the stored theme and footings, seed the
// footings from the model, set the active project in the store, and bump the
// revision. A project made from the New project form therefore opened with no
// footings seeded - the project opened, and it was not open.
//
// This guard reads the source, because the defect is the shape of the code and
// not a number: a screen that assigns the open project is a second writer,
// whatever it assigns. It fails on the file and the line, so the fix is one
// edit and not a hunt.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no screen assigns the open project directly', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync().whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        // `== null` is a read and `!= null` is a read; only `= ` writes.
        if (RegExp(r'AppState\.instance\.project\s*=(?!=)')
            .hasMatch(lines[i])) {
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'a project is opened by openProject and removed by deleteProject: '
          '${offenders.join(' | ')}',
    );
  });
}
