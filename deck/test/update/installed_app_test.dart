import 'package:astruct/app_version.dart';
import 'package:astruct/update/installed_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The number on the left of the notice comes from the phone, not from the
/// pubspec.
///
/// They are the same on a phone that installed the build it was given, and they
/// are not the same on a phone that did not - which is exactly the phone a
/// notice about "a new version" gets wrong, at 22 MB of his data.
void main() {
  test('the phone answers with its own version and build', () async {
    final InstalledBuild here = await installedAppVersion(
      read: () async => PackageInfo(
        appName: 'ASTRUCT',
        packageName: 'com.example.rc_design_suite_app',
        version: '0.9.7',
        buildNumber: '38',
      ),
    );
    expect(here.version, '0.9.7');
    expect(here.build, 38);
    expect(here.fromPackage, isTrue);
    expect(here.toString(), 'v0.9.7 (build 38)');
  });

  test('a build number that is not a number is no build, not a zero', () async {
    final InstalledBuild here = await installedAppVersion(
      read: () async => PackageInfo(
        appName: 'ASTRUCT',
        packageName: 'com.example.rc_design_suite_app',
        version: '1.0.0',
        buildNumber: 'build-41',
      ),
    );
    expect(here.build, isNull);
    // A phone that cannot say its build is compared on the version alone; a
    // made-up zero would make every release look newer.
    expect(here.toString(), 'v1.0.0');
  });

  test('a platform with no package information falls back and says so',
      () async {
    final InstalledBuild here = await installedAppVersion(
      read: () async => throw StateError('no package manager here'),
    );
    expect(here.version, kAppVersion);
    expect(here.build, kAppBuild);
    expect(here.fromPackage, isFalse);
    expect(here.toString(), contains('from the build, not the phone'));
  });
}
