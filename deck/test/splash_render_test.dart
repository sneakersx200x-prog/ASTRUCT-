// The start screen's still card, rendered at the phone's size (360 x 800 dp).
//
// The card is the last thing he sees before he presses ابدأ, so it is rendered
// in both languages and looked at, not assumed.
//
// Run with --update-goldens to write test/goldens/splash_still_*.png.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/splash/health.dart';
import 'package:astruct/splash/splash_screen.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester t, String name, {required bool arabic, bool dark = true}) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final HealthReport report = HealthReport.runAll(kHealthChecks);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(dark ? Brightness.dark : Brightness.light, isAr: arabic, webFonts: false),
        home: Scaffold(
          body: Directionality(
            textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
            child: SplashStillCard(report: report, onStart: () {}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(SplashStillCard),
      matchesGoldenFile('goldens/splash_still_$name.png'),
    );
  }

  testWidgets('start screen still, phone dark ar', (WidgetTester t) async {
    await shoot(t, 'dark_ar', arabic: true);
  });

  testWidgets('start screen still, phone dark en', (WidgetTester t) async {
    await shoot(t, 'dark_en', arabic: false);
  });

  testWidgets('start screen still, phone light ar', (WidgetTester t) async {
    await shoot(t, 'light_ar', arabic: true, dark: false);
  });

  testWidgets('start screen still, phone light en', (WidgetTester t) async {
    await shoot(t, 'light_en', arabic: false, dark: false);
  });
}
