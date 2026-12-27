// The build on the phone, in one place.
//
// He reads it on the home screen, the update check compares a published release
// against it, and a fault report names the build it came from instead of "the
// latest one". The number is the pubspec's, and `test/version_guard_test.dart`
// reads the pubspec and fails when the two disagree, so there is one place a
// release is set and no way for this file to drift from it.

/// The version, without the pubspec's "+build": "0.1.1".
const String kAppVersion = '0.1.1';

/// The build number the pubspec carries after "+": 41.
const int kAppBuild = 41;

/// "v0.1.1 (build 41)": the one expression the update notice and the fault
/// report both print, so the two cannot disagree about which build he runs.
String get installedStamp => 'v$kAppVersion (build $kAppBuild)';
