// The plan screen as the user sees it, for review before more is built on it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/plan/plan_screen.dart';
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

Widget _app(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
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
  testWidgets('plan screen, a three by two grid', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2300));
    useLanguageForSession('ar');
    await _fonts();
    final Project p = Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{
        'xSpans': <double>[5, 5, 5],
        'ySpans': <double>[6, 6],
        'floors': 5,
        'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
        'columnSideM': 0.5,
        'beamWidthM': 0.25,
        'slabThicknessM': 0.14,
      },
    });
    await tester.pumpWidget(_app(SizedBox(
      height: 2268,
      child: PlanScreen(
        project: p,
        model: BuildingModel(
          xSpans: <double>[5, 5, 5],
          ySpans: <double>[6, 6],
          floors: 5,
          storeyHeightM: 3.1,
          storeyHeights: <double>[3.1, 3.1, 3.1, 3.1, 3.1],
          columnSideM: 0.5,
          beamWidthM: 0.25,
          slabThicknessM: 0.14,
        ),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/plan_screen.png'));
  });
}
