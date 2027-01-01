// The settings page, as a picture, in the language he reads.
//
// He said there is no settings page. There was not: this holds the one that is
// there now, at the size he reads it, so a change to it is seen and not only
// compiled. The language and the theme are the two rows; the line under the app
// is the third card.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/settings_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/shell/top_bar.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/app_version.dart';

Future<void> _fonts() async {
  final Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  // The page prints when it saved, so a picture taken on the wall clock is a
  // baseline that fails a minute later. The clock is frozen the way the other
  // shot tests freeze it, and the golden is taken once on it.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);
  // The footer prints the build. A real build number in a golden moves with
  // every pubspec bump, so it is fixed the way the save clock is fixed.
  setUp(() => installedStampText = () => 'v0.0.0 (build 0)');
  tearDown(() => installedStampText = () => installedStamp);
  // The copyright year is a clock too: a golden that carries it breaks every
  // January, and the year is not a fact about the code.
  setUp(() => footerYear = () => 2026);
  tearDown(() => footerYear = () => DateTime.now().year);

  testWidgets('the settings page, Arabic, dark, at 360', (WidgetTester t) async {
    // The size he reads it at, so the picture is the page and not a wide
    // desktop rendering of it.
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: SafeArea(child: SettingsScreen())),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    // The three things the page is for, by their Arabic, so the picture below
    // is a picture of the page and not of an empty scaffold.
    expect(find.text('الإعدادات'), findsWidgets);
    expect(find.text('اللغة'), findsWidgets);
    expect(find.text('المظهر'), findsWidgets);
    expect(find.textContaining('ASTRUCT'), findsWidgets);

    await expectLater(
      find.byType(SettingsScreen),
      matchesGoldenFile('goldens/settings_ar_360.png'),
    );
  });

  testWidgets('the gear in the bar opens it, from whatever page is open',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(390, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.setNav('modules');

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const AppShell(),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    // The gear is in the bar of the page he was on - not the sidebar row, which
    // is a different door and is not on screen at this width.
    final Finder gear = find.descendant(
      of: find.byType(TopBar),
      matching: find.byIcon(Icons.settings_outlined),
    );
    expect(gear, findsOneWidget, reason: 'the bar has no gear');
    await t.tap(gear);
    await t.pump(const Duration(milliseconds: 300));

    expect(state.navId, 'settings',
        reason: 'the gear did not take the reader to the settings page');
    expect(find.text('الإعدادات'), findsWidgets);
    // And the line the app is under is on it.
    expect(find.textContaining('ASTRUCT'), findsWidgets);
  });
}
