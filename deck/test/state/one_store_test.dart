// One store, one write chain.
//
// Two ProjectStore objects writing one file is the temp-file race the store's
// own comment names: the first rename takes the temp file and the second fails
// with PathNotFound - a save that failed while the file is right there on the
// disk. On a phone that is "the save did not complete" for a project that
// saved, and nothing on the screen can tell the two apart.
//
// Four places used to build a store of their own as a fallback -
// materials_section, walls_section, walls_screen twice, and model_size_field -
// so a page could write through a chain the app's store knew nothing about.
// They all take the app's store now, and this is what keeps it that way: the
// tree is read here, in the same run, and nothing is remembered.
//
// Read with dart:io and not with git grep: a guard that fails because the tool
// it shells out to is missing fails for a reason nobody can act on, and a test
// people learn to ignore is worse than no test.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The code half of a line: everything before a trailing comment.
String _code(String line) {
  final int at = line.indexOf('//');
  return at < 0 ? line : line.substring(0, at);
}

void main() {
  test('the app builds one project store, and every page writes through it', () {
    final RegExp builds = RegExp(r'ProjectStore\s*\(\s*\)');
    final List<String> found = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String path = e.path.replaceAll(r'\', '/');
      // The app's own store is the one allowed to be built.
      if (path == 'lib/state/app_state.dart') continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (builds.hasMatch(_code(lines[i]))) {
          found.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(found, isEmpty,
        reason: 'a second project store is built here, and a second store means '
            'a second write chain:\n${found.join('\n')}');
  });
}
