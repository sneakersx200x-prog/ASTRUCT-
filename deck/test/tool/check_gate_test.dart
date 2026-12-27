import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The gate fails when the analyzer fails, and not only when the analyzer is
// unhappy with the code.
//
// The analyze step used to end in `|| true` and then count `error •` lines in
// the captured output. Counting the text is right for warnings and infos, but
// it read a crashed analyzer as a clean one: a tool that never ran prints no
// error line, so the count came out 0 and the gate said green on the crash.
// This test runs the real `tool/check.sh` with a `flutter` on PATH that answers
// `--version` and `pub` and then fails `analyze` with 127, which is what a
// missing or broken toolchain looks like. The gate has to stop.
//
// It also covers the other half: a `flutter` that runs analyze and exits 0 with
// an empty report is a clean tree, and the gate must not invent a failure from
// the absence of text.
void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('check-gate');
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// A `flutter` that answers the way a real one does for everything but the
  /// analyzer, whose behaviour [analyzeBody] decides.
  void stubFlutter(String analyzeBody) {
    final f = File('${tmp.path}/flutter');
    f.writeAsStringSync('''#!/usr/bin/env bash
case "\$1" in
  --version) echo "Flutter 3.50.3 • channel stable"; exit 0 ;;
  analyze) $analyzeBody ;;
  *) exit 0 ;;
esac
''');
    Process.runSync('chmod', <String>['+x', f.path]);
  }

  ProcessResult runCheck() => Process.runSync(
        'bash',
        <String>['tool/check.sh'],
        workingDirectory: Directory.current.path,
        environment: <String, String>{
          'PATH': '${tmp.path}:${Platform.environment['PATH'] ?? ''}',
          'HOME': Platform.environment['HOME'] ?? tmp.path,
        },
      );

  test('a crashed analyzer stops the gate', () {
    // 127 is what a shell returns for a command it could not run, and what a
    // toolchain that is not installed returns. The analyzer printed nothing.
    stubFlutter('echo "flutter: command not found" >&2; exit 127');
    final r = runCheck();
    final out = '${r.stdout}\n${r.stderr}';
    expect(r.exitCode, isNot(0),
        reason: 'check.sh passed with an analyzer that never ran:\n$out');
    expect(out.toLowerCase(), contains('analyze'),
        reason: 'the gate failed, but nothing said the analyzer was the '
            'reason, so the next reader cannot tell a crash from a bad test');
  });

  test('an analyzer that ran and reported nothing does not fail the gate', () {
    stubFlutter('echo "No issues found!"; exit 0');
    final r = runCheck();
    expect(r.exitCode, 0,
        reason: 'a clean analyzer must not be turned into a failure:\n'
            '${r.stdout}\n${r.stderr}');
  });
}
