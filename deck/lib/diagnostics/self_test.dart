// The three things that cannot be checked from a desk, checked in one tap.
//
// On a phone, three questions have no answer until they are asked there: does
// the app find a folder it can write to, does a real fault reach the record, and
// can it photograph the screen it is on. Each one can fail silently - a folder
// that is not there, a record that writes nowhere, a picture that is a blank
// image - and each one fails in the same way a working one does: nothing on
// screen.
//
// So this runs all three and says what happened, in the words a person can read
// on a phone: where the faults are, what the last one was, whether a picture
// came out, and what did not work. It is one call, so a single button can run
// it, and it never claims a step succeeded that did not.
import 'crash_log.dart';
import 'feedback_capture.dart';
import 'feedback_entry.dart';
import 'feedback_store.dart';

/// What one run of the self-test came to.
class DiagnosticsSelfTest {
  const DiagnosticsSelfTest({
    required this.faultFile,
    required this.faultOnDisk,
    required this.reportFolder,
    required this.reportFile,
    required this.pictureTaken,
    required this.problems,
  });

  /// Where the fault record is, or null when the app could not find a folder
  /// for it - which is itself the answer to the first question.
  final String? faultFile;

  /// True when the deliberate fault was read back from the file, not only from
  /// memory. A record that lives in memory and nowhere else is lost the moment
  /// the app closes, which is exactly when it is needed.
  final bool faultOnDisk;

  /// The folder the defect reports are kept in.
  final String reportFolder;

  /// The report this run wrote, or null when the write failed.
  final String? reportFile;

  final bool pictureTaken;

  /// Everything that did not work, each one its own sentence. Empty means all
  /// three passed.
  final List<String> problems;

  bool get ok => problems.isEmpty;

  /// The whole run as a few lines a person can read on a phone.
  String get summary {
    final StringBuffer out = StringBuffer()
      ..writeln('faults: ${faultFile ?? 'no folder found'}')
      ..writeln('fault recorded: ${faultOnDisk ? 'yes' : 'no'}')
      ..writeln('reports: $reportFolder')
      ..writeln('report written: ${reportFile ?? 'no'}')
      ..writeln('picture: ${pictureTaken ? 'yes' : 'no'}');
    if (problems.isEmpty) {
      out.write('all three worked');
    } else {
      out.write('did not work:');
      for (final String p in problems) {
        out.write('\n- $p');
      }
    }
    return out.toString();
  }
}

/// Runs the three checks and returns what happened.
///
/// [faultPath] and [reportRoot] are a test's own folders; the app passes
/// nothing and the platform's own folders are used.
Future<DiagnosticsSelfTest> runDiagnosticsSelfTest({
  required String language,
  required String theme,
  FeedbackStore? store,
  String? faultPath,
  String? reportRoot,
  bool takePicture = true,
}) async {
  final List<String> problems = <String>[];

  // 1. A fault, deliberately, through the same door the app's own faults use.
  final String? previousPath = CrashLog.overridePath;
  if (faultPath != null) CrashLog.overridePath = faultPath;
  CrashLog.record(
    StateError('self-test: a deliberate fault, so the record can be read back'),
    StackTrace.current,
    kind: 'selftest',
    where: 'diagnostics self-test',
  );
  await CrashLog.pending;
  final String? faultFile = CrashLog.overridePath ?? await CrashLog.path();
  final List<String> lines = await CrashLog.read();
  final bool onDisk = lines.any((String l) => l.contains('selftest'));
  if (!onDisk) {
    problems.add(
      'the fault was not found in the record: '
      '${faultFile ?? 'no folder the app can write to'}',
    );
  }
  CrashLog.overridePath = previousPath;

  // 2. A picture of the screen that is up.
  String? shot;
  String? shotName;
  if (takePicture) {
    shot = await captureScreenBase64();
    if (shot == null) {
      problems.add(
        'no picture: the screen could not be photographed on this build',
      );
    } else {
      shotName = 'shot-${DateTime.now().microsecondsSinceEpoch}.b64';
    }
  }

  // 3. The report, written where he can find it.
  final FeedbackStore files =
      store ?? FeedbackStore(files: await _filesAt(reportRoot));
  String? reportFile;
  String folder = '';
  try {
    folder = await files.describeFolder();
    final FeedbackEntry entry = await captureReport(
      screen: 'self-test',
      subtitle: 'diagnostics',
      language: language,
      theme: theme,
      note: 'a deliberate report, made by the self-test',
      shot: shotName,
    );
    await files.add(entry, shotBase64: shot);
    reportFile = '${entry.id}.json';
  } catch (e) {
    // A report that cannot be written is the third question's answer, and it is
    // said out loud rather than shown as "saved".
    problems.add('the report was not written: $e');
  }

  return DiagnosticsSelfTest(
    faultFile: faultFile,
    faultOnDisk: onDisk,
    reportFolder: folder,
    reportFile: reportFile,
    pictureTaken: shot != null,
    problems: problems,
  );
}

/// The report files for a folder, or the platform's own when [root] is null.
Future<FeedbackFiles> _filesAt(String? root) => openFeedbackFiles(rootPath: root);
