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

/// The build number the pubspec carries after "+": 49.
const int kAppBuild = int.fromEnvironment(
  'ASTRUCT_BUILD',
  defaultValue: 58,
);

/// "v1.0.0 (build 41)": the one expression the update notice and the fault
/// report both print, so the two cannot disagree about which build he runs.
String get installedStamp => 'v$kAppVersion (build $kAppBuild)';

/// The commit the APK was built from, empty in a build that was not told.
///
/// A fault report names the build it came from; a build number says which
/// release, and the commit says which tree - the two answers a reader needs to
/// find the code that failed. The workflow passes `GITHUB_SHA`; a debug run or
/// a test carries nothing, and a report then says so instead of leaving the
/// field blank.
const String kAppCommit = String.fromEnvironment('ASTRUCT_COMMIT');
