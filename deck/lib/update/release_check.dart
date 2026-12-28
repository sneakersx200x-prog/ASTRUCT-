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

  /// The release is there and readable, and it has no APK attached.
  ///
  /// Its own reason, not [malformed]: "the release exists and the file is
  /// missing" is a publishing mistake someone fixes, and "the answer made no
  /// sense" is a code path. Merged into one, the engineer reads the first as
  /// the second and looks in the wrong place.
  static const String noApk = 'noapk';

  /// This build has no network stack to ask with.
  static const String unsupported = 'unsupported';

  /// The phone could not say which version it has installed.
  static const String noVersion = 'noversion';
}

/// The answer to "what is the newest release", with the reason when there is
/// none.
class ReleaseCheck {
  const ReleaseCheck.ok(ReleaseInfo this.release) : failure = null;
  const ReleaseCheck.failed(String this.failure) : release = null;

  final ReleaseInfo? release;
  final String? failure;

  bool get isOk => release != null;
}
