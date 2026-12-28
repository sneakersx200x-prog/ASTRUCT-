// Getting an export out of the app, and an import back in.
//
// The file has to land where he looks for files, not in the app's own folder: a
// backup he cannot find is not a backup. On Android 10 and later that is the
// phone's Downloads folder through MediaStore, with no storage permission asked
// for; when the platform will not do that, the system share sheet is the way out
// - Drive, Files, WhatsApp - and the app says which of the two happened.
import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('astruct/files');

/// Where an export went.
enum ExportPlace {
  /// The phone's Downloads folder, under ASTRUCT/.
  downloads,

  /// Handed to the system share sheet.
  shared,

  /// It did not leave the app.
  failed,
}

/// What became of one export attempt.
class ExportResult {
  const ExportResult(this.place, [this.failure = '']);

  final ExportPlace place;

  /// 'write' | 'unsupported' | 'busy' | a platform code. Empty on success.
  final String failure;

  bool get ok => place != ExportPlace.failed;
}

/// Where an import's text came from.
class PickedText {
  const PickedText(this.text) : failure = null, cancelled = false;
  const PickedText.cancelled() : text = null, failure = null, cancelled = true;
  const PickedText.failed(this.failure) : text = null, cancelled = false;

  final String? text;
  final String? failure;
  final bool cancelled;
}

/// Writes the export into the phone's Downloads folder.
Future<ExportResult> saveToDownloads(
  String name,
  String text, {
  MethodChannel? channel,
}) async {
  final String? answer = await _call(
    'saveExport',
    <String, Object?>{'name': name, 'text': text},
    channel: channel,
  );
  if (answer == 'saved') return const ExportResult(ExportPlace.downloads);
  if (answer == 'unsupported') {
    return const ExportResult(ExportPlace.failed, 'unsupported');
  }
  return const ExportResult(ExportPlace.failed, 'write');
}

/// Hands the export to the system share sheet.
Future<ExportResult> shareExport(
  String name,
  String text, {
  MethodChannel? channel,
}) async {
  final String? answer = await _call(
    'shareExport',
    <String, Object?>{'name': name, 'text': text},
    channel: channel,
  );
  return answer == 'shared'
      ? const ExportResult(ExportPlace.shared)
      : const ExportResult(ExportPlace.failed, 'write');
}

/// The export, out of the app: Downloads when the platform allows it, the share
/// sheet when it does not. One call for the screen, so no screen decides this.
Future<ExportResult> exportOut(
  String name,
  String text, {
  MethodChannel? channel,
}) async {
  final ExportResult saved = await saveToDownloads(name, text, channel: channel);
  if (saved.ok) return saved;
  return shareExport(name, text, channel: channel);
}

/// Opens the system file picker and reads one file.
///
/// Null text with [PickedText.cancelled] is the engineer closing the picker,
/// which is not an error and not an empty project either.
Future<PickedText> pickExport({MethodChannel? channel}) async {
  try {
    final String? text = await (channel ?? _channel)
        .invokeMethod<String>('pickExport')
        .timeout(const Duration(minutes: 5));
    if (text == null) return const PickedText.cancelled();
    return PickedText(text);
  } on MissingPluginException {
    return const PickedText.failed('unsupported');
  } on PlatformException catch (e) {
    return PickedText.failed(e.code);
  } catch (_) {
    return const PickedText.failed('unreadable');
  }
}

Future<String?> _call(
  String method,
  Map<String, Object?> arguments, {
  MethodChannel? channel,
}) async {
  try {
    return await (channel ?? _channel)
        .invokeMethod<String>(method, arguments)
        .timeout(const Duration(seconds: 20));
  } on MissingPluginException {
    return 'unsupported';
  } on PlatformException catch (e) {
    return e.code;
  } catch (_) {
    return 'write';
  }
}
