// The build on the phone, in one place.
//
// He reads it on the home screen, the update check compares a published release
// against it, and a fault report names the build it came from instead of "the
// latest one". The number is the pubspec's, and `test/version_guard_test.dart`
// reads the pubspec and fails when the two disagree, so there is one place a
// release is set and no way for this file to drift from it.

/// The version, without the pubspec's "+build": "1.0.0".
const String kAppVersion = '1.0.0';

/// The build number the pubspec carries after "+": 42.
const int kAppBuild = 42;

/// "v1.0.0 (build 41)": the one expression the update notice and the fault
/// report both print, so the two cannot disagree about which build he runs.
String get installedStamp => 'v$kAppVersion (build $kAppBuild)';
