// The deck's own screens, rendered the way the deck drew them.
//
// 1440 x 810 is the deck's page; 390 x 844 is the phone it also draws. Both
// languages and both grounds are rendered from the same tree, with the state
// built directly so a run does not depend on tapping the right icon.
//
// Run with --update-goldens to write test/goldens/*.png.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The deck asks Google Fonts for Inter and IBM Plex Sans Arabic. A test has no
/// network, so both names are registered against real faces on disk: Manrope
/// for the Latin, Noto Sans Arabic for the Arabic. What is checked is the
/// layout and the language, not the letter shapes.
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
    // With webFonts off the theme falls back to its own default family, so the
    // Arabic face is registered there too: otherwise every Arabic word is a row
    // of empty boxes and the render says nothing about the page.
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
    Size size = const Size(1440, 810),
    bool arabic = false,
    bool dark = true,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(
      isAr: arabic,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      webFonts: false,
    );
    addTearDown(state.dispose);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: Builder(
          builder: (BuildContext context) {
            final AppState s = AppScope.of(context);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              themeMode: s.themeMode,
              theme: AppTheme.build(Brightness.light, isAr: s.isAr, webFonts: false),
              darkTheme: AppTheme.build(Brightness.dark, isAr: s.isAr, webFonts: false),
              builder: (BuildContext context, Widget? child) => Directionality(
                textDirection: s.isAr ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              ),
              home: const AppShell(),
            );
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('desktop dark en', (WidgetTester t) async => shoot(t, 'deck_desktop_dark_en'));
  testWidgets('desktop light en', (WidgetTester t) async => shoot(t, 'deck_desktop_light_en', dark: false));
  testWidgets('desktop dark ar', (WidgetTester t) async => shoot(t, 'deck_desktop_dark_ar', arabic: true));
  testWidgets('desktop light ar', (WidgetTester t) async => shoot(t, 'deck_desktop_light_ar', arabic: true, dark: false));
  testWidgets('phone dark ar', (WidgetTester t) async => shoot(t, 'deck_phone_dark_ar', size: const Size(390, 844), arabic: true));
  testWidgets('phone dark en', (WidgetTester t) async => shoot(t, 'deck_phone_dark_en', size: const Size(390, 844)));
  testWidgets('phone light ar', (WidgetTester t) async => shoot(t, 'deck_phone_light_ar', size: const Size(390, 844), arabic: true, dark: false));
}
