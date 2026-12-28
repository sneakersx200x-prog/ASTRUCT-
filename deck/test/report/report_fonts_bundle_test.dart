// The PDF's three faces are in the app's bundle, not on a path.
//
// The PDF button failed for the engineer five times with PathNotFoundException:
// the loader read `assets/fonts/Manrope.ttf` as a file, which exists in a test
// run and in a desktop run and does not exist inside an APK. The loader asks
// `rootBundle` now. This holds the half a test can hold: every asset the loader
// names is on disk *and* declared in the pubspec, because a file that is not
// declared is a file that is not in the bundle, and that failure only shows up
// on a phone.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/report_fonts.dart';

void main() {
  test('every face the report loads is declared in the pubspec', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    for (final String asset in <String>[
      ReportFonts.latinAsset,
      ReportFonts.boldAsset,
      ReportFonts.arabicAsset,
    ]) {
      expect(File(asset).existsSync(), isTrue,
          reason: '$asset is named by the report and is not in the tree');
      final String folder = asset.substring(0, asset.lastIndexOf('/') + 1);
      expect(pubspec.contains('- $folder') || pubspec.contains('- $asset'),
          isTrue,
          reason: '$asset is in the tree and not declared under assets: in '
              'pubspec.yaml, so it is not in the APK and the PDF fails on the '
              'phone with PathNotFoundException');
    }
  });

  test('the three faces load from the asset bundle', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final ReportFonts fonts = await ReportFonts.load();
    expect(fonts, isNotNull);
  });
}
