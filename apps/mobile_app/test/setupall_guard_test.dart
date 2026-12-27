import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The suite resets the app before every test: flutter_test_config registers
// setUp(_freshState), and _freshState sets AppState.instance.project to null.
// Anything a file builds in setUpAll is therefore gone before its first test
// runs, and the test reads the app's default project instead of the one the
// file thought it built.
//
// building_frame_test was that: it built a 3-floor 3.0 m project in setUpAll,
// every case read a null project, and the frame was solved from the default 5
// floors at 3.1 m with no grades - a frame built on beam sections where its
// columns should be, reported as a screen defect for two hours.
//
// This is the guard, and it is a register rather than a rule that fails today:
// 77 files already do it and each one is a test that may be reading a project
// it did not build. The register may shrink; it may not grow. A new file that
// touches the app inside setUpAll fails here, and a file that stops doing it
// has to be taken off the list.
void main() {
  test('no new test file builds app state in setUpAll', () {
    final register = File('test/setupall_register.txt')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty)
        .toSet();
    final offenders = <String>{};
    for (final e in Directory('test').listSync()) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final name = e.path.split(Platform.pathSeparator).last;
      if (name == 'setupall_guard_test.dart') continue;
      final source = e.readAsStringSync();
      // The paren matters: a comment that names setUpAll is not a call.
      var at = source.indexOf('setUpAll(');
      while (at >= 0) {
        final open = source.indexOf('{', at);
        if (open < 0) break;
        var depth = 0;
        var i = open;
        for (; i < source.length; i++) {
          if (source[i] == '{') depth++;
          if (source[i] == '}') {
            depth--;
            if (depth == 0) break;
          }
        }
        final block = source.substring(open, i);
        if (block.contains('AppState.instance') ||
            block.contains('FootingsProject') ||
            block.contains('PileCapProject') ||
            block.contains('setLanguage')) {
          offenders.add(name);
          break;
        }
        at = source.indexOf('setUpAll(', at + 1);
      }
    }
    final added = offenders.difference(register).toList()..sort();
    final gone = register.difference(offenders).toList()..sort();
    expect(
      added,
      isEmpty,
      reason: 'these files build app state in setUpAll, which the suite wipes '
          'before every test - move it to setUp: $added',
    );
    expect(
      gone,
      isEmpty,
      reason: 'these files no longer build app state in setUpAll - take them '
          'off test/setupall_register.txt: $gone',
    );
  });
}
