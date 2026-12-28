import 'package:flutter/foundation.dart';

import 'report_action.dart';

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
      // The failure's own words, not "something went wrong": a second attempt is
      // only better if the first said where it stopped.
      _message = e.toString();
      _state = ExportState.failed;
    } catch (e) {
      _message = '$e';
      _state = ExportState.failed;
    }
    notifyListeners();
  }
}
