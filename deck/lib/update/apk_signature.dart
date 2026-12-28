import 'package:flutter/services.dart';

import '../release_identity.dart';

/// What the downloaded file's own signature says about who made it.
///
/// A digest proves the file is the one that was published. It does not prove
/// the file will install: Android replaces an app only with a file signed by the
/// same key, and refuses anything else with "app not installed" - on the phone,
/// with nothing on screen that says why. So the file is asked who signed it
/// before it is handed to the installer.
enum ApkSignature {
  /// Signed by the release key: this is a newer version of this app.
  matches,

  /// Signed by another key: Android will refuse it, and the reason is the key.
  other,

  /// No signature at all: Android will refuse it too.
  unsigned,

  /// The file could not be read, or this build has no Android side to read it.
  unreadable,
}

const MethodChannel _channel = MethodChannel('astruct/update');

/// A fingerprint in one shape, so two spellings of the same certificate compare
/// equal: the constant is written with colons and in capitals, and a platform
/// answer may come back without either.
String normalizeCertSha256(String value) =>
    value.replaceAll(':', '').replaceAll(' ', '').trim().toUpperCase();

/// Asks Android for the SHA-256 of the certificate that signed [path].
///
/// The answer is a decision, not a log line: [ApkSignature.matches] is the only
/// value the installer is allowed to see.
Future<ApkSignature> signatureOf(
  String path, {
  String expected = kReleaseCertSha256,
  MethodChannel? channel,
}) async {
  try {
    final String? cert = await (channel ?? _channel)
        .invokeMethod<String>('certificateOf', <String, Object?>{'path': path})
        .timeout(const Duration(seconds: 10));
    if (cert == null || cert.trim().isEmpty) return ApkSignature.unsigned;
    return normalizeCertSha256(cert) == normalizeCertSha256(expected)
        ? ApkSignature.matches
        : ApkSignature.other;
  } on MissingPluginException {
    // A build with no Android side: there is nothing to hand to an installer
    // either, and saying "unreadable" keeps the two apart.
    return ApkSignature.unreadable;
  } on PlatformException catch (e) {
    // The platform says a file it cannot read is not signed; either way it is
    // not installed, and the two are told apart for the record.
    return e.code == 'unsigned'
        ? ApkSignature.unsigned
        : ApkSignature.unreadable;
  } catch (_) {
    return ApkSignature.unreadable;
  }
}
