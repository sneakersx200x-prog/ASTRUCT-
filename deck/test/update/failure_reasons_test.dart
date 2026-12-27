import 'package:astruct/update/download_report.dart';
import 'package:astruct/update/release_check.dart';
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
}
