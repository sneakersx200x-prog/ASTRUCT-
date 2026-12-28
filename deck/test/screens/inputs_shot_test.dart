@Tags(<String>['golden'])
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs/floors_section.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/screens/inputs/soil_section.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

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
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _fonts();
    useLanguageForSession('ar');
  });

  testWidgets('soil section, values held', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    useLanguageForSession('ar');
    await tester.pumpWidget(_app(SoilSection(
      project: Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
        'soil': <String, dynamic>{'bearing': 250.0, 'foundingDepth': 1.5},
      }),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inputs_soil.png'));
  });

  testWidgets('soil section, nothing entered', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    useLanguageForSession('ar');
    await tester.pumpWidget(_app(SoilSection(project: Project(name: 'فيلا ٣'))));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inputs_soil_empty.png'));
  });

  testWidgets('slab screen, engine connected', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    useLanguageForSession('ar');
    await tester.pumpWidget(_app(SizedBox(
      height: 812,
      child: SlabScreen(
      project: Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{
          'fcu': 30.0,
          'fy': 400.0,
          'cover': 20.0,
          'barDia': 10.0,
          'thickness': 140.0,
        },
      }),
    ))));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inputs_slab.png'));
  });

  testWidgets('slab screen, the rows under the fields', (WidgetTester tester) async {
    // The six rows the engine produced, in a picture of their own. A golden of
    // the fields alone holds the shape of the page and not one number on it:
    // the row that reads 115.0 mm today could read anything tomorrow and the
    // picture would still match. The viewport is tall enough to hold the whole
    // page, so no number is checked only because it exists off the bottom edge.
    await tester.binding.setSurfaceSize(const Size(390, 1700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    await tester.pumpWidget(_app(SizedBox(
      height: 1680,
      child: SlabScreen(
        project: Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
          'slab': <String, dynamic>{
            'fcu': 30.0,
            'fy': 400.0,
            'cover': 20.0,
            'barDia': 10.0,
            'thickness': 140.0,
          },
        }),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));

    // The numbers the engine computed are on the page the picture is of.
    for (final String s in <String>['115.0', '105.0', '210.0', '25']) {
      expect(find.textContaining(s), findsWidgets,
          reason: '$s is not on the page the golden is of');
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/inputs_slab_results.png'),
    );
  });

  testWidgets('beams screen, a line from the grid', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    useLanguageForSession('ar');
    await tester.pumpWidget(_app(SizedBox(
      height: 1160,
      child: BeamsScreen(
        model: BuildingModel(
        loads: LoadModel.reference(),
          xSpans: <double>[5, 5],
          ySpans: <double>[6],
          floors: 2,
          storeyHeightM: 3.5,
          storeyHeights: <double>[3.5, 3.0],
          columnSideM: 0.5,
          beamWidthM: 0.25,
          slabThicknessM: 0.14,
        ),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/beams_screen.png'));
  });


  testWidgets('floors section, storeys that differ', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    useLanguageForSession('ar');
    await tester.pumpWidget(_app(FloorsSection(
      project: Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'floors': 5,
          'storeyHeights': <double>[3.5, 3.0, 3.0, 3.2, 3.0],
        },
      }),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inputs_floors.png'));
  });
}
