// The aggregate card after the slab row was wired: four checks for the beam
// and the slab's own third-of-the-thickness row beside them.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs_screen.dart';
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
  name: 'فيلا ٣',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{
      'fireHours': 2,
      'slab': 25.0,
      'beam': 30.0,
      'column': 40.0,
      'footing': 40.0,
      'slabThickness': 140.0,
      'exposure': 'carbonation',
      'aggregate': 'carbonate',
      'beamSupport': 'continuous',
      'prestressed': 'no',
      'aggregateSize': 20,
    },
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 1,
      'storeyHeights': <double>[3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'barDia': 12.0},
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('the aggregate card with the slab row', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    final Project p = _project();
    final AppState s = AppState(webFonts: false)..isAr = true;
    addTearDown(s.dispose);
    s.openProject(p);
    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: InputsScreen(
                inputs: ProjectInputs(project: p, beamWidthMm: 250),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/review_aggregate_card.png'));
  });
}
