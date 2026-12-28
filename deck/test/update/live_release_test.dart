import 'dart:io';

import 'package:astruct/app_version.dart';
import 'package:astruct/update/apk_download.dart';
import 'package:astruct/update/download_report.dart';
import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:astruct/update/release_source.dart';
import 'package:astruct/update/update_gate.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real release, fetched and downloaded once, exactly as the phone does it.
///
/// Every other test here answers a question about a body or a socket this
/// machine made up. This one asks the question the app asks - what is the newest
/// release, is it newer than the build on the phone, and is the file it points
/// at the file it says it is - against the release feed and the 22 MB it
/// publishes. A fake that agrees with itself proves nothing about that.
///
/// It is skipped, not failed, when there is no network or the feed answers with
/// an error: a CI runner that cannot reach GitHub is not a broken app, and a
/// red run for it would teach everyone to ignore this test.
void main() {
  test('the newest published release parses, compares and downloads', () async {
    final ReleaseCheck check = await checkForLatestRelease();
    if (!check.isOk) {
      markTestSkipped('the feed answered ${check.failure}; no network here');
      return;
    }
    final ReleaseInfo release = check.release!;
    expect(release.hasVerifiableDigest, isTrue,
        reason: 'a release without a published digest cannot be installed, so '
            'the update would never work: ${release.stamp}');
    expect(release.size, greaterThan(1000000));
    expect(release.downloadUrl, startsWith('https://'));

    // The build the deck shipped before this branch reports 0.1.1+41, so this
    // is the pair that has to work: it hears about the release, and the release
    // does not hear about itself.
    expect(
      UpdateGate.noticeDue(check,
          installedVersion: '0.1.1', installedBuild: 41),
      isTrue,
      reason: 'an installed 0.1.1+41 has to hear about ${release.stamp}',
    );
    expect(
      UpdateGate.noticeDue(check,
          installedVersion: release.version,
          installedBuild: release.build ?? kAppBuild),
      isFalse,
      reason: 'a phone already on ${release.stamp} must not be offered it',
    );

    final Directory dir = await Directory.systemTemp.createTemp('live-apk');
    addTearDown(() => dir.deleteSync(recursive: true));
    final DownloadResult result = await downloadApk(
      release.downloadUrl,
      expectedSha256: release.sha256,
      expectedSize: release.size,
      intoPath: dir.path,
      onProgress: (int received, int total) {},
    );
    expect(result.ok, isTrue,
        reason: 'the published file did not verify: '
            '${result.failure} ${result.detail}');
    final File file = File(result.path);
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), release.size,
        reason: 'the file that arrived is not the length the release published');
    expect(file.path.endsWith('astruct-update.apk'), isTrue);
    expect(File('${file.path}.part').existsSync(), isFalse,
        reason: 'a half file was left where a later launch would find it');
  }, timeout: const Timeout(Duration(minutes: 4)));
}
