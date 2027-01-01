// The same Arabic page, pumped the two ways: without the Directionality the app
// wraps every page in (lib/app.dart), and with it. The first is the picture the
// host was giving; the second is the picture the user sees.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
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

Widget _app(AppState state, {required bool direction}) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    // The two directions, stated: the app's own (lib/app.dart, `isAr ? rtl :
    // ltr`) and the one a host that only sets `isAr: true` gets. Stated rather
    // than left to the default so the picture is the same one the host draws,
    // and so this test says which direction it means.
    builder: (BuildContext c, Widget? w) => Directionality(
      textDirection: direction ? TextDirection.rtl : TextDirection.ltr,
      child: w!,
    ),
    home: const Scaffold(body: PlanEditorScreen()),
  ),
);

Future<AppState> _open() async {
  final AppState state = AppState(isAr: true, webFonts: false);
  state.openProject(referenceProject(name: 'reference'));
  return state;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('before: a host that sets Arabic but not the direction draws it left to right', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = await _open();
    addTearDown(state.dispose);
    await tester.pumpWidget(_app(state, direction: false));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/host_direction_ltr.png'),
    );
  });

  testWidgets('after: the direction the app gives an Arabic page', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = await _open();
    addTearDown(state.dispose);
    await tester.pumpWidget(_app(state, direction: true));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/host_direction_rtl.png'),
    );
  });
}
