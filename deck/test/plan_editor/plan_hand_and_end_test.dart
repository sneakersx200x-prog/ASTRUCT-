// The hand the man taps, and the end he tries to catch.
//
// Two things were wrong on a 360 px phone and both were found by using the
// page the way the man uses it, not by reading it:
//
//  * the hand button only changed its own colour. `_hand` was set on the page
//    and never reached the canvas, so tapping it and dragging drew a wall
//    across the drawing - the exact gesture the button exists to prevent.
//  * a wall's end was caught inside `SnapSettings.tolerancePx`, 14 px, while
//    the columns and the crossings had been given 22. A fingertip is about
//    40 px across, so the end of a wall was a target a thumb missed: the drag
//    panned the sheet and the end stayed where it was.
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

/// Painter coordinates are the canvas's own; a finger lands in global ones.
Offset _g(WidgetTester t, Offset local) =>
    local + t.getRect(find.byType(PlanCanvas)).topLeft;

List<PlanWall> _walls(AppState s) => planSourceOf(s.project).walls;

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

Future<void> _penAndWall(WidgetTester tester, AppState state) async {
  final Rect c = tester.getRect(find.byType(PlanCanvas));
  await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
  await _drag(tester, c.center, const Offset(90, 0));
  await _tapTool(tester, 'Pen is up: tap to put it down');
  expect(_walls(state).length, 1);
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('the hand pans the sheet with the pen still picked up', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _tapTool(tester, 'Hand: drag the sheet, do not draw on it');

    // One mode on the screen: the hand is down, so the pen reads up.
    expect(find.byTooltip(tr('Hand: tap to draw again')), findsOneWidget);
    expect(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')),
        findsOneWidget,
        reason: 'the hand over the pen is one mode, and the pen shows it');

    final Offset before = _p(tester).view.toScreen(Offset.zero);
    await _drag(tester, c.center, const Offset(-70, -50));

    expect(_walls(state).length, 0,
        reason: 'the hand drags the sheet; it does not draw on it');
    expect(_p(tester).view.toScreen(Offset.zero), isNot(before),
        reason: 'the sheet moved under the finger');

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_hand_pan.png'));
  });

  testWidgets('lifting the hand gives the pen back', (WidgetTester tester) async {
    final AppState state = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _tapTool(tester, 'Hand: drag the sheet, do not draw on it');
    await _tapTool(tester, 'Hand: tap to draw again');

    expect(find.byTooltip(tr('Pen is up: tap to put it down')), findsOneWidget,
        reason: 'the pen was only hidden, not put away');
    await _drag(tester, c.center, const Offset(90, 0));
    expect(_walls(state).length, 1);
  });

  testWidgets('an end is caught 18 px away', (WidgetTester tester) async {
    final AppState state = await _pump(tester);
    await _penAndWall(tester, state);
    final PlanWall w = _walls(state).first;
    final Offset end = _p(tester).view.toScreen(w.b);
    final Offset before = _p(tester).view.toScreen(Offset.zero);

    await _drag(tester, _g(tester, end + const Offset(0, -18)), const Offset(0, -40));

    final PlanWall after = _walls(state).first;
    expect(after.b, isNot(w.b),
        reason: 'a finger 18 px from the end is on the end, not on the sheet');
    expect(after.a, w.a, reason: 'the other end stays put');
    expect(_walls(state).length, 1, reason: 'no wall was drawn by the grab');
    expect(_p(tester).view.toScreen(Offset.zero), before,
        reason: 'the sheet did not move: the finger took the end');
  });

  testWidgets('a drag 30 px off an end still pans', (WidgetTester tester) async {
    final AppState state = await _pump(tester);
    await _penAndWall(tester, state);
    final PlanWall w = _walls(state).first;
    final Offset end = _p(tester).view.toScreen(w.b);
    final Offset before = _p(tester).view.toScreen(Offset.zero);

    await _drag(tester, _g(tester, end + const Offset(0, -30)), const Offset(0, -40));

    expect(_walls(state).first.b, w.b,
        reason: 'outside the reach the press belongs to the sheet');
    expect(_p(tester).view.toScreen(Offset.zero), isNot(before),
        reason: 'the sheet moved');
  });
}
