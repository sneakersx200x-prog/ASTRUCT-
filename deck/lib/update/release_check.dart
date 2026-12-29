import 'release_manifest.dart';

/// What came back from the release endpoint, before it was read.
///
/// The failure is carried rather than thrown, because the app has to be able to
/// say why it found nothing. A check that fails silently is a check nobody can
/// diagnose on a phone that is not on a desk.
class FetchBody {
  const FetchBody.answer(String this.body) : failure = null;
  const FetchBody.failed(String this.failure) : body = null;

  final String? body;
  final String? failure;
}

/// Why the app could not find out which release is the newest.
class CheckFailure {
  /// No connection, or the name would not resolve.
  static const String noNetwork = 'nonetwork';

  /// The phone waited the whole timeout and got no answer.
  static const String timeout = 'timeout';

  /// The endpoint said there is no such release.
  static const String notFound = 'notfound';

  /// The endpoint answered, with an error.
  static const String server = 'server';

  /// An answer arrived and it was not the release the app can read.
  static const String malformed = 'malformed';

  /// The release is published without the file the app installs.
  ///
  /// Its own reason, not [malformed]: the feed is not broken, the release is
  /// incomplete, and a log that blames the feed sends the next reader to the
  /// wrong place.
  static const String noAsset = 'noasset';

  /// This build has no network stack to ask with.
  static const String unsupported = 'unsupported';

  /// The phone could not say which version it has installed.
  static const String noVersion = 'noversion';
}

/// The answer to "what is the newest release", with the reason when there is
/// none.
class ReleaseCheck {
  const ReleaseCheck.ok(ReleaseInfo this.release)
    : failure = null,
      noRelease = false;

  const ReleaseCheck.failed(String this.failure)
    : release = null,
      failure = this.failure,
      noRelease = false;

  /// The feed answered, and there is no published release to install.
  ///
  /// Its own answer, not a failure. `releases/latest` answers 404 while the
  /// repository holds only prereleases, which is the normal state between
  /// rounds: nothing is wrong with the app, the feed or the phone, there is
  /// simply nothing published yet. Counting it as a failure would say "could
  /// not check" on his phone about a phone that checked fine.
  const ReleaseCheck.noRelease()
    : release = null,
      failure = null,
      noRelease = true;

  final ReleaseInfo? release;
  final String? failure;

  /// True when the feed answered and named no release.
  final bool noRelease;

  bool get isOk => release != null;

  /// True when the check did not find out what the newest release is. A feed
  /// that answered "nothing published" did find out, and that is the difference
  /// this flag exists for.
  bool get isFailure => failure != null;
}
