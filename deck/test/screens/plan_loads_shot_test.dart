// What the members carry, on the drawing: the beam's line load in kN/m and the
// column's reaction in kN, from the engine's own design. Two projects, two
// loads, two pictures - and the numbers are the difference.
//
//   flutter test test/screens/plan_loads_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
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

Widget _host(AppState state, Widget page) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: page),
  ),
);

/// The same building, carrying a different floor: [live] is the live load the
/// rooms hold, and everything downstream of it moves.
Project _project({required double live, bool grades = true}) => Project(
  name: 'أحمال',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.16,
      'columnEndCase': 1,
      'columnBraceX': 1,
      'columnBraceY': 1,
      'braceConditions': true,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 1.5,
      'live': live,
      'roofLive': 1.5,
    },
    if (grades) 'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
  },
);

void main() {
  setUpAll(_fonts);

  for (final (String name, double live, bool grades) in <
      (String, double, bool)>[
    ('loads_light_360', 2.0, true),
    ('loads_heavy_360', 5.0, true),
    // A project with no grades: the design cannot run, and the drawing says
    // why rather than writing a zero under every column.
    ('loads_nogrades_360', 2.0, false),
  ]) {
    testWidgets('$name: the load numbers the engine gives, on the members', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      useLanguageForSession('ar');

      final AppState state = AppState(webFonts: false)..isAr = true;
      addTearDown(state.dispose);
      state.openProject(_project(live: live, grades: grades));
      await tester.pumpWidget(_host(state, const PlanEditorScreen()));
      await tester.pumpAndSettle();

      final BuildingModel m = state.model!;
      final Set<String> w = <String>{
        for (final BeamLine l in m.beamLines)
          for (final BeamNode b in l.beams)
            b.lineLoadKNm == null ? 'null' : b.lineLoadKNm!.toStringAsFixed(1),
      };
      final PlanCanvas cv = tester.widget<PlanCanvas>(find.byType(PlanCanvas));
      // ignore: avoid_print
      print('$name designLoad=${m.designLoadKnm2} lineLoads=$w '
          'columns=${m.columns.length} reactions=${cv.columnLoads.length} '
          '${cv.columnLoads}');

      final PlanCanvasState st =
          tester.state<PlanCanvasState>(find.byType(PlanCanvas));
      // ignore: avoid_print
      print('$name note=${cv.columnLoadsNote} labels=${st.labels.length} '
          '${st.labels.map((Rect r) => '(${r.center.dx.round()},${r.center.dy.round()})').join(' ')}');
      await expectLater(
        find.byType(PlanCanvas),
        matchesGoldenFile('goldens/$name.png'),
      );
      clearLanguageOverride();
    });
  }
}
