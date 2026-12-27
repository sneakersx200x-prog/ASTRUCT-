import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Two identical const trees are the same widget, so a second pumpWidget with
// one does not rebuild: the screen keeps the first project's numbers while the
// test believes it is looking at the second. panelled_screen_buildup_test was
// that - the page said "the live load 4.0 is at or under the 5.0" while the
// project held 5.1 - and it read as a screen defect.
//
// The fix in a test is a key per pump (MaterialApp(key: UniqueKey(), ...)), or
// pumping something different between the two. This guard keeps the class from
// growing: a file may not add a second identical pump inside one test, and a
// file that stops doing it comes off the register.
void main() {
  test('no new test pumps the same widget twice in one test', () {
    final register = File('test/repump_register.txt')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty)
        .toSet();

    String argsOf(String s, int open) {
      var depth = 0;
      for (var i = open; i < s.length; i++) {
        if (s[i] == '(') depth++;
        if (s[i] == ')') {
          depth--;
          if (depth == 0) return s.substring(open + 1, i);
        }
      }
      return '';
    }

    final offenders = <String>{};
    for (final e in Directory('test').listSync()) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final name = e.path.split(Platform.pathSeparator).last;
      if (name == 'repump_guard_test.dart') continue;
      final source = e.readAsStringSync();
      final starts = <int>[
        for (final m in RegExp(r'\b(testWidgets|test)\s*\(').allMatches(source))
          m.start,
      ];
      final perTest = <int, List<String>>{};
      for (final m in RegExp(r'pumpWidget\s*\(').allMatches(source)) {
        var owner = -1;
        for (final s in starts) {
          if (s < m.start) {
            owner = s;
          } else {
            break;
          }
        }
        final args = argsOf(source, m.end - 1).replaceAll(RegExp(r'\s+'), ' ');
        perTest.putIfAbsent(owner, () => <String>[]).add(args);
      }
      for (final args in perTest.values) {
        if (args.length != args.toSet().length) {
          offenders.add(name);
          break;
        }
      }
    }

    final added = offenders.difference(register).toList()..sort();
    final gone = register.difference(offenders).toList()..sort();
    expect(
      added,
      isEmpty,
      reason: 'these files pump the same widget twice inside one test, which '
          'does not rebuild - give the second pump a key: $added',
    );
    expect(
      gone,
      isEmpty,
      reason: 'these files no longer do it - take them off '
          'test/repump_register.txt: $gone',
    );
  });
}
