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
  defaultValue: 55,
);

/// "v1.0.0 (build 41)": the one expression the update notice and the fault
/// report both print, so the two cannot disagree about which build he runs.
String get installedStamp => 'v$kAppVersion (build $kAppBuild)';
