// Two pictures for the review of the soil-number fix, on a project saved
// before the move: only the older keys hold the numbers.
//
// 1. the footings page: a pad is designed, on the number the project has
// 2. the soil card: it prints the number and says which old field it came from
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/inputs/soil_section.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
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
        l.addFont(
            Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// A project saved before the move: every number in the older key, the soil
/// card's own keys empty.
Project _old() => Project(
  name: 'مشروع قديم',
  modules: <String, Map<String, dynamic>>{
    'footings': <String, dynamic>{
      'qAllow': 200.0,
      'foundingDepth': 2.0,
      'soilDensity': 20.0,
      'cover': 50,
      'fcu': 30,
      'fy': 400,
      'serviceRatio': 1.4,
      'concreteDensity': 25,
    },
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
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
    'slab': <String, dynamic>{'fcu': 30, 'fy': 400},
  },
);

Widget _plain(Widget child, AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
    debugShowCheckedModeBanner: false,
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: child),
  ),
);

Widget _app(Widget child, AppState s) => AppScope(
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

void main() {
  setUpAll(_fonts);

  testWidgets('an old project designs its pad', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    final AppState s = AppState(webFonts: false)..isAr = true;
    addTearDown(s.dispose);
    s.openProject(_old());
    await tester.pumpWidget(_plain(const FootingsScreen(), s));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/review_legacy_footings.png'));
  });

  testWidgets('the soil card says where the number came from',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    final AppState s = AppState(webFonts: false)..isAr = true;
    addTearDown(s.dispose);
    final Project p = _old();
    s.openProject(p);
    await tester.pumpWidget(_app(SoilSection(project: s.project), s));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/review_legacy_soil.png'));
  });
}
