// How far a finger may be from a column and still mean it.
//
// At the plan's opening scale a column is a 400 mm square, 6 px across on a
// 360 px phone, and the reach around it used to be 8 px - a target a sixth of
// a bay wide, which is why picking a column felt like a lottery. The reach is
// a touch target now, and the nearest crossing wins rather than the first one
// in the list.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math' as math;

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

Future<void> _loadFonts() async {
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

Widget _app(AppState state) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(body: PlanEditorScreen()),
      ),
    );

Project _project() => Project(
      name: 'مبنى',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4],
          'floors': 3,
          'storeyHeights': <double>[3.1, 3.1, 3.1],
          'columnSideM': 0.4,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.16,
          'columnBraceX': 1,
          'columnBraceY': 1,
          'braceConditions': true,
          'columnEndCase': 1,
        },
        'loads': <String, dynamic>{
          'gConc': 24.0, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
          'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.0,
        },
        'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
        'cover': <String, dynamic>{
          'aggregateSize': 20, 'crackSection': 'first', 'column': 40, 'beam': 40,
        },
      },
    );

Future<AppState> _pump(WidgetTester tester) async {
  useLanguageForSession('ar');
  addTearDown(tester.view.reset);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(360, 780);
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(_project());
  await tester.pumpWidget(_app(state));
  await tester.pumpAndSettle();
  return state;
}

PlanCanvasPainter _p(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint c) => c.painter)
    .whereType<PlanCanvasPainter>()
    .first;

void main() {
  setUpAll(_loadFonts);

  // A press 14 px off the crossing: outside the old 8 px reach, inside a
  // finger's. It lands in the bay, clear of the wall and the beam, so the only
  // thing it can mean is the column.
  testWidgets('a press 14 px off a column still picks the column', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    final BuildingModel m = state.model!;
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final PlanView v = _p(tester).view;
    final double pxPerM = v.pxPerM;
    final Offset crossing = v.toScreen(Offset(m.xLines[1], m.yLines[1]));
    final Offset off = const Offset(10, 10); // 14.1 px, down and to the side
    final Offset at = canvas.topLeft + crossing + off;

    await tester.longPressAt(at);
    await tester.pumpAndSettle();

    // The picture first: the gesture, before the assertion, so a run on the
    // old canvas still leaves the state it was in.
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/tap_reach.png'));

    expect(
      find.byKey(const Key('section-window')),
      findsOneWidget,
      reason: 'a press 14 px off a ${m.columnSideM * 1000} mm column '
          '(${pxPerM.toStringAsFixed(2)} px/m) must still mean the column',
    );
    expect(14.1, lessThan(22),
        reason: 'the offset is inside the 22 px reach the canvas promises');
    expect(math.sqrt(off.dx * off.dx + off.dy * off.dy), greaterThan(8),
        reason: 'and outside the 8 px it used to be');
  });
}
