@Tags(<String>['golden'])
library;

// A picture of the refusal, because what is being checked is a sentence the
// engineer reads: a hollow-block project on the slab screen, in Arabic, with
// the design cards naming the gap instead of printing a solid slab's numbers.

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

  testWidgets('hollow block, the design cards name the gap', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1500));
    useLanguageForSession('ar');
    final Project p = Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'kind': 'hollowBlock',
        'fcu': 30.0,
        'fy': 400.0,
        'cover': 20.0,
        'barDia': 10.0,
        'thickness': 300.0,
        'topping': 60.0,
        'ribWidth': 120.0,
        'ribSpace': 380.0,
        'ribDepth': 300.0,
        'blockDensity': 8.0,
      },
    });
    await tester.pumpWidget(_app(SizedBox(
      height: 1460,
      child: SlabScreen(
        project: p,
        model: BuildingModel(
          xSpans: const <double>[5],
          ySpans: const <double>[6],
          floors: 5,
          columnSideM: 0.50,
          beamWidthM: 0.25,
          slabThicknessM: 0.30,
          loads: LoadModel.of(
            const LoadsInputs(
              gConc: 25,
              tSlab: 300,
              finishes: 1.5,
              plaster: 0.5,
              partitions: 1.0,
              extra: 0.5,
              roofFinishes: 2.0,
              live: 2.0,
              roofLive: 1.5,
            ),
            slabThicknessM: 0.30,
            wallKnm2: 5.34,
            wallHeightM: 2.85,
          ),
        ),
        save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 28)),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 2; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -420));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/hollow_not_designed.png'));
  });
}
