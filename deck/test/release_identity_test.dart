import 'dart:io';

import 'package:astruct/release_identity.dart';
import 'package:flutter_test/flutter_test.dart';

/// The signing certificate is the app's identity, and it is written down in two
/// places that have to agree: this package (where it is documented) and the
/// build workflow (where it is checked against the keystore before a build).
///
/// A fingerprint that drifts between the two is the failure this test exists
/// for: the workflow would pass a file that the phone refuses, or refuse a file
/// that is right.
void main() {
  test('the release certificate is a SHA-256 fingerprint', () {
    expect(
      RegExp(r'^([0-9A-F]{2}:){31}[0-9A-F]{2}$').hasMatch(kReleaseCertSha256),
      isTrue,
      reason: 'a certificate fingerprint is 32 colon-separated hex pairs',
    );
  });

  test('the build workflow checks the same certificate', () {
    final File workflow = File('../.github/workflows/deck-apk.yml');
    expect(workflow.existsSync(), isTrue,
        reason: 'the deck build workflow is not where this test expects it');
    final String source = workflow.readAsStringSync();
    expect(source, contains(kReleaseCertSha256),
        reason: 'the workflow checks a different certificate from the one in '
            'lib/release_identity.dart');
  });
}
