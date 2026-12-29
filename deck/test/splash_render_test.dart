// The start screen rendered over the clip's real frames at 360 x 800 dp.
//
// Two frames, chosen by measured brightness: the darkest (YAVG 24) and the
// lightest (YAVG 224). If the words survive the light frame, the scrim works.
//
// Run with --update-goldens to write test/goldens/splash_*.png.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/text/language.dart';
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

  Future<void> shoot(
    WidgetTester t,
    String name, {
    required String frame,
    required bool arabic,
    bool dark = true,
  }) async {
    // The language the app sets before it draws: the screen reads its words
    // from the dictionary, and a test that leaves the global at its default is
    // testing an app nobody runs.
    currentLanguage = arabic ? 'ar' : 'en';
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final Uint8List bg = File(frame).readAsBytesSync();
    // An image has to be decoded off the fake clock, or the frame renders black.
    late ui.Image still;
    await t.runAsync(() async {
      final ui.Codec codec = await ui.instantiateImageCodec(bg);
      still = (await codec.getNextFrame()).image;
    });
    final HealthReport report = HealthReport.runAll(kHealthChecks);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(dark ? Brightness.dark : Brightness.light, isAr: arabic, webFonts: false),
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              RawImage(image: still, fit: BoxFit.cover),
              const SplashBottomFade(),
              SafeArea(
                top: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Directionality(
                  textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
                    child: SplashOverlay(report: report, onStart: () {}),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/splash_$name.png'));
  }

  testWidgets('start over dark frame, ar', (WidgetTester t) async {
    await shoot(t, 'dark_frame_ar', frame: 'test/fixtures/frames/f_0.2.png', arabic: true);
  });

  testWidgets('start over dark frame, en', (WidgetTester t) async {
    await shoot(t, 'dark_frame_en', frame: 'test/fixtures/frames/f_0.2.png', arabic: false);
  });

  testWidgets('start over light frame, ar', (WidgetTester t) async {
    await shoot(t, 'light_frame_ar', frame: 'test/fixtures/frames/f_6.0.png', arabic: true);
  });

  testWidgets('start over light frame, en', (WidgetTester t) async {
    await shoot(t, 'light_frame_en', frame: 'test/fixtures/frames/f_6.0.png', arabic: false);
  });

  testWidgets('start over light frame, light theme, ar', (WidgetTester t) async {
    await shoot(t, 'light_frame_light_theme_ar',
        frame: 'test/fixtures/frames/f_6.0.png', arabic: true, dark: false);
  });
}
