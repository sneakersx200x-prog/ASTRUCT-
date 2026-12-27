// The page a module shows before its screen exists, photographed from inside
// the app: the app's own theme and fonts, on the phone width it ships on.
//
// Two pages are recorded because they are the two kinds of empty page there
// are: `beams`, where the engine is thirteen files and only the screen is
// missing, and `tables`, where there is no module at all. One screenshot of
// either would not show that the page tells them apart.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/nav_items.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/state/app_state.dart';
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
    l.addFont(
      Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
    );
    await l.load();
  }
}

void main() {
  for (final (String name, String id) in const <(String, String)>[
    ('placeholder_beams_ar', 'beams'),
    ('placeholder_tables_ar', 'tables'),
  ]) {
    testWidgets('placeholder page: $name', (WidgetTester tester) async {
      await _loadFonts();
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(430, 760);

      await tester.pumpWidget(
        AppScope(
          state: AppState(webFonts: false, isAr: true),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(Brightness.light, isAr: true),
            home: Scaffold(
              body: PlaceholderScreen(item: Nav.byId(id)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
