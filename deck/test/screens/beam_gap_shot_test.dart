// The plan with a beam span taken out: the line is two runs, and the picture is
// where that is seen. Two canvases, the same building, one span missing.
//
//   flutter test test/screens/beam_gap_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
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

BuildingModel _model({List<(bool, int, int)>? gaps}) => BuildingModel(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 2,
  beamGaps: gaps,
);

Widget _host(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(_fonts);

  for (final (String name, List<(bool, int, int)>? gaps) in <
      (String, List<(bool, int, int)>?)>[
    ('beams_all_360', null),
    ('beams_gap_360', <(bool, int, int)>[(true, 1, 1)]),
  ]) {
    testWidgets('$name: the same building, one span taken out', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(720, 720);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final AppState state = AppState(isAr: true, webFonts: false);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _host(
          state,
          Padding(
            padding: const EdgeInsets.all(8),
            child: PlanCanvas(
              source: const PlanSource(
                walls: <PlanWall>[],
                openings: <PlanOpening>[],
                hanging: <PlanHanging>[],
              ),
              structure: _model(gaps: gaps),
              readOnly: true,
              label: const TextStyle(
                fontSize: 11,
                fontFamily: 'Inter',
                fontFamilyFallback: <String>['IBM Plex Sans Arabic'],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final PlanCanvasState st =
          tester.state<PlanCanvasState>(find.byType(PlanCanvas));
      // ignore: avoid_print
      print('LABELS ${st.labels.length}');

      await expectLater(
        find.byType(PlanCanvas),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
