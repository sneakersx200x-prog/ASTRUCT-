@Tags(<String>['golden'])
library;

// A scratch render of the code tables page at a 360 px phone, to look at the
// rows rather than assert them.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/tables/code_tables_screen.dart';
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

void main() {
  testWidgets('code tables at 360', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 2400));
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await _fonts();
    useLanguageForSession('ar');
    final AppState s = AppState(isAr: true, webFonts: false);
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        home: const Scaffold(body: SafeArea(child: CodeTablesScreen())),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(CodeTablesScreen),
        matchesGoldenFile('shots/zz_tables_360.png'));
  });
}
