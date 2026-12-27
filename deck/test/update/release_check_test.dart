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

  test('the check asks the releases repository, not the code', () {
    // The code repository goes private when the app is finished, and a private
    // one answers 404 to this request: the check would stop in silence. So the
    // feed is its own repository, and this test is what stops a tidy-up from
    // pointing it back at the code.
    expect(kLatestReleaseUrl, endsWith('/releases/latest'));
    expect(kLatestReleaseUrl, contains('astruct-releases'));
    expect(kLatestReleaseUrl, isNot(contains('ASTRUCT-/releases')));
  });
}
