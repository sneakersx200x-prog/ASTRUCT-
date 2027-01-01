// The deck's own screens, rendered the way the deck drew them.
//
// 1440 x 810 is the deck's page; 390 x 844 is the phone it also draws. Both
// languages and both grounds are rendered from the same tree, with the state
// built directly so a run does not depend on tapping the right icon.
//
// Run with --update-goldens to write test/goldens/*.png.
//
// These are tagged `golden` and are NOT part of the CI gate. A golden carries
// the fonts of the machine that drew it: this machine renders the same tree
// with glyph edges 0.35 to 0.44 per cent different, and the unmodified tree
// fails the same way, so the pixels measure the renderer and not the code. A
// gate that goes red on a font teaches people to ignore it, which is worse than
// no gate. What the pixels were meant to catch - a block that moved, a number
// that changed, a word that vanished - is caught by the structural tests.
// Run it here, by hand, when the look of a screen is in question:
//   flutter test test/deck_render_test.dart
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_from_columns.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'fixtures/cover_fixture.dart';
import 'package:astruct/state/project_store.dart';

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
    l.addFont(
        Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    // With webFonts off the theme falls back to its own default family, so the
    // Arabic face is registered there too: otherwise every Arabic word is a row
    // of empty boxes and the render says nothing about the page.
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(
            Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  // The page prints when it saved, so a picture taken on the wall clock is a
  // baseline that fails a minute later. The clock is frozen the way the other
  // shot tests freeze it, and the golden is taken once on it.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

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
              theme: AppTheme.build(Brightness.light,
                  isAr: s.isAr, webFonts: false),
              darkTheme: AppTheme.build(Brightness.dark,
                  isAr: s.isAr, webFonts: false),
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
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('desktop dark en',
      (WidgetTester t) async => shoot(t, 'deck_desktop_dark_en'));
  testWidgets('desktop light en',
      (WidgetTester t) async => shoot(t, 'deck_desktop_light_en', dark: false));
  testWidgets('desktop dark ar',
      (WidgetTester t) async => shoot(t, 'deck_desktop_dark_ar', arabic: true));
  testWidgets(
      'desktop light ar',
      (WidgetTester t) async =>
          shoot(t, 'deck_desktop_light_ar', arabic: true, dark: false));
  testWidgets(
      'phone dark ar',
      (WidgetTester t) async => shoot(t, 'deck_phone_dark_ar',
          size: const Size(390, 844), arabic: true));
  testWidgets(
      'phone dark en',
      (WidgetTester t) async =>
          shoot(t, 'deck_phone_dark_en', size: const Size(390, 844)));
  testWidgets(
      'phone light ar',
      (WidgetTester t) async => shoot(t, 'deck_phone_light_ar',
          size: const Size(390, 844), arabic: true, dark: false));

  // The footings screen, on the phone, in both languages, and in the state
  // where some columns have no footing. The columns are the workbook's own
  // twelve, designed on 30/400 with the two end cases, so every number on the
  // page is the engine's.
  Future<void> shootFootings(
    WidgetTester t,
    String name, {
    bool arabic = false,
    ColumnsDesign? design,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(
      isAr: arabic,
      themeMode: ThemeMode.dark,
      webFonts: false,
    );
    addTearDown(state.dispose);
    final ColumnsDesign shown = design ??
        workbookReferenceDesign(
          const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
            fcu: 30,
            fy: 400,
            topEndCase: ColumnEndCase.two,
            bottomEndCase: ColumnEndCase.two,
          ),
        );
    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: arabic, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
          // The shell gives every screen its Scaffold; the shot stands in for
          // the shell here.
          home: Scaffold(body: FootingsScreen(design: shown)),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    // The four fields that must be entered are entered: a screen of empty
    // boxes says only that they are empty, and the table is what this shot is
    // for. They are typed, not defaulted, because that is how they arrive.
    for (final (String key, String value) in <(String, String)>[
      ('foundingDepth', '1.5'),
      ('cover', '75'),
      ('serviceRatio', '1.444969'),
    ]) {
      await t.enterText(find.byKey(ValueKey<String>(key)), value);
      await t.pump();
    }
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('footings phone ar', (WidgetTester t) async {
    await shootFootings(t, 'deck_footings_phone_ar', arabic: true);
  });
  testWidgets('footings phone en', (WidgetTester t) async {
    await shootFootings(t, 'deck_footings_phone_en');
  });
  testWidgets('footings phone ar, columns refused', (WidgetTester t) async {
    await shootFootings(
      t,
      'deck_footings_phone_ar_refused',
      arabic: true,
      design: () {
        // A design that ran, with two columns the frame never reached: the
        // rows are there, and those two are named instead of appearing on a
        // moment of zero.
        const ColumnsConfig config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
          fcu: 30,
          fy: 400,
          topEndCase: ColumnEndCase.two,
          bottomEndCase: ColumnEndCase.two,
        );
        return ColumnsDesign(
          config,
          workbookReferenceDesign(config).locations,
          unanalysed: const <String>['C8', 'C15'],
        );
      }(),
    );
  });
}
