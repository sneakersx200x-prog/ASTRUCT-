// The site page: one place, and the three numbers with the page each was read
// on. The coordinate route and the picker end at the same row, and a place the
// tables do not name is refused on the page rather than snapped to the nearest.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/site/site_resolver.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/site/site_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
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
    await l.load();
  }
}

Widget _host(Widget child, AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    debugShowCheckedModeBanner: false,
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(_fonts);

  testWidgets('Cairo, read from the device: V, zone and a_g with their pages', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(Project(name: 'site page', modules: <String, Map<String, dynamic>>{}));
    addTearDown(state.dispose);

    await tester.pumpWidget(
      _host(
        SiteScreen(
          readFix: () async => SiteFix(
            lat: 30.01745,
            lon: 31.21808,
            accuracyM: 18,
            at: DateTime.utc(2026, 12, 30),
          ),
        ),
        state,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('استخدم موقعي'));
    await tester.pumpAndSettle();

    // The three numbers the tables give Cairo, and the page each came from.
    expect(find.textContaining('33'), findsWidgets);
    expect(find.textContaining('7-86'), findsWidgets);
    expect(find.textContaining('8-2-b'), findsWidgets);
    expect(find.textContaining('0.15'), findsWidgets);

    await expectLater(
      find.byType(SiteScreen),
      matchesGoldenFile('goldens/site_page_ar.png'),
    );
    clearLanguageOverride();
  });

  testWidgets('a place the tables do not name is refused on the page', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(Project(name: 'site page', modules: <String, Map<String, dynamic>>{}));
    addTearDown(state.dispose);

    await tester.pumpWidget(
      _host(
        SiteScreen(
          readFix: () async => SiteFix(
            lat: 27.0,
            lon: 24.0,
            accuracyM: 15,
            at: DateTime.utc(2026, 12, 30),
          ),
        ),
        state,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('استخدم موقعي'));
    await tester.pumpAndSettle();

    expect(find.text('الموقع مش في الجداول'), findsWidgets);
    expect(find.textContaining('coverage'), findsWidgets);
    clearLanguageOverride();
  });
}
