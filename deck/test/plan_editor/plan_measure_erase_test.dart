// A distance he measures stays on the drawing.
//
// The measure tool used to be a reading and nothing else: two taps, a number on
// a dashed line, and the sheet forgot it the moment the tool went away. He asked
// for the distance between two points to appear on the drawing and be kept, so
// the second tap writes a row to the project and the sheet draws it from there -
// after the tool is gone, and after the page is opened again.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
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

Future<AppState> _pump(WidgetTester tester) async {
  useLanguageForSession('ar');
  addTearDown(tester.view.reset);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(360, 780);
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(Project(name: 'جديد'));
  await tester.pumpWidget(_app(state));
  await tester.pumpAndSettle();
  return state;
}

PlanCanvasPainter _p(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint c) => c.painter)
    .whereType<PlanCanvasPainter>()
    .first;

Offset _g(WidgetTester t, Offset local) =>
    local + t.getRect(find.byType(PlanCanvas)).topLeft;

Future<void> _wall(WidgetTester t) async {
  final Rect c = t.getRect(find.byType(PlanCanvas));
  await t.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
  await t.pumpAndSettle();
  final TestGesture g = await t.startGesture(c.center);
  await t.pump(const Duration(milliseconds: 16));
  for (int i = 0; i < 4; i++) {
    await g.moveBy(const Offset(30, 0));
    await t.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await t.pumpAndSettle();
  await t.tap(find.byTooltip(tr('Pen is up: tap to put it down')));
  await t.pumpAndSettle();
}

Future<void> _tool(WidgetTester t, Finder item) async {
  await t.tap(find.byTooltip(tr('More tools')));
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

Future<PlanMeasure> _measureOnWall(WidgetTester t, AppState s) async {
  await _wall(t);
  final PlanWall wall = planSourceOf(s.project).walls.single;
  await _tool(t, find.text(tr('Measure between two points')).last);
  await t.tapAt(_g(t, _p(t).view.toScreen(wall.a)));
  await t.pumpAndSettle();
  await t.tapAt(_g(t, _p(t).view.toScreen(wall.b)));
  await t.pumpAndSettle();
  return PlanMeasure(wall.a, wall.b);
}

void main() {
  setUpAll(_loadFonts);

  // The keys this file presses, checked once: a key the dictionary does not hold
  // comes back as the English word, and a tap on English on an Arabic screen is
  // a test that passes on the defect it exists to catch.
  setUpAll(() {
    for (final String key in <String>[
      'Measure between two points',
    ]) {
      expect(translations.containsKey(key), isTrue,
          reason: 'the test passes a key to tr(); if the dictionary does not hold '
              'it, tr returns the key and the tap lands on English on an Arabic screen');
    }
  });


  testWidgets('the eraser takes a saved measurement away', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    final PlanMeasure m = await _measureOnWall(tester, s);
    expect(measureRows(s.project).length, 1);

    await tester.tap(find.byTooltip(
        tr('Pick the eraser up: tap a wall or a piece to delete it')));
    await tester.pumpAndSettle();
    await tester.tapAt(_g(tester, _p(tester).view.toScreen((m.a + m.b) / 2)));
    await tester.pumpAndSettle();

    expect(measureRows(s.project).length, 0,
        reason: 'the eraser removes a measurement the way it removes a wall');
  });

  testWidgets('a tap on the number takes the measurement away', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    await _measureOnWall(tester, s);
    expect(measureRows(s.project).length, 1);

    final PlanCanvasState state = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    expect(state.measureChips.length, 1, reason: 'the number is on the sheet');
    await tester.tapAt(_g(tester, state.measureChips.single.center));
    await tester.pumpAndSettle();

    expect(measureRows(s.project).length, 0,
        reason: 'the number is the thing in his way, so touching it is the way out');
  });
}
