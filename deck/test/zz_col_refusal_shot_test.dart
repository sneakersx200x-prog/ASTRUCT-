import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'support/screen_png.dart';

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
    final FontLoader l = FontLoader(e.key)
      ..addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// The sheet's building, with the grades left out - the state the red box is for.
Project _project() => Project(
      name: 'b501q',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4, 4],
          'floors': 5.0,
          'storeyHeights': <double>[3.5, 3, 3, 3, 3],
          'columnSideM': 0.5,
          'columnEndCase': 1,
          'columnBraceX': 1,
          'columnBraceY': 1,
          'braceConditions': true,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'loads': <String, dynamic>{
          'gConc': 25.0,
          'finishes': 1.995,
          'plaster': 0.4,
          'partitions': 1.0,
          'extra': 0.0,
          'roofFinishes': 2.0,
          'live': 2.0,
          'roofLive': 2.0,
        },
        'slab': <String, dynamic>{},
        'column': <String, dynamic>{'ke': 1.0},
      },
    );

void main() {
  final String tag = Platform.environment['SHOT'] ?? 'after';

  testWidgets('columns refusal, arabic', (WidgetTester tester) async {
    await _fonts();
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: ColumnsScreen()),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final File f = await savePng(tester, key, 'col-refusal-$tag');
    // ignore: avoid_print
    print('SHOT ${f.path}');
    clearLanguageOverride();
  });
}
