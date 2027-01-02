import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import 'report_action.dart';
import 'set_report.dart' show SetReportEmpty;

/// What an export is doing, as a screen shows it.
enum ExportState { idle, working, done, failed }

/// The decision half of an export, with the writing taken out.
///
/// The button used to do both: it called the builder, called [ReportAction], and
/// held the state, so the only way to test what it decided was to let it write a
/// file - and a widget test cannot observe that write, because the I/O completes
/// on the real clock while the widget's await chain is bound to the test's own
/// zone. Four attempts to watch it failed for that reason.
///
/// So the decision is here: what to build, what to call it, what to show when it
/// works and what to show when it does not. [save] is injectable, and a test
/// passes one that answers at once. The file itself is proved on a device by an
/// integration test, which is where real I/O belongs.
class ExportController extends ChangeNotifier {
  ExportController({
    required this.member,
    required this.projectName,
    required this.build,
    Future<ReportSaved> Function({
      required String fileName,
      required Future<List<int>> Function() build,
    })? save,
    this.enabled = true,
  }) : _save = save ??
            (({
              required String fileName,
              required Future<List<int>> Function() build,
            }) =>
                ReportAction.save(fileName: fileName, build: build));

  final String member;
  final String projectName;
  final Future<List<int>> Function() build;
  final bool enabled;

  final Future<ReportSaved> Function({
    required String fileName,
    required Future<List<int>> Function() build,
  }) _save;

  ExportState _state = ExportState.idle;
  ExportState get state => _state;

  String? _path;
  String? get path => _path;

  String? _message;
  String? get message => _message;

  /// The name the file takes: the member and the project, which is the name a
  /// man looks for later.
  String get fileName => ReportAction.fileName(member, projectName);

  bool get canRun => enabled && _state != ExportState.working;

  /// What the button says when the file did not come out.
  String _wordsFor(ReportFailure e) {
    final Object cause = e.cause;
    if (cause is SetReportEmpty) {
      return tr('there is no design yet - design first, then the report');
    }
    if (cause is NoProjectOpen) {
      return tr(
        'No project is open, so there is nothing to report. Open a project, or '
        'make one.',
      );
    }
    return tr('the report did not come out - the reason is in the log');
  }

  Future<void> run() async {
    if (!canRun) return;
    _state = ExportState.working;
    _path = null;
    _message = null;
    notifyListeners();
    try {
      final ReportSaved saved =
          await _save(fileName: fileName, build: build);
      _path = saved.path;
      _state = ExportState.done;
    } on ReportFailure catch (e) {
      // The reader gets a sentence he can act on. `ReportFailure.toString` is
      // an engineering line - "The report stopped at: building the page. Path:
      // report.pdf. What the platform said: ..." - and it was printed under the
      // button as if it were the answer. The reason is logged; the screen says
      // what to do next.
      _message = _wordsFor(e);
      _state = ExportState.failed;
      debugPrint('report: $e');
    } catch (e) {
      _message = tr('the report did not come out - the reason is in the log');
      _state = ExportState.failed;
      debugPrint('report: $e');
    }
    notifyListeners();
  }
}
