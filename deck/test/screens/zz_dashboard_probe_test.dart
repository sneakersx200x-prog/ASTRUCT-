// The board, as the reader sees it, on the reference building.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/dashboard_screen.dart';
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

Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5], 'ySpans': <double>[4, 4, 4],
      'floors': 5.0, 'storeyHeights': <double>[3.5, 3, 3, 3, 3],
      'columnSideM': 0.5, 'beamWidthM': 0.25, 'slabThicknessM': 0.14,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0, 'finishes': 1.995, 'plaster': 0.4, 'partitions': 1.0,
      'extra': 0.0, 'roofFinishes': 2.0, 'live': 2.0, 'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    'column': <String, dynamic>{'ke': 1.0},
    'soil': <String, dynamic>{'bearing': 200.0, 'foundingDepth': 2.0, 'unitWeight': 18.0},
    'footings': <String, dynamic>{'cover': 50.0, 'fcu': 30.0, 'fy': 400.0, 'serviceRatio': 1.4, 'concreteDensity': 25.0},
    'cover': <String, dynamic>{'slab': 25.0, 'beam': 30.0, 'column': 40.0},
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('the dashboard, counted', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    final AppState s = AppState(webFonts: false)..isAr = true;
    addTearDown(s.dispose);
    s.openProject(_project());
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    final List<String> printed = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
    ];
    // ignore: avoid_print
    print('BOARD-SCREEN lines=${printed.where((String l) => l.contains('عد') || l.contains('فحص') || l.contains('%')).take(8).toList()}');
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/probe_dashboard.png'));
  });
}
