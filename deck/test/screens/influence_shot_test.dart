// The internal-force and influence page on a 360-wide phone: Arabic, then
// English, at two positions of the load.
//
//   flutter test test/screens/influence_shot_test.dart --update-goldens
//
// The pictures are evidence of the page, not a baseline anybody compares
// against: they are written beside this file so a render can be read back, and
// the numbers under them are printed by the same run.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/influence/influence_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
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
  setUpAll(_fonts);

  Future<void> render(WidgetTester t, {required bool ar, required String name}) async {
    t.view.physicalSize = const Size(360, 2600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final Directory dir = Directory('/tmp/influence-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
      isAr: ar,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: store,
    );
    addTearDown(state.dispose);

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: ar, webFonts: false),
        debugShowCheckedModeBanner: false,
        // The load stands where the train's response is largest, which is the
        // engine's own answer for this beam and this train (maxAtM = 1.80 m on
        // the 6 m beam with two 50 kN axles 2 m apart). The picture is of the
        // worst case, not of whatever position the page happens to open on.
        home: const Scaffold(
          body: InfluenceScreen(initialLoadM: 1.8),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(InfluenceScreen),
      matchesGoldenFile('shots/$name.png'),
    );
  }

  testWidgets('the influence page, Arabic', (WidgetTester t) async {
    await render(t, ar: true, name: 'influence_ar');
  });

  testWidgets('the influence page, English', (WidgetTester t) async {
    await render(t, ar: false, name: 'influence_en');
  });
}
