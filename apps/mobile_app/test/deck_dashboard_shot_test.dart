// The deck's dashboard, photographed from inside the app: the app's own theme,
// its own fonts, its own palette publication, and a project with its inputs
// entered - not a harness around the card.
//
// The lesson this file is built on: a defect read off an isolated harness was,
// four times in one day, a defect in the harness. So the frame here is the
// app's frame, the direction is the reader's, and the numbers are the numbers
// the engines give this building.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/design/deck_dashboard.dart';

import 'app_frame.dart';
import 'results_project_fixture.dart';

Future<void> _loadFonts() async {
  final manrope = <String>[
    'assets/fonts/Manrope-w400.ttf',
    'assets/fonts/Manrope-w600.ttf',
    'assets/fonts/Manrope-w700.ttf',
    'assets/fonts/Manrope-w800.ttf',
  ].where((String p) => File(p).existsSync()).toList();
  if (manrope.isNotEmpty) {
    final FontLoader l = FontLoader('Manrope');
    for (final String p in manrope) {
      l.addFont(Future<ByteData>.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await l.load();
  }
  for (final MapEntry<String, String> e in <String, String>{
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(
    WidgetTester t,
    String name, {
    required Brightness brightness,
    required bool arabic,
    double width = 360,
    double height = 2600,
  }) async {
    AppState.instance.setLanguage(arabic ? 'ar' : 'en');
    t.view.physicalSize = Size(width, height);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      appFrame(
        const DeckDashboardScreen(),
        brightness: brightness,
        language: arabic ? 'ar' : 'en',
      ),
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('deck dashboard, Arabic, dark, 360', (WidgetTester t) async {
    villaWithInputs();
    await shoot(t, 'deck_dashboard_ar_dark_360', brightness: Brightness.dark, arabic: true);
  });

  testWidgets('deck dashboard, Arabic, light, 360', (WidgetTester t) async {
    villaWithInputs();
    await shoot(t, 'deck_dashboard_ar_light_360', brightness: Brightness.light, arabic: true);
  });

  testWidgets('deck dashboard, Arabic, dark, wide window', (WidgetTester t) async {
    villaWithInputs();
    await shoot(
      t,
      'deck_dashboard_ar_dark_wide',
      brightness: Brightness.dark,
      arabic: true,
      width: 1024,
      height: 1400,
    );
  });

  testWidgets('deck dashboard, no project, Arabic, dark, 360', (WidgetTester t) async {
    AppState.instance.project = null;
    await shoot(t, 'deck_dashboard_ar_noproject_360', brightness: Brightness.dark, arabic: true);
  });
}
