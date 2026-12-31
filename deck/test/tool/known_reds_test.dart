import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The gate's parser, on the three answers it has to tell apart.
//
// The list is keyed by the test's NAME, and the expanded reporter prints the
// path in front of it:
//
//   16:17 +4017 ~1 -184: /home/runner/work/.../deck/test/shell/routes_test.dart: every screen the router opens has a row in the sidebar [E]
//
// The parser read that whole line, path included, as the name, so nothing it
// found could ever match a line of the list. On the first real run that showed
// up as `184 failing, 113 listed, 184 new, 113 to remove`: every failure new,
// every line stale, and the number on the screen wrong in both directions.
//
// Three cases, and each one is a different answer:
//
//   a name in the list that fails   -> nothing to report, the run passes
//   a name not in the list that fails -> `red and not in ...`, the run fails
//   a name in the list that passes  -> `listed as red and passing now`, fails
//
// A gate that is only right on the run it was written against is not a gate.
void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('known-reds');
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Runs the gate over [output] against [list] and returns its result.
  ProcessResult gate(String output, String list, {String code = '1'}) {
    final File log = File('${tmp.path}/suite.log')..writeAsStringSync(output);
    final File reds = File('${tmp.path}/known_reds.txt')
      ..writeAsStringSync(list);
    return Process.runSync('python3', <String>[
      'tool/known_reds.py',
      log.path,
      reds.path,
      code,
    ]);
  }

  const String path =
      '/home/runner/work/ASTRUCT-/ASTRUCT-/deck/test/shell/routes_test.dart';

  test('a listed name that fails is not a new red and the line stays', () {
    final ProcessResult r = gate(
      '16:17 +4017 ~1 -1: $path: every screen the router opens has a row [E]\n'
      '16:18 +4018 ~1 -1: Some tests failed.\n',
      'every screen the router opens has a row — old debt, measured on 1 Jan\n',
    );
    expect(r.stdout, isNot(contains('red and not in')));
    expect(r.stdout, isNot(contains('listed as red and passing now')));
    expect(r.exitCode, 0, reason: r.stdout.toString() + r.stderr.toString());
  });

  test('a name that is not in the list is reported as new', () {
    final ProcessResult r = gate(
      '16:17 +4017 ~1 -1: $path: something nobody wrote down [E]\n'
      '16:18 +4018 ~1 -1: Some tests failed.\n',
      'every screen the router opens has a row — old debt, measured on 1 Jan\n',
    );
    expect(r.stdout, contains('red and not in tool/known_reds.txt: something '
        'nobody wrote down'));
    expect(r.exitCode, 1);
  });

  test('a listed name that passes is reported as a line to remove', () {
    final ProcessResult r = gate(
      '16:18 +4018: All tests passed!\n',
      'a test that went green — old debt, fixed on 2 Jan\n',
      code: '0',
    );
    expect(r.stdout, contains('listed as red and passing now'));
    expect(r.exitCode, 1);
  });

  test('the path in front of the name is not part of the name', () {
    final ProcessResult r = gate(
      '16:17 +4017 ~1 -1: $path: a listed one [E]\n'
      '16:18 +4018 ~1 -1: Some tests failed.\n',
      'a listed one — measured on 1 Jan\n',
    );
    expect(r.stdout, contains('1 failing, 1 listed, 0 new, 0 to remove'));
    expect(r.exitCode, 0, reason: r.stdout.toString());
  });
}
