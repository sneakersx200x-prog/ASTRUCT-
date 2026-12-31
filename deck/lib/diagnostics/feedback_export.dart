// Getting a report off the phone.
//
// Nothing is uploaded: the app has no endpoint and a report is a file. The exit
// is the share sheet the PDF report already uses, so a report goes where a
// drawing goes - a chat, mail, a cable - and no copy of his project is left on
// a server nobody asked about.
//
// The picture is decoded to a real .png on the way out. The store keeps it as
// base64 text because the store is a text store; a file called .png that holds
// base64 opens as nothing, and a report he cannot look at is a report he cannot
// check before he sends it.
import 'feedback_entry.dart';
import 'feedback_export_io.dart'
    if (dart.library.html) 'feedback_export_web.dart' as impl;

/// What came of a share: the files handed over, or the reason they were not.
class FeedbackExport {
  const FeedbackExport({this.files = const <String>[], this.error});

  final List<String> files;
  final String? error;

  bool get ok => error == null;
}

Future<FeedbackExport> shareReport(FeedbackEntry entry, String? shotBase64) =>
    impl.shareReport(entry, shotBase64);
