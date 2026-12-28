import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules the two halves of the check share, as data.
///
/// The table is the one the alarm on the Android side is held to as well
/// (`UpdateCheckReceiver.kt`): two builds published under one version, and a
/// phone on the earlier one, is the case it was written for. Without the build
/// the app tells him he is current while he is a build behind.
const List<List<Object?>> kBuildCases = <List<Object?>>[
  // latest version, latest build, installed version, installed build, newer
  <Object?>['1.17.0', 22, '1.17.0', 21, true],
  <Object?>['1.17.0', 22, '1.17.0', 22, false],
  <Object?>['1.16.1', null, '1.17.0', 22, false],
  <Object?>['1.17.0', 22, '1.16.1', 20, true],
  <Object?>['1.17.0', null, '1.17.0', null, false],
  <Object?>['1.17.0', null, '1.17.0', 21, false],
  // The build is the counter, so it decides whenever both sides carry one.
  <Object?>['1.0.0', 42, '1.0.0', 41, true],
  // "1.0" and "1.0.0" are the same release: compared as numbers with a missing
  // part counted as zero, one is not newer than the other.
  <Object?>['1.0', 41, '1.0.0', 41, false],
  // A release whose build is below the phone's is not an update, whatever its
  // version says: the build is the versionCode, and it only goes up.
  <Object?>['2.0.0', 5, '1.9.0', 41, false],
  // The rule, as decided: an update exists when the versionCode is greater, or
  // when it is equal and the name has moved forward. Android refuses a lower
  // versionCode and installs an equal one, so a name that moved with the same
  // code is still a release he has to be told about - otherwise the product
  // stays called 0.1.1 on his phone while 1.0.0 is what is being sold.
  <Object?>['1.0.1', 41, '1.0.0', 41, true],
  // The same code and a name that moved backwards is a downgrade, not an update.
  <Object?>['0.9.0', 41, '1.0.0', 41, false],
];

void main() {
  test('the published build cases', () {
    for (final List<Object?> c in kBuildCases) {
      expect(
        isNewerRelease(
          c[0]! as String,
          c[2]! as String,
          latestBuild: c[1] as int?,
          installedBuild: c[3] as int?,
        ),
        c[4],
        reason: 'latest ${c[0]}+${c[1]} against installed ${c[2]}+${c[3]}',
      );
    }
  });

  test('a tag carries its version and its build in both published shapes', () {
    final ReleaseInfo? plus = ReleaseInfo.fromLatestReleaseJson(_body('v1.13.0+14'));
    expect(plus!.version, '1.13.0');
    expect(plus.build, 14);
    expect(plus.stamp, '1.13.0+14');

    final ReleaseInfo? dash =
        ReleaseInfo.fromLatestReleaseJson(_body('v1.2.3-30-train'));
    expect(dash!.version, '1.2.3');
    expect(dash.build, 30);

    final ReleaseInfo? plain = ReleaseInfo.fromLatestReleaseJson(_body('v1.13.0'));
    expect(plain!.version, '1.13.0');
    expect(plain.build, isNull);
    expect(plain.stamp, '1.13.0');
  });

  test('the tag shape this repository actually publishes', () {
    // deck-1.0-41 is what the releases carry: a label, the version, the build.
    // Read as "no version" it answered malformed to the app's own release, and
    // the notice never appeared at all.
    final ReleaseInfo? real = ReleaseInfo.fromLatestReleaseJson(
      '{"tag_name":"deck-1.0-41","body":"deck build","html_url":"https://example.test/r",'
      '"assets":[{"name":"ASTRUCT-deck-1.0-41.apk","size":22350493,'
      '"browser_download_url":"https://example.test/ASTRUCT-deck-1.0-41.apk",'
      '"digest":"sha256:${'f' * 64}"}]}',
    );
    expect(real, isNotNull);
    expect(real!.version, '1.0');
    expect(real.build, 41);
    expect(real.stamp, '1.0+41');
    expect(real.hasVerifiableDigest, isTrue);
    expect(real.size, 22350493);
  });

  test('a tag that is not a version is not a release', () {
    expect(parseVersion('train'), isNull);
    expect(ReleaseInfo.fromLatestReleaseJson(_body('nightly')), isNull);
  });

  test('versions compare as numbers, not as text', () {
    expect(compareVersions('1.12.10', '1.12.9'), 1);
    expect(compareVersions('1.13', '1.13.0'), 0);
    expect(compareVersions('2.0.0', '1.99.99'), 1);
    expect(compareVersions('train', '1.0.0'), 0);
  });

  test('a release with no APK attached is not an update, and says which fault', () {
    // Two different faults, two different reasons: a release published without
    // its file is a publishing mistake someone fixes; a body that is not a
    // release at all is a code path. One reason for both sends the engineer to
    // the wrong place.
    const String noFiles = '{"tag_name":"v1.20.0+50","assets":[]}';
    expect(ReleaseInfo.read(noFiles).release, isNull);
    expect(ReleaseInfo.read(noFiles).failure, CheckFailure.noApk);

    const String onlyNotes =
        '{"tag_name":"v1.20.0+50","assets":[{"name":"notes.txt",'
        '"browser_download_url":"https://example.test/notes.txt"}]}';
    expect(ReleaseInfo.read(onlyNotes).failure, CheckFailure.noApk);

    expect(ReleaseInfo.read('<html>404</html>').failure, CheckFailure.malformed);
  });

  test('the digest decides whether a file can be verified at all', () {
    final ReleaseInfo? withDigest = ReleaseInfo.fromLatestReleaseJson(_body('v1.20.0+50'));
    expect(withDigest!.hasVerifiableDigest, isTrue);
    expect(withDigest.size, 1024);
    expect(withDigest.downloadUrl, startsWith('https://'));

    final ReleaseInfo? noDigest = ReleaseInfo.fromLatestReleaseJson(
      '{"tag_name":"v1.20.0+50","assets":[{"name":"a.apk",'
      '"browser_download_url":"https://example.test/a.apk"}]}',
    );
    expect(noDigest!.hasVerifiableDigest, isFalse);
    expect(noDigest.size, 0);
  });

  test('a body that is not JSON is not a release', () {
    expect(ReleaseInfo.fromLatestReleaseJson('<html>404</html>'), isNull);
    expect(ReleaseInfo.fromLatestReleaseJson('[]'), isNull);
  });
}

String _body(String tag) =>
    '{"tag_name":"$tag","body":"notes","html_url":"https://example.test/r",'
    '"assets":[{"name":"astruct.apk","size":1024,'
    '"browser_download_url":"https://example.test/astruct.apk",'
    '"digest":"sha256:${'a' * 64}"}]}';
