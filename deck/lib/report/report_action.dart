import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/l10n.dart';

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
      tr('No project is open, so there is nothing to report. Open a project, '
          'or make one, and the page is made from its own numbers.');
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
  /// [share] opens the phone's own sheet, which is how the file reaches the
  /// engineer: Files, Drive, mail or a chat. A file written into the app's
  /// documents folder that nothing opens is a file nobody has.
  ///
  /// A share sheet that refuses is not a failed save: the file is written and
  /// [ReportSaved.shared] is false with the platform's own words beside it, so a
  /// caller never has to guess which of the two happened.
  static Future<ReportSaved> save({
    required String fileName,
    required Future<List<int>> Function() build,
    bool share = true,
    Directory? directory,
    bool requireProject = false,
    bool hasProject = true,
    String mimeType = 'application/pdf',
  }) async {
    if (requireProject && !hasProject) {
      throw ReportFailure(tr('no project open'), fileName, NoProjectOpen());
    }
    List<int> bytes;
    try {
      bytes = await build();
    } catch (e) {
      throw ReportFailure(tr('building the page'), fileName, e);
    }
    Directory dir;
    try {
      dir = directory ?? await getApplicationDocumentsDirectory();
    } catch (e) {
      throw ReportFailure(tr('finding the app documents folder'), '(platform)', e);
    }
    final Directory folder = Directory('${dir.path}/reports');
    try {
      if (!folder.existsSync()) folder.createSync(recursive: true);
    } catch (e) {
      throw ReportFailure(tr('making the reports folder'), folder.path, e);
    }
    final File file = File('${folder.path}/$fileName');
    try {
      await file.writeAsBytes(bytes, flush: true);
    } catch (e) {
      throw ReportFailure(tr('writing the PDF'), file.path, e);
    }
    if (share) {
      try {
        // share_plus 10: the files are the payload, and the subject is what a
        // mail client puts in the subject line.
        await Share.shareXFiles(
          <XFile>[XFile(file.path, mimeType: mimeType)],
          subject: fileName,
        );
      } catch (e) {
        // The file exists. Report it as saved, with the sheet's own words
        // beside it, rather than as a failure that hides a file he can open.
        return ReportSaved(file.path, shared: false, shareError: e);
      }
      return ReportSaved(file.path, shared: true);
    }
    return ReportSaved(file.path);
  }

  /// A file name a man can find later: the member, then the project, cleaned of
  /// the characters a file system refuses.
  static String fileName(String member, String project,
      {String extension = 'pdf'}) {
    String clean(String s) => s
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final String m = clean(member);
    final String p = clean(project);
    if (p.isEmpty) return '$m.$extension';
    return '$m - $p.$extension';
  }
}
