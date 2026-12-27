// The flat slab photographed from inside the app: the app's own theme and
// fonts, on a phone and on a desktop, on the two tabs that carry numbers.
//
// Two states are recorded because they are the two a reader acts on: the
// numbers, and the checks with their keys and clauses.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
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
  final input = PileCapInput(
    lengthMm: 5200,
    widthMm: 5200,
    thicknessMm: 1500,
    coverMm: 75,
    columnXMm: 600,
    columnYMm: 600,
    puKn: 6000,
    pileDiameterMm: 600,
    pileCount: 9,
    pileCapacityKn: 1500,
    bottomBarMm: 20,
    fcu: 30,
    fy: 420,
    maxAggregateMm: 20,
    exposureWmaxMm: 0.20,
  );

  for (final (name, size) in const [
    ('pile_cap_phone', Size(430, 1600)),
    ('pile_cap_desktop', Size(1280, 1400)),
  ]) {
    testWidgets('pile cap screen: $name', (tester) async {
      await _loadFonts();
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;

      await tester.pumpWidget(
        AppScope(
          // The app in Arabic, not only the theme: the engine reads its own
          // language from the input layer, and a shot whose AppState stayed
          // English printed every engine sentence in English on an Arabic page.
          state: AppState(webFonts: false, isAr: true),
          child: MaterialApp(
            theme: AppTheme.build(Brightness.light, isAr: true),
            home: PileCapScreen(initial: input),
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
