// Two pictures for the review, not goldens: the floors row after the overflow
// fix, and a refusal sentence in Arabic.
@Tags(<String>['golden'])
library;

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/inputs/floors_section.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

Widget _app(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

Widget _plain(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(_fonts);

  testWidgets('floors section at 390', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    await tester.pumpWidget(_app(FloorsSection(
      project: Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'storeyHeights': <double>[3.2, 3.0, 3.0, 3.0],
        },
      }),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/review_floors.png'));
  });

  testWidgets('footings refusal in Arabic', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    await tester.pumpWidget(_plain(FootingsScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/review_refusal.png'));
  });
}
