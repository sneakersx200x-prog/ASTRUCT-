import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'feedback_entry.dart';
import 'feedback_export.dart';

Future<FeedbackExport> shareReport(
  FeedbackEntry entry,
  String? shotBase64,
) async {
  final List<String> written = <String>[];
  try {
    final Directory base = await getTemporaryDirectory();
    final Directory dir = Directory('${base.path}/feedback-out');
    if (!await dir.exists()) await dir.create(recursive: true);

    final File json = File('${dir.path}/${entry.id}.json');
    await json.writeAsString(
      const JsonEncoder.withIndent('  ').convert(entry.toJson()),
      flush: true,
    );
    written.add(json.path);

    File? png;
    if (shotBase64 != null && shotBase64.isNotEmpty) {
      png = File('${dir.path}/${entry.id}.png');
      await png.writeAsBytes(base64Decode(shotBase64), flush: true);
      written.add(png.path);
    }

    // share_plus 10: the files are the payload and the subject is what a mail
    // client puts in its subject line.
    await Share.shareXFiles(
      <XFile>[
        XFile(json.path, mimeType: 'application/json'),
        if (png != null) XFile(png.path, mimeType: 'image/png'),
      ],
      subject: '${entry.screen} · ${entry.id}',
    );
    return FeedbackExport(files: written);
  } catch (e) {
    // The files may still be on disk and openable; report the refusal with
    // them rather than as a failure that hides a report he can still send.
    return FeedbackExport(files: written, error: '$e');
  }
}
