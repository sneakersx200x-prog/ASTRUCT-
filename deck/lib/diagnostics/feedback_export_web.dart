import 'feedback_entry.dart';
import 'feedback_export.dart';

/// The browser build keeps no reports (see feedback_files_web.dart), so there
/// is nothing to hand over. Saying so is the answer; a share sheet with no file
/// behind it is worse than a sentence.
Future<FeedbackExport> shareReport(FeedbackEntry entry, String? shotBase64) async =>
    const FeedbackExport(
      error: 'browser session: reports are kept on the phone only',
    );
