@Tags(<String>['golden'])
library;

// A picture of the top-mesh card, because the thing being checked is a layout:
// a long Arabic sentence with numbers in it, in a right-to-left column, and a
// bar-line row whose two fields sit beside their units.

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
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

  testWidgets('top mesh card, a bar line called and short', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    useLanguageForSession('ar');
    final Project p = Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30.0,
        'fy': 400.0,
        'cover': 20.0,
        'barDia': 10.0,
        'thickness': 180.0,
        'topMeshDia': 8.0,
        'topMeshSpacing': 250.0,
      },
    });
    await tester.pumpWidget(_app(SizedBox(
      height: 1160,
      child: SlabScreen(
        project: p,
        model: BuildingModel(
          xSpans: const <double>[5],
          ySpans: const <double>[6],
          floors: 5,
          columnSideM: 0.50,
          beamWidthM: 0.25,
          slabThicknessM: 0.18,
          loads: LoadModel.of(
            const LoadsInputs(
              gConc: 25,
              tSlab: 180,
              finishes: 1.5,
              plaster: 0.5,
              partitions: 1.0,
              extra: 0.5,
              roofFinishes: 2.0,
              live: 2.0,
              roofLive: 1.5,
            ),
            slabThicknessM: 0.18,
            wallKnm2: 5.34,
            wallHeightM: 2.85,
          ),
        ),
        save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 27)),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    // The card sits under the bay table, so the screen is scrolled to it before
    // the picture: a capture of the top of a page proves nothing about the part
    // below the fold.
    for (int i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -420));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/top_mesh_card.png'));
  });
}
