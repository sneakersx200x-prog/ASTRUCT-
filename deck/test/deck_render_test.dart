// The deck's own screens, rendered the way the deck drew them: 1440 x 810, the
// deck's page size. Run with --update-goldens to write test/goldens/*.png.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app.dart';

Future<void> _loadFonts() async {
  // The deck asks Google Fonts for Inter and IBM Plex Sans Arabic. A test has
  // no network, so both names are registered against a real face that is on
  // disk: the words render, and what is checked is the layout, not the letter
  // shapes.
  for (final e in {
    'Inter': 'assets/Manrope.ttf',
    'IBM Plex Sans Arabic': 'assets/Manrope.ttf',
    'Roboto': 'assets/Manrope.ttf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key);
    l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester t, String name) async {
    t.view.physicalSize = const Size(1440, 810);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const AstructApp(webFonts: false));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(AstructApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('dashboard, dark, 1440', (WidgetTester t) async {
    await shoot(t, 'deck_dashboard_dark_1440');
  });
}
