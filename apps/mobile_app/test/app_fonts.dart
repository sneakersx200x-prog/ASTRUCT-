import 'dart:io';

import 'package:flutter/services.dart';

/// The app's own faces, loaded once for every test in this directory.
///
/// A golden that renders before the faces are loaded renders in a fallback
/// face, and a fallback face measures nothing: it produced two wrong numbers
/// (96 and 97 percent on screens that had moved by less than seven) before
/// this existed. [flutter_test_config.dart] runs [loadAppFonts] before any
/// test file's main, so no run can render without them.
bool _loaded = false;

Future<void> loadAppFonts() async {
  if (_loaded) return;
  _loaded = true;

  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    var any = false;
    for (final path in paths) {
      final file = File(path);
      if (!file.existsSync()) continue;
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
      any = true;
    }
    if (any) {
      await loader.load();
    } else {
      // Loud on purpose: a family with no file behind it is not a warning the
      // goldens can carry, they just draw boxes where the words belong.
      // ignore: avoid_print
      print('app_fonts: no font file found for family $family');
    }
  }

  // The family the plan sheet and every other painter names. pubspec ships one
  // static instance per weight and no variable file; a tree that carries only
  // the static files left this family unloaded, and the engine draws every
  // glyph of a missing family as a solid box - which is what the sheet's
  // dimensions, its axis letters and its scale bar became. Load whichever of
  // the two layouts the assets use, variable file first so a tree that has it
  // keeps rendering exactly as before.
  // A tree that ships only the static instances (pubspec registers one per
  // weight and no variable file) must still get this family: the engine draws
  // every glyph of a family it cannot find as a solid box, which is what the
  // sheet's dimensions, its axis letters and its scale bar became. The
  // variable file stays first, alone, where it exists, so a tree that has it
  // renders exactly as before.
  await load(
    'Manrope',
    File('assets/fonts/Manrope.ttf').existsSync()
        ? ['assets/fonts/Manrope.ttf']
        : [
            'assets/fonts/Manrope-w400.ttf',
            'assets/fonts/Manrope-w500.ttf',
            'assets/fonts/Manrope-w600.ttf',
            'assets/fonts/Manrope-w700.ttf',
          ],
  );
  await load('NotoSansArabic', ['assets/fonts/NotoSansArabic-Regular.ttf']);
  // The theme's first fallback face. Without it every Arabic string that takes
  // its style from the theme drew one solid box per glyph in the renders: the
  // sheet's rows were boxes while a paragraph in the default family was
  // readable, which read as "the row is still English" when it was Arabic that
  // never got a face.
  await load('IBMPlexSansArabic', [
    'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'assets/fonts/IBMPlexSansArabic-Medium.ttf',
    'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    'assets/fonts/IBMPlexSansArabic-Bold.ttf',
  ]);
  // The maths face. Without it every symbol in an equation card is drawn in
  // the test's fallback face, which paints one solid box per glyph: the
  // goldens showed four filled rectangles where q, b, f and gamma belong.
  await load('NotoSansMath', ['assets/fonts/NotoSansMath-Regular.ttf']);
  await load('MaterialIcons', [
    'test/fixtures/fonts/MaterialIcons-Regular.otf',
    'test/fixtures/fonts/MaterialIcons-Regular.otf',
  ]);
  // The default family a MaterialApp falls back to when a style names none.
  await load('Roboto', [
    'test/fixtures/fonts/DejaVuSans.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
  ]);
}
