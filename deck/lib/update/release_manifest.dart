// What the newest published release is, read from the app's own releases.
//
// The APK he installs is published as a release on the app's repository, so
// publishing a release is the whole update: the app asks for the newest one at
// launch, and nothing else has to be edited and no new build has to go out for
// the app to learn about it. Everything here is parsing and comparison, so it
// is tested without a network and without a phone.

import 'dart:convert';

/// A published release, as much of it as the app acts on.
class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.downloadUrl,
    this.sha256 = '',
    this.size = 0,
    this.notes = '',
    this.pageUrl = '',
    this.build,
  });

  /// The version without the tag's leading "v" and without its build:
  /// "v1.13.0+14" gives "1.13.0".
  final String version;

  /// The build number the tag carries after "+", or null when it carries
  /// none. The app compares it when the versions are equal: a release is a
  /// build as well as a version, and a phone that is one build behind is a
  /// phone that has to hear about it.
  final int? build;

  /// The release as one string, build included: "1.13.0+14", or "1.13.0"
  /// when the tag carried no build. This is what the log line records and what
  /// a dismissal remembers, so closing one build's notice does not silence the
  /// next build's.
  String get stamp => build == null ? version : '$version+$build';

  /// The APK itself, as the release publishes it.
  final String downloadUrl;

  /// The published SHA-256 of the APK, lower-case hex, empty when the release
  /// does not publish one. A file that does not match it is never installed.
  final String sha256;

  /// How many bytes the release says the APK is, or 0 when it does not say.
  ///
  /// The hash is the real check, but the length is the cheap one: it is known
  /// before a byte of the file is hashed, and a download that stopped early
  /// says so in the file's own size rather than only in the digest at the end.
  /// A file whose length is not this number is deleted and never offered.
  final int size;

  /// True when the release published a hash the app can actually check a
  /// download against. A missing or malformed one means nothing can be
  /// verified, and nothing unverified is installed.
  bool get hasVerifiableDigest => RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256);

  /// What the release says changed. Empty when it says nothing.
  final String notes;

  /// The release page, for a reader who wants to see the notes.
  final String pageUrl;

  /// Reads the JSON of GitHub's latest-release response.
  ///
  /// Null for anything the app cannot act on: a body that is not an object, a
  /// tag with no version in it, or a release with no APK attached. A null is
  /// never shown to him; it is the app carrying on exactly as it did.
  static ReleaseInfo? fromLatestReleaseJson(String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final tag = decoded['tag_name'];
    if (tag is! String || parseVersion(tag) == null) return null;
    final assets = decoded['assets'];
    if (assets is! List) return null;
    String? apk;
    var digest = '';
    var size = 0;
    for (final asset in assets) {
      if (asset is! Map) continue;
      final name = asset['name'];
      final url = asset['browser_download_url'];
      if (name is! String || url is! String) continue;
      if (!name.toLowerCase().endsWith('.apk')) continue;
      if (!url.startsWith('https://')) continue;
      apk = url;
      final publishedSize = asset['size'];
      if (publishedSize is int && publishedSize > 0) size = publishedSize;
      // GitHub publishes "sha256:<hex>" beside every asset it stores. It is
      // what makes a downloaded file checkable before it is installed.
      final published = asset['digest'];
      if (published is String && published.startsWith('sha256:')) {
        digest = published.substring('sha256:'.length).toLowerCase();
      }
      break;
    }
    if (apk == null) return null;
    final notes = decoded['body'];
    final page = decoded['html_url'];
    return ReleaseInfo(
      version: tagVersion(tag),
      build: parseBuild(tag),
      downloadUrl: apk,
      sha256: digest,
      size: size,
      notes: notes is String ? notes : '',
      pageUrl: page is String ? page : '',
    );
  }
}

/// A release that is there but carries no file the app can install.
///
/// The feed answered, so this is not a broken feed: it is a release that was
/// published without its APK, and saying so is the difference between "the
/// server is down" and "whoever published forgot the file".
bool latestReleaseHasNoApk(String body) {
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    return false;
  }
  if (decoded is! Map) return false;
  final tag = decoded['tag_name'];
  if (tag is! String || parseVersion(tag) == null) return false;
  final assets = decoded['assets'];
  if (assets is! List) return false;
  for (final asset in assets) {
    if (asset is! Map) continue;
    final name = asset['name'];
    final url = asset['browser_download_url'];
    if (name is! String || url is! String) continue;
    if (name.toLowerCase().endsWith('.apk') && url.startsWith('https://')) {
      return false;
    }
  }
  return true;
}

/// The dotted version a tag carries: "v1.12.3", "1.12.3+13", "v1.2.3-30-train"
/// and "deck-1.0-41" give [1, 12, 3] / [1, 2, 3] / [1, 0]. Null when there is
/// no version in it at all.
///
/// The version is the first number with a dot in it, not the first number in
/// the string and not the number at the front. Both mistakes have shipped:
/// splitting "1.2.3-30-train" on "." gave "3-30-train" as the last part, so the
/// whole tag read as no version; and reading only the front made every tag this
/// repository actually publishes - "deck-1.0-41" - unreadable, so the app
/// answered "malformed" to its own release and the notice never appeared.
List<int>? parseVersion(String text) {
  final String s = text.trim();
  // A dotted run first: it is the version in every shape published here. A tag
  // with no dot in the version ("v2") still reads, from the first number.
  final match = _dottedVersion.firstMatch(s) ?? _versionAtStart.firstMatch(s);
  if (match == null) return null;
  final parts = <int>[];
  for (final piece in match.group(1)!.split('.')) {
    final n = int.tryParse(piece);
    if (n == null || n < 0) return null;
    parts.add(n);
  }
  return parts.isEmpty ? null : parts;
}

