// The canvas takes touch: six presses, one for each thing it has to do.
//
// "The canvas works" was a sentence in a report. A sentence is not a check, so
// each of the six is a press on the glass and an answer read from the canvas
// itself: the pan distance from the view, the wall from the project, the
// selection from the widget, the zoom from the scale.
import 'dart:io';
import 'dart:math' as math;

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

PlanCanvas _c(WidgetTester t) => t.widget<PlanCanvas>(find.byType(PlanCanvas));

List<PlanWall> _walls(AppState s) => planSourceOf(s.project).walls;

Offset _g(WidgetTester t, Offset local) =>
    local + t.getRect(find.byType(PlanCanvas)).topLeft;

Future<void> _tapTool(WidgetTester t, String tip) async {
  await t.tap(find.byTooltip(tr(tip)));
  await t.pumpAndSettle();
}

Future<void> _drag(WidgetTester t, Offset from, Offset by, {int steps = 4}) async {
  final TestGesture g = await t.startGesture(from);
  await t.pump(const Duration(milliseconds: 16));
  for (int i = 0; i < steps; i++) {
    await g.moveBy(by / steps.toDouble());
    await t.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('1 a drag on the sheet moves it', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final Offset before = _p(tester).view.toScreen(Offset.zero);
    await _drag(tester, c.center, const Offset(-70, -50));
    final Offset after = _p(tester).view.toScreen(Offset.zero);
    expect((after - before), const Offset(-70, -50),
        reason: 'the sheet moves by exactly the finger');
    expect(_walls(s).length, 0, reason: 'and nothing is drawn');
  });

  testWidgets('2 the pen draws a wall', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _drag(tester, c.center, const Offset(90, 0));
    expect(_walls(s).length, 1);
  });

  testWidgets('3 a tap on a wall selects it', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _drag(tester, c.center, const Offset(90, 0));
    await _tapTool(tester, 'Pen is up: tap to put it down');
    final PlanWall w = _walls(s).first;
    final Offset mid = (_p(tester).view.toScreen(w.a) + _p(tester).view.toScreen(w.b)) / 2;
    await tester.tapAt(_g(tester, mid));
    await tester.pumpAndSettle();
    expect(_c(tester).selectedId, w.id);
  });

  testWidgets('4 the eraser takes the wall the tap is on', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _drag(tester, c.center, const Offset(90, 0));
    final PlanWall w = _walls(s).first;
    final Offset mid = (_p(tester).view.toScreen(w.a) + _p(tester).view.toScreen(w.b)) / 2;
    await _tapTool(tester, 'Pick the eraser up: tap a wall or a piece to delete it');
    await tester.tapAt(_g(tester, mid));
    await tester.pumpAndSettle();
    expect(_walls(s).length, 0);
  });

  testWidgets('5 two fingers zoom about what is between them', (WidgetTester tester) async {
    await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final Offset focal = c.center - c.topLeft;
    final Offset model = _p(tester).view.toModel(focal);
    final double before = _p(tester).view.pxPerM;
    final TestGesture f1 = await tester.startGesture(c.center - const Offset(20, 0));
    final TestGesture f2 = await tester.startGesture(c.center + const Offset(20, 0));
    await tester.pump();
    for (int i = 0; i < 3; i++) {
      await f1.moveBy(const Offset(-15, 0));
      await f2.moveBy(const Offset(15, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_p(tester).view.pxPerM, greaterThan(before));
    final double drift = (_p(tester).view.toScreen(model) - focal).distance;
    expect(drift, lessThan(20),
        reason: 'the drawing grows under the fingers, not around the corner');
    await f1.up();
    await f2.up();
    await tester.pumpAndSettle();
  });

  testWidgets('6 a press lands on the point under it', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _drag(tester, c.center, const Offset(90, 0));
    await _tapTool(tester, 'Pen is up: tap to put it down');
    final PlanWall w = _walls(s).first;
    final Offset mid = (_p(tester).view.toScreen(w.a) + _p(tester).view.toScreen(w.b)) / 2;

    // Forty pixels off the line is the bare sheet; six pixels off is the line.
    // Asked in this order because a tap on the sheet does not clear a selection
    // today, and this test is about the mapping, not about that.
    await tester.tapAt(_g(tester, mid + const Offset(0, 40)));
    await tester.pumpAndSettle();
    expect(_c(tester).selectedId, isNull, reason: 'a press 40 px off is the sheet');

    await tester.tapAt(_g(tester, mid + const Offset(0, 6)));
    await tester.pumpAndSettle();
    expect(_c(tester).selectedId, w.id, reason: 'a press 6 px off the line is on it');
  });
}
