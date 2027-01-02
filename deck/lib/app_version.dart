// The build on the phone, in one place.
//
// He reads it on the home screen, the update check compares a published release
// against it, and a fault report names the build it came from instead of "the
// latest one".
//
// The pubspec is the only place a release is written. `tool/release.sh` reads
// `version:` from it and hands the two halves to the build as --dart-define, so
// the number inside the APK is the number that was built rather than a copy
// someone remembered to edit. The values below are the fallback for a build
// that carries no define - a test, a debug run - and
// `test/version_guard_test.dart` reads the pubspec and fails when they drift
// from it.

/// The version, without the pubspec's "+build": "1.0.0".
const String kAppVersion = String.fromEnvironment(
  'ASTRUCT_VERSION',
  defaultValue: '1.0.0',
);

/// The build number the pubspec carries after "+": 67.
const int kAppBuild = int.fromEnvironment(
  'ASTRUCT_BUILD',
  defaultValue: 67,
);

/// "v1.0.0 (build 41)": the one expression the update notice and the fault
/// report both print, so the two cannot disagree about which build he runs.
String get installedStamp => 'v$kAppVersion (build $kAppBuild)';

/// What a screen prints for the build it runs. One seam, so a picture test can
/// fix it: a golden that carries a real build number moves every time the
/// pubspec's "+build" moves, and a baseline that moves on its own is a baseline
/// nobody reads. The default is the real stamp; only a test replaces it.
String Function() installedStampText = () => installedStamp;

/// The year the footer prints. It is a clock, so it is the same kind of value
/// as the save stamp: a golden that carries the current year is a baseline that
/// breaks every January, and the year a test renders is not a fact about the
/// code. The default is the real clock; a picture test fixes it.
int Function() footerYear = () => DateTime.now().year;

/// The commit the APK was built from, empty in a build that was not told.
///
/// A fault report names the build it came from; a build number says which
/// release, and the commit says which tree - the two answers a reader needs to
/// find the code that failed. The workflow passes `GITHUB_SHA`; a debug run or
/// a test carries nothing, and a report then says so instead of leaving the
/// field blank.
const String kAppCommit = String.fromEnvironment('ASTRUCT_COMMIT');
