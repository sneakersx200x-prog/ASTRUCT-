// The words the reader sees on a cap that has no cover of its own.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child, {required bool withCover}) {
  final AppState s = AppState(webFonts: false);
  s.openProject(Project(
    name: 'test',
    modules: <String, Map<String, dynamic>>{
      'cover': <String, dynamic>{'crackSection': 'second'},
      if (withCover) 'footings': <String, dynamic>{'cover': 60},
    },
  ));
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: child),
    ),
  );
}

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
  testWidgets('a cap with no cover of its own says the 75 is assumed',
      (WidgetTester tester) async {
    await _fonts();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpWidget(_host(const PileCapScreen(), withCover: false));
    await tester.pumpAndSettle();
    final Finder f = find.text('الغطا (مم) · افتراضي ٧٥');
    expect(f, findsOneWidget);
    await expectLater(find.byKey(const ValueKey<String>('pileCap-cover')), matchesGoldenFile('goldens/cap_assumed_cover.png'));
  });

  testWidgets('a cap that holds a cover prints its own label',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpWidget(_host(const PileCapScreen(), withCover: true));
    await tester.pumpAndSettle();
    expect(find.text('الغطا (مم) · افتراضي ٧٥'), findsNothing);
  });
}
