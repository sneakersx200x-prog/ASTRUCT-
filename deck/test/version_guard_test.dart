import 'dart:io';

import 'package:astruct/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

/// One version is set, in the pubspec, and this file reads it.
///
/// The update check compares a published release against these two numbers, and
/// a build that says the wrong version either misses its own update or offers
/// him the one he is already running.
void main() {
  test('the version constants are the pubspec version', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final RegExpMatch? line =
        RegExp(r'^version:\s*([0-9][^\s+]*)', multiLine: true)
            .firstMatch(pubspec);
    expect(line, isNotNull, reason: 'pubspec.yaml has no version line');
    final RegExpMatch? build =
        RegExp(r'^version:\s*[0-9][^\s+]*\+(\d+)', multiLine: true)
            .firstMatch(pubspec);
    expect(line!.group(1), kAppVersion);
    expect(int.parse(build!.group(1)!), kAppBuild);
    expect(installedStamp, 'v$kAppVersion (build $kAppBuild)');
  });
}
