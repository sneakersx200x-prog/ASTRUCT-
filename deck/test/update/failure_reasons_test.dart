import 'package:astruct/update/download_report.dart';
import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every failure has its own name.
///
/// "the update failed" is not something anyone can fix. A phone in his hand is
/// the only place these show up, so the reason has to say which of them it was:
/// a 404 from the feed, a body the app could not read, a digest that does not
/// match, a file that stopped short, a release published with no digest, a
/// server error, a refused write, a full disk.
void main() {
  test('the check reasons are distinct', () {
    final List<String> reasons = <String>[
      CheckFailure.noNetwork,
      CheckFailure.timeout,
      CheckFailure.notFound,
      CheckFailure.server,
      CheckFailure.malformed,
      CheckFailure.noApk,
      CheckFailure.unsupported,
      CheckFailure.noVersion,
    ];
    expect(reasons.toSet(), hasLength(reasons.length));
    expect(reasons, containsAll(<String>['notfound', 'malformed']));
  });

  test('every download failure has a reason, and no two share one', () {
    final Map<String, DownloadFailure> seen = <String, DownloadFailure>{};
    for (final DownloadFailure f in DownloadFailure.values) {
      final String reason = downloadFailureReason(f);
      expect(reason, isNotEmpty, reason: '$f has no words');
      expect(seen.containsKey(reason), isFalse,
          reason: '$f and ${seen[reason]} both read "$reason"');
      seen[reason] = f;
    }
  });

  test('the four that look alike from a phone read differently', () {
    expect(downloadFailureReason(DownloadFailure.notFound), 'notfound');
    expect(downloadFailureReason(DownloadFailure.corrupt), 'digest mismatch');
    expect(downloadFailureReason(DownloadFailure.size), 'size mismatch');
    expect(downloadFailureReason(DownloadFailure.unverified),
        'no digest published');
  });

  // Each reason, measured by asking the check itself with an answer that
  // produces it. Reading the constants and finding them different proves the
  // names exist; it does not prove the app ever says the right one.
  group('the check answers with the reason it actually got', () {
    Future<ReleaseCheck> ask(FetchBody body) => checkForLatestRelease(
          fetch: (String url, Duration timeout) async => body,
        );

    test('a 404 from the feed is notfound', () async {
      final ReleaseCheck r = await ask(const FetchBody.failed(CheckFailure.notFound));
      expect(r.failure, CheckFailure.notFound);
      expect(r.release, isNull);
    });

    test('an answer that is not a release is malformed', () async {
      final ReleaseCheck r = await ask(const FetchBody.answer('<html>404</html>'));
      expect(r.failure, CheckFailure.malformed);
    });

    test('a release published without its APK is noapk, not malformed',
        () async {
      final ReleaseCheck r = await ask(const FetchBody.answer(
        '{"tag_name":"deck-1.0-45","assets":[]}',
      ));
      expect(r.failure, CheckFailure.noApk);
    });

    test('no signal and a timeout stay apart', () async {
      expect((await ask(const FetchBody.failed(CheckFailure.noNetwork))).failure,
          CheckFailure.noNetwork);
      expect((await ask(const FetchBody.failed(CheckFailure.timeout))).failure,
          CheckFailure.timeout);
      expect((await ask(const FetchBody.failed(CheckFailure.server))).failure,
          CheckFailure.server);
    });

    test('a release the app can read is an answer, not a failure', () async {
      final ReleaseCheck r = await ask(FetchBody.answer(
        '{"tag_name":"deck-1.0-45","assets":[{"name":"a.apk","size":10,'
        '"browser_download_url":"https://example.test/a.apk",'
        '"digest":"sha256:${'e' * 64}"}]}',
      ));
      expect(r.isOk, isTrue);
      expect(r.release!.build, 45);
    });
  });
}
