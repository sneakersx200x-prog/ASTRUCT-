import 'dart:convert';
import 'dart:io';

import 'package:astruct/diagnostics/crash_log.dart';
import 'package:astruct/diagnostics/feedback_entry.dart';
import 'package:astruct/diagnostics/feedback_store.dart';
import 'package:astruct/diagnostics/self_test.dart';
import 'package:flutter_test/flutter_test.dart';

/// The self-test is the only way the three things that need a phone get checked,
/// so it is the one place that must never report a pass it did not see.
///
/// Every case here is a failure case first: no picture, a report that cannot be
/// written, a fault that does not reach the file. A self-test that says "all
/// three worked" when one did not is worse than no self-test at all.
class _Files implements FeedbackFiles {
  _Files({this.failWrites = false});

  final bool failWrites;
  final Map<String, String> files = <String, String>{};

  @override
  String get folderName => 'memory';

  @override
  Future<List<String>> names() async => files.keys.toList()..sort();

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String data) async {
    if (failWrites) throw const FileSystemException('no room on the device');
    files[name] = data;
  }

  @override
  Future<void> remove(String name) async => files.remove(name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('self-test');
    CrashLog.overridePath = '${dir.path}/faults.txt';
    await CrashLog.clear();
  });

  tearDown(() async {
    CrashLog.overridePath = null;
    await CrashLog.clear();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('a run with no picture still tells the truth', () async {
    final _Files files = _Files();
    final DiagnosticsSelfTest result = await runDiagnosticsSelfTest(
      language: 'ar',
      theme: 'dark',
      store: FeedbackStore(files: files),
      faultPath: '${dir.path}/faults.txt',
    );

    // There is no screen to photograph in a unit test, so the picture cannot be
    // taken - and that is exactly what it must say.
    expect(result.pictureTaken, isFalse);
    expect(result.problems.join('\n'), contains('no picture'));
    expect(result.ok, isFalse);
    // The other two still happened, and are reported as having happened.
    expect(result.faultOnDisk, isTrue);
    expect(result.reportFile, isNotNull);
    expect(files.files.keys, contains(result.reportFile));
    expect(result.summary, contains('fault recorded: yes'));
    expect(result.summary, contains('report written: ${result.reportFile}'));
  });

  test('a report that cannot be written says so instead of saying saved',
      () async {
    final DiagnosticsSelfTest result = await runDiagnosticsSelfTest(
      language: 'en',
      theme: 'light',
      store: FeedbackStore(files: _Files(failWrites: true)),
      faultPath: '${dir.path}/faults.txt',
    );
    expect(result.reportFile, isNull);
    expect(result.summary, contains('report written: no'));
    expect(result.problems.join('\n'), contains('the report was not written'));
  });

  test('a fault that never reaches the file is a failure, not a pass',
      () async {
    // A folder that cannot exist: the record keeps the line in memory and the
    // file is never written. On a phone that is a fault he cannot send.
    final String nowhere = '${dir.path}/no-such-folder/faults.txt';
    final DiagnosticsSelfTest result = await runDiagnosticsSelfTest(
      language: 'en',
      theme: 'dark',
      store: FeedbackStore(files: _Files()),
      faultPath: nowhere,
    );
    expect(result.faultOnDisk, isFalse);
    expect(result.summary, contains('fault recorded: no'));
    expect(result.problems.join('\n'), contains('not found in the record'));
  });

  test('a clean run has no problems to report', () async {
    // The one case where everything works, kept so the failure cases above
    // cannot be passing because the checks are broken.
    final _Files files = _Files();
    final DiagnosticsSelfTest result = await runDiagnosticsSelfTest(
      language: 'en',
      theme: 'dark',
      store: FeedbackStore(files: files),
      faultPath: '${dir.path}/faults.txt',
      takePicture: false,
    );
    expect(result.problems, isEmpty);
    expect(result.ok, isTrue);
    expect(result.summary, contains('all three worked'));
    final FeedbackEntry entry = FeedbackEntry.fromJson(
      Map<String, Object?>.from(
        jsonDecode(files.files[result.reportFile!]!) as Map,
      ),
    );
    expect(entry.screen, 'self-test');
    expect(entry.note, contains('deliberate'));
  });
}
