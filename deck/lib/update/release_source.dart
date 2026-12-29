// The one thing the app asks the network.
//
// THE RELEASES HAVE TO STAY READABLE WITHOUT A TOKEN. The app asks
// `releases/latest` with no token, on purpose: a token in a binary is a token on
// every phone that installs it.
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
/// It is the releases of the app's own repository: that is where the APK he
/// installs is published, so publishing a release is the whole update - nothing
/// else has to be edited and no new build has to go out for the app to learn
/// about one.
///
/// The request carries no token, on purpose: a token in a binary is a token on
/// every phone that installs it. The releases therefore have to stay readable
/// without one; a repository that is not answers 404, which does not break the
/// check loudly - it turns the feature off in silence and the notice never comes
/// again. The check records that 404 in its log and in the fault record, so the
/// silence is at least visible afterwards.
///
/// The constant is one line, and it is the only place this address appears.
///
/// The rule for whoever publishes: a release tag ends with its build number,
/// `v1.0.0-47`, because that number is what the check compares first. A tag
/// without one is not an update - `isNewerRelease` refuses it - since the name
/// alone can read newer than the build on the phone while carrying a lower
/// build, and the notice would then walk the phone backwards.
const String kLatestReleaseUrl =
    'https://api.github.com/repos/sneakersx200x-prog/ASTRUCT-/releases/latest';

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
      // A 404 from `releases/latest` is not a broken feed: it is a repository
      // whose only releases are prereleases, which GitHub's own "latest"
      // endpoint skips by design. Nothing is published, and that is an answer.
      if (fetched.failure == CheckFailure.notFound) {
        return const ReleaseCheck.noRelease();
      }
      return ReleaseCheck.failed(fetched.failure ?? CheckFailure.noNetwork);
    }
    final info = ReleaseInfo.fromLatestReleaseJson(body);
    if (info == null) {
      // The feed answered and the app cannot use the answer. A release published
      // without its APK is not a broken feed, and the log has to say which of
      // the two it was.
      return ReleaseCheck.failed(
        latestReleaseHasNoApk(body)
            ? CheckFailure.noAsset
            : CheckFailure.malformed,
      );
    }
    return ReleaseCheck.ok(info);
  } catch (_) {
    return const ReleaseCheck.failed(CheckFailure.malformed);
  }
}
