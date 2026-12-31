// The fonts a screenshot needs, and a way to refuse one that does not have them.
//
// A golden taken without the Arabic font prints tofu boxes, and one taken
// without the icon font prints a square where every icon goes. Both look like
// ordinary pictures. A square where a chevron belongs reads as a checkbox, and
// a box where a letter belongs reads as a missing letter: two findings in one
// day came from exactly those two pictures, and neither was a defect in the app.
//
// So the picture refuses rather than lies: [loadShotFonts] loads what the page
// draws with, and [shot] throws if it was not called first.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The faces the app draws with: the Arabic face, the Latin face, and the icon
/// font. Each path is checked, so a moved asset fails here instead of in a
/// picture nobody reads closely.
const Map<String, String> kShotFonts = <String, String>{
  'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
  'Inter': 'assets/fonts/Inter.ttf',
  'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
};

bool _loaded = false;

/// The faces that actually finished loading. A loader that is created and not
/// awaited, or one whose family never resolves, is how a picture comes out as
/// boxes while the code reads as if it loaded three fonts.
final Set<String> loadedFaces = <String>{};

/// Loads every face in [kShotFonts]. Call it once per file, in `setUpAll`.
Future<void> loadShotFonts() async {
  for (final MapEntry<String, String> face in kShotFonts.entries) {
    final File file = File(face.value);
    if (!file.existsSync()) {
      throw StateError(
        'the ${face.key} font is not at ${face.value}: a picture drawn without '
        'it prints boxes, not words or icons',
      );
    }
    final FontLoader loader = FontLoader(face.key);
    loader.addFont(
      Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
    );
    await loader.load();
    loadedFaces.add(face.key);
  }
  if (loadedFaces.length != kShotFonts.length) {
    throw StateError(
      'only ${loadedFaces.length} of ${kShotFonts.length} faces loaded '
      '(${loadedFaces.join(', ')}): a picture drawn now prints boxes',
    );
  }
  _loaded = true;
}

/// A golden of [finder], refused unless the fonts were loaded first.
Future<void> shot(WidgetTester tester, Finder finder, String path) async {
  if (!_loaded) {
    throw StateError(
      'shot("$path") before loadShotFonts(): the picture would print boxes '
      'where the words and the icons go',
    );
  }
  await expectLater(finder, matchesGoldenFile(path));
}
