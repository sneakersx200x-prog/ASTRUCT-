import 'dart:io';

import 'package:astruct/release_identity.dart';
import 'package:flutter_test/flutter_test.dart';

/// The signing certificate is the app's identity, and it is written down once:
/// in this package, where the app checks its own signature against it at
/// launch. The build reads it from here - `tool/release.sh` takes the expected
/// certificate from this file rather than holding a copy - so the file the
/// workflow signs and the file the phone accepts cannot disagree about which
/// key signed it.
///
/// These tests exist for the drift that used to be possible: a fingerprint
/// copied into the workflow, going stale the day the key changed, passing a
/// file that the phone then refused.
void main() {
  test('the release certificate is a SHA-256 fingerprint', () {
    expect(
      RegExp(r'^([0-9A-F]{2}:){31}[0-9A-F]{2}$').hasMatch(kReleaseCertSha256),
      isTrue,
      reason: 'a certificate fingerprint is 32 colon-separated hex pairs',
    );
  });

  test('the build workflow signs through the release script', () {
    final File workflow = File('../.github/workflows/deck-apk.yml');
    expect(workflow.existsSync(), isTrue,
        reason: 'the deck build workflow is not where this test expects it');
    final String source = workflow.readAsStringSync();
    expect(source, contains('tool/release.sh'),
        reason: 'the workflow builds and signs through deck/tool/release.sh; a '
            'second copy of the signing path in the workflow is a copy that '
            'can drift from the one the app agrees with');
    expect(source, isNot(contains(kReleaseCertSha256)),
        reason: 'the fingerprint belongs in lib/release_identity.dart alone: '
            'the workflow and the script read it from there, and a copy here '
            'is the one that goes stale');
  });

  test('the release script takes the certificate from this file', () {
    final File script = File('tool/release.sh');
    expect(script.existsSync(), isTrue,
        reason: 'deck/tool/release.sh is the one release path');
    final String source = script.readAsStringSync();
    expect(source, contains('release_identity.dart'),
        reason: 'the script must read the expected certificate from the app\'s '
            'own identity file');
    expect(source, isNot(contains(kReleaseCertSha256)),
        reason: 'a fingerprint written into the script is a second copy that '
            'can disagree with the line the app checks at launch');
  });
}