/// A version: at least one dot, so a date or a build number in a tag is not
/// mistaken for one.
final RegExp _dottedVersion = RegExp(r'(\d+(?:\.\d+)+)');

/// The version at the front, for a tag whose version carries no dot.
final RegExp _versionAtStart = RegExp(r'^[vV]?(\d+(?:\.\d+)*)');

/// A build written after the version: the "-30-" in "v1.2.3-30-train" and the
/// "-41" in "deck-1.0-41". Whatever follows it (a branch label) is not part of
/// the number.
final RegExp _dashBuild = RegExp(r'-(\d+)(?:-|$)');

/// The version as it is written on screen: "v1.12.3" gives "1.12.3".
String bareVersion(String text) {
  final s = text.trim();
  if (s.startsWith('v') || s.startsWith('V')) return s.substring(1);
  return s;
}

/// The tag's version alone: "v1.13.0+14" and "v1.2.3-30-train" both give
/// "1.13.0" / "1.2.3", which is what the screens print and what the version
/// comparison reads. A tag with no number in it comes back as it was written,
/// minus a leading "v", so nothing is invented.
String tagVersion(String tag) {
  final parts = parseVersion(tag);
  if (parts == null) return bareVersion(tag.split('+').first);
  return parts.join('.');
}

/// The build a tag carries, or null when it carries none or the number cannot
/// be read.
///
/// Three shapes are published on this repository and all have to read:
/// "v1.13.0+14" (the build after a plus, the pubspec's own form), "v1.2.3-30-train"
/// (the build after the version, then the branch the APK was built from) and
/// "deck-1.0-41" (the shape the deck's releases carry: a label, the version,
/// the build). "v1.13.0" gives null: a release that names no build is build 0
/// and cannot claim to be ahead of a phone that has one.
int? parseBuild(String text) {
  final s = text.trim();
  final plus = s.indexOf('+');
  if (plus >= 0) {
    final rest = s.substring(plus + 1).trim();
    if (rest.isEmpty) return null;
    final n = int.tryParse(rest);
    if (n == null || n < 0) return null;
    return n;
  }
  // The build is the dash-number after the version, not the first dash-number
  // in the string: "deck-1.0-41" has none before the version, and a tag that
  // carried a year first would otherwise read the year as the build.
  final int versionEnd = _versionSpanEnd(s);
  final match = _dashBuild.firstMatch(s.substring(versionEnd));
  if (match == null) return null;
  final n = int.tryParse(match.group(1)!);
  if (n == null || n < 0) return null;
  return n;
}

/// Where the version in [text] ends, so the build is read from what follows it.
int _versionSpanEnd(String text) {
  final match = _dottedVersion.firstMatch(text) ?? _versionAtStart.firstMatch(text);
  return match == null ? 0 : match.end;
}

/// Positive when [a] is a newer release than [b], zero when they are the same
/// release, negative when [a] is older.
///
/// Compared as numbers and not as text: 1.12.10 is newer than 1.12.9, which a
/// string comparison gets backwards. A missing part counts as zero, so 1.13 and
/// 1.13.0 are the same release. Two strings with no version in them compare
/// equal, so nothing is ever gated on a number the app could not read.
int compareVersions(String a, String b) {
  final pa = parseVersion(a);
  final pb = parseVersion(b);
  if (pa == null || pb == null) return 0;
  final length = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < length; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x > y ? 1 : -1;
  }
  return 0;
}

/// True when [latest] is a release the installed build does not have.
///
/// The rule, in one sentence: an update exists when the build number (the
/// versionCode) is greater, or when it is equal and the version has moved
/// forward. Android refuses to install a lower versionCode and installs an equal
/// one, so a name that moved with the same code is still a release he has to be
/// told about - without it the product stays called 0.1.1 on his phone while
/// 1.0.0 is what is being sold.
///
/// The build decides whenever the two differ. The version decides when they are
/// equal, or when a build number is missing on either side; it compares as
/// numbers with a missing part counted as zero, so "1.0" and "1.0.0" are one
/// release and neither is newer - and a name that moved backwards with the same
/// code is a downgrade, not an update.
bool isNewerRelease(
  String latest,
  String installed, {
  int? latestBuild,
  int? installedBuild,
}) {
  if (parseVersion(latest) == null || parseVersion(installed) == null) {
    return false;
  }
  // A published release carries its build number in its tag, `v1.0.0-47`. A
  // release without one is not an update: the version name alone would decide,
  // and a name that reads newer than the installed one is exactly how a phone
  // on 1.0.0 (build 54) gets offered 1.18.3 (build 37) and goes backwards three
  // days. No number, no notice - a real release is published with its number,
  // and `release_source.dart` states that rule where the feed is read.
  if (latestBuild == null) return false;
  if (latestBuild != null &&
      installedBuild != null &&
      latestBuild != installedBuild) {
    return latestBuild > installedBuild;
  }
  return compareVersions(latest, installed) > 0;
}
