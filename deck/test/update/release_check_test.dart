import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:astruct/update/release_source.dart';
import 'package:flutter_test/flutter_test.dart';

final String _good =
    '{"tag_name":"v1.20.0+50","assets":[{"name":"a.apk",'
    '"browser_download_url":"https://example.test/a.apk",'
    '"digest":"sha256:${'b' * 64}"}]}';

void main() {
  test('an answer the app can read becomes a release', () async {
    final ReleaseCheck result = await checkForLatestRelease(
      fetch: (String url, Duration timeout) async =>
          FetchBody.answer(_good),
    );
    expect(result.isOk, isTrue);
    expect(result.release!.version, '1.20.0');
  });

  test('a failed fetch carries its reason instead of throwing', () async {
    final ReleaseCheck result = await checkForLatestRelease(
      fetch: (String url, Duration timeout) async =>
          const FetchBody.failed(CheckFailure.notFound),
    );
    expect(result.isOk, isFalse);
    expect(result.failure, CheckFailure.notFound);
  });

  test('an answer that is not a release is named as that', () async {
    final ReleaseCheck result = await checkForLatestRelease(
      fetch: (String url, Duration timeout) async =>
          const FetchBody.answer('<html>rate limited</html>'),
    );
    expect(result.failure, CheckFailure.malformed);
  });

  test('a fetch that throws never escapes the check', () async {
    final ReleaseCheck result = await checkForLatestRelease(
      fetch: (String url, Duration timeout) async =>
          throw StateError('socket closed'),
    );
    expect(result.isOk, isFalse);
    expect(result.failure, CheckFailure.malformed);
  });

  test('the check asks the app\'s own releases, and only there', () {
    // One address, one place: the APK he installs is published on these
    // releases, so publishing a release is the whole update. A second feed
    // somewhere else would be a second thing to keep in step.
    expect(kLatestReleaseUrl, endsWith('/releases/latest'));
    expect(kLatestReleaseUrl, contains('sneakersx200x-prog/ASTRUCT-'));
  });
}
