import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Produces a report from inside the app: the bytes a sheet builder makes are
/// written to the app's documents folder under a reports directory, and the
/// path comes back to the caller.
///
/// This is the piece the deck was missing. The report had a shell, a dictionary
/// and a slab builder that could produce a PDF in a test, and nothing in the
/// running app that called it: no screen had a button, and the class that used
/// to write the file - `ReportAction` in the old app - did not come across. So
/// "the report does not come out" was not a fault in the report; it was a wire
/// that was never run.
///
// The signature is the old app's, on purpose: a screen that moves across keeps
// calling `ReportAction.save(fileName: ..., build: ...)` and does not have to
// learn a new one.

/// Which step of making the file failed, and where. A screen prints this
/// verbatim, so the next attempt is evidence instead of another complaint.
class ReportFailure implements Exception {
  ReportFailure(this.step, this.path, this.cause);

  final String step;
  final String path;
  final Object cause;

  @override
  String toString() => 'The report stopped at: $step. '
      'Path: $path. What the platform said: $cause';
}

/// Thrown when a page is asked for with no project open. A report of the app's
/// demo building is not a report of the engineer's, and a note in a title block
/// is not a warning he reads before signing: the page is not made at all.
class NoProjectOpen implements Exception {
  @override
  String toString() =>
      'No project is open, so there is nothing to report. Open a project, or '
      'make one, and the page is made from its own numbers.';
}

/// What came of making the file.
///
/// [shared] is false when the file was written and the phone's share sheet was
/// not opened. The file is real and the engineer can still reach it, so that is
/// not a failure: calling it one would send him looking for a file that is
/// sitting on his phone.
class ReportSaved {
  ReportSaved(this.path, {this.shared = false, this.shareError});

  final String path;
  final bool shared;
  final Object? shareError;

  @override
  String toString() => shared
      ? 'saved and shared: $path'
      : 'saved: $path${shareError == null ? '' : ' (not shared: $shareError)'}';
}

class ReportAction {
  /// Writes the file and returns its path.
  ///
  /// [share] is accepted for the old signature and is not wired yet: the deck
  /// has no share sheet dependency, and a file written to the app's documents
  /// folder is the part that was missing. The path comes back either way, and
  /// [ReportSaved.shared] says which of the two happened, so a caller never has
  /// to guess.
  static Future<ReportSaved> save({
    required String fileName,
    required Future<List<int>> Function() build,
    bool share = true,
    Directory? directory,
    bool requireProject = false,
    bool hasProject = true,
  }) async {
    if (requireProject && !hasProject) {
      throw ReportFailure('no project open', fileName, NoProjectOpen());
    }
    List<int> bytes;
    try {
      bytes = await build();
    } catch (e) {
      throw ReportFailure('building the page', fileName, e);
    }
    Directory dir;
    try {
      dir = directory ?? await getApplicationDocumentsDirectory();
    } catch (e) {
      throw ReportFailure('finding the app documents folder', '(platform)', e);
    }
    final Directory folder = Directory('${dir.path}/reports');
    try {
      if (!folder.existsSync()) folder.createSync(recursive: true);
    } catch (e) {
      throw ReportFailure('making the reports folder', folder.path, e);
    }
    final File file = File('${folder.path}/$fileName');
    try {
      await file.writeAsBytes(bytes, flush: true);
    } catch (e) {
      throw ReportFailure('writing the PDF', file.path, e);
    }
    return ReportSaved(file.path);
  }

  /// A file name a man can find later: the member, then the project, cleaned of
  /// the characters a file system refuses.
  static String fileName(String member, String project) {
    String clean(String s) => s
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final String m = clean(member);
    final String p = clean(project);
    if (p.isEmpty) return '$m.pdf';
    return '$m - $p.pdf';
  }
}
