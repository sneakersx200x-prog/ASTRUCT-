// The one thing the app asks the network.
//
// THE FEED HAS TO STAY PUBLIC. The app asks `releases/latest` with no token, on
// purpose: a token in a binary is a token on every phone that installs it. The
// address below is the releases repository, not the code, because the code goes
// private when the app is finished.
//
// The answer only ever adds a gate to the app. Every failure - no network, a
// timeout, an HTTP error, a rate limit, a body that is not what was expected, a
// platform whose build has no network stack - leaves the app opening and
// working exactly as it did. He works on sites with no signal, and a version
// check must never be able to stop a working build from starting.

import 'release_check.dart';
import 'release_manifest.dart';
import 'release_source_io.dart'
    if (dart.library.html) 'release_source_web.dart'
    as impl;

/// Where the newest release is published.
///
/// THIS IS NOT THE CODE REPOSITORY, ON PURPOSE. The code repository goes
/// private when the app is finished - his decision - and a private repository
/// answers an unauthenticated request with 404, which does not break the check
/// loudly: it turns the feature off in silence and the notice never comes
/// again. So the feed is a dedicated releases repository that stays public and
/// carries nothing but the published APK and its digest.
///
/// The constant is one line, and it is the only place this address appears. A
/// later tidy-up that points it back at the code repository kills updates for
/// every phone that is already out, with no error anywhere to notice.
const String kLatestReleaseUrl =
    'https://api.github.com/repos/sneakersx200x-prog/astruct-releases/releases/latest';

/// How long the app waits before it decides it does not know.
const Duration kReleaseCheckTimeout = Duration(seconds: 6);

/// How a fetch is made. The default is the real network; a test passes its own
/// so the mapping from an answer to a result can be read without a phone.
typedef ReleaseFetcher = Future<FetchBody> Function(
  String url,
  Duration timeout,
);

/// Asks what the newest release is, and says why when it cannot find out.
Future<ReleaseCheck> checkForLatestRelease({ReleaseFetcher? fetch}) async {
  final ask = fetch ?? impl.fetchLatestRelease;
  try {
    final fetched = await ask(kLatestReleaseUrl, kReleaseCheckTimeout);
    final body = fetched.body;
    if (body == null) {
      return ReleaseCheck.failed(fetched.failure ?? CheckFailure.noNetwork);
    }
    final info = ReleaseInfo.fromLatestReleaseJson(body);
    if (info == null) return const ReleaseCheck.failed(CheckFailure.malformed);
    return ReleaseCheck.ok(info);
  } catch (_) {
    return const ReleaseCheck.failed(CheckFailure.malformed);
  }
}
