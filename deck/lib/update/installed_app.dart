// What this phone is actually running.
//
// The pubspec's version is what was built; the package's is what is installed.
// They are the same on a phone that installed the build it was given, and they
// are not the same when it did not - a phone still on the previous release, or
// an APK whose pubspec was not bumped before it was packed. The update check
// asks the phone, because a notice built on the wrong number is a notice that
// offers him the build he already has, and he pays 22 MB of his data to find
// out.
//
// The pubspec's numbers are still the fallback: a platform with no package
// information (a test, a browser) gets them, and says so, rather than the check
// going quiet.
import 'package:package_info_plus/package_info_plus.dart';

import '../app_version.dart';

/// The build on the phone: the version name and the number Android holds as the
/// versionCode.
class InstalledBuild {
  const InstalledBuild(this.version, this.build, {this.fromPackage = true});

  final String version;
  final int? build;

  /// False when the numbers came from the pubspec because the platform would not
  /// say: the check still works, but it is comparing against what was built.
  final bool fromPackage;

  @override
  String toString() =>
      'v$version${build == null ? '' : ' (build $build)'}'
      '${fromPackage ? '' : ' [from the build, not the phone]'}';
}

/// How the phone's own numbers are read. A test passes its own.
typedef PackageInfoReader = Future<PackageInfo> Function();

/// What is installed, read from the phone itself.
Future<InstalledBuild> installedAppVersion({PackageInfoReader? read}) async {
  try {
    final PackageInfo info = await (read ?? PackageInfo.fromPlatform)();
    final int? build = int.tryParse(info.buildNumber.trim());
    return InstalledBuild(info.version, build);
  } catch (_) {
    // No package information on this platform. The build's own numbers are the
    // best answer left, and [fromPackage] says they are not the phone's.
    return const InstalledBuild(kAppVersion, kAppBuild, fromPackage: false);
  }
}
