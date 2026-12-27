import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The gate reads the analyzer's exit code, and the three cases are three
// different answers.
//
// The analyze step used to end in `|| true` and then count `error •` lines in
// the captured output. Counting the text is right for warnings and infos, but
// it read a crashed analyzer as a clean one: a tool that never ran prints no
// error line, so the count came out 0 and the gate said green on the crash.
//
//   exit 0    it ran and found nothing        -> the gate passes
//   exit 1    it ran and found something      -> the gate fails, with the count
//   anything  it did not run (127, 139, ...)  -> the gate fails, and says so
//             in different words, because "the analyzer is broken" and "the code
//             is broken" are two different mornings for whoever reads the log
//
// The step is run on its own (`tool/check.sh analyze`) so a later step cannot
// decide the answer: a test that ran the whole script would go red for the
// Arabic baseline and report it as an analyzer failure.
void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('check-gate');
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// A `flutter` that answers the version check and `pub`, and whose `analyze`
  /// does whatever [analyzeBody] says.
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

  /// The step, with the stub named through `FLUTTER` rather than put on PATH.
  ///
  /// A stub on PATH shadows the name for every command the script runs, so the
  /// guard would be changing the environment it measures. The script runs one
  /// binary, and it reads its name from here.
  ProcessResult runAnalyzeStep() => Process.runSync(
        'bash',
        <String>['tool/check.sh', 'analyze'],
        workingDirectory: Directory.current.path,
        environment: <String, String>{
          'FLUTTER': '${tmp.path}/flutter',
          'PATH': Platform.environment['PATH'] ?? '',
          'HOME': Platform.environment['HOME'] ?? tmp.path,
        },
      );

  String outputOf(ProcessResult r) => '${r.stdout}\n${r.stderr}';

  test('exit 0 with nothing to report is a clean analysis', () {
    stubFlutter('echo "No issues found!"; exit 0');
    final r = runAnalyzeStep();
    expect(r.exitCode, 0,
        reason: 'a clean analyzer must not be turned into a failure:\n'
            '${outputOf(r)}');
  });

  test('exit 1 fails the gate with the count', () {
    stubFlutter(r'''echo "  error • undefined name x • lib/a.dart:1:1 • undefined_identifier"; exit 1''');
    final r = runAnalyzeStep();
    final out = outputOf(r);
    expect(r.exitCode, isNot(0), reason: 'an analyzer error passed the gate:\n$out');
    expect(out, contains('errors=1'),
        reason: 'the gate failed but did not count the error:\n$out');
  });

  test('an analyzer that never ran fails the gate, in its own words', () {
    // 127 is what a shell returns for a command it could not find. The point is
    // that it prints no `error •` line, so the old count-based gate read it as
    // clean.
    stubFlutter('echo "flutter: command not found" >&2; exit 127');
    final r = runAnalyzeStep();
    final out = outputOf(r);
    expect(r.exitCode, isNot(0),
        reason: 'the gate passed with an analyzer that never ran:\n$out');
    expect(out, contains('did not run'),
        reason: 'the gate failed, but the log does not say the analyzer was the '
            'reason, so the next reader cannot tell a crash from a bad build:\n'
            '$out');
  });

  test('an error printed while the tool exited 0 still fails the gate', () {
    // The belt to the exit code's braces: a tool that prints an error and exits
    // 0 is not a clean tree either.
    stubFlutter(r'''echo "  error • undefined name x • lib/a.dart:1:1 • undefined_identifier"; exit 0''');
    final r = runAnalyzeStep();
    expect(r.exitCode, isNot(0),
        reason: 'an error printed with exit 0 passed the gate:\n${outputOf(r)}');
  });
}
