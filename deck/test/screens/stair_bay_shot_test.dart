// شبكة البحر في صفحة السلم: الخلية قبل وبعد ما تحمل اسمها.
//
// الرسمة دي جوه بيئة تست، مش صورة من موبايل: نفس الثيم والخطوط، بس.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/stair/stair_screen.dart';
import 'package:astruct/engine/input/text/language.dart';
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

Project _project() => Project(
  name: 'stair bay',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'stairI': 1,
      'stairJ': 0,
    },
  },
);

void main() {
  setUpAll(_loadFonts);
  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);

  testWidgets('the bay grid, each cell carrying its own name', (WidgetTester tester) async {
    final String shot = Platform.environment['SHOT'] ?? 'after';
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    s.openProject(_project());
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        // The app wraps every page in this Directionality (lib/app.dart);
        // without it the host draws the Arabic page left to right and the
        // golden is a picture of a page the user never sees.
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        home: const Scaffold(body: StairScreen()),
      ),
    ));
    await tester.pump();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/shots/stair_bay_grid_$shot.png'));
  });
}
