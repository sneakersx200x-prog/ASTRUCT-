// The project data screen as the user sees it.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/shot_ledger.dart';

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
    l.addFont(
        Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Widget _app(Widget child, {Project? project}) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  if (project != null) s.openProject(project);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('project data, grades entered', (WidgetTester tester) async {
    // Every picture this test takes is compared; a difference is collected and
    // reported at the end, not thrown at the first one.
    final ShotLedger shots = ShotLedger(
      tester: tester,
      known: const <String, String>{},
      prefix: 'goldens',
      log: (String m) => print('SHOT $m'),
    );
    await tester.binding.setSurfaceSize(const Size(390, 1100));
    useLanguageForSession('ar');
    await _fonts();
    final Project p =
        Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{
        'xSpans': <double>[5, 5, 5],
        'ySpans': <double>[6, 6],
        'floors': 5,
        'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
        'columnSideM': 0.50,
        'beamWidthM': 0.25,
        'slabThicknessM': 0.14,
      },
      'slab': <String, dynamic>{
        'fcu': 30.0,
        'fy': 400.0,
        'barDia': 16.0,
        'cover': 25.0
      },
      'cover': <String, dynamic>{'column': 25.0},
      'meta': <String, dynamic>{'client': 'م. عبدالرحمن'},
      'loads': <String, dynamic>{'extra': 1.5, 'live': 3.0},
      'footings': <String, dynamic>{'qAllow': 250.0, 'cover': 50.0},
      'soil': <String, dynamic>{'bearing': 180.0},
    });
    await tester.pumpWidget(_app(
        SizedBox(
          height: 1068,
          child: ProjectDataScreen(project: p),
        ),
        project: p));
    await tester.pump(const Duration(milliseconds: 300));
    await shots.shoot(find.byType(MaterialApp), 'project_data_top');
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('project-data-footer')),
    );
    await tester.pumpAndSettle();
    await shots.shoot(find.byType(MaterialApp), 'project_data');
    shots.report();
  });
}
