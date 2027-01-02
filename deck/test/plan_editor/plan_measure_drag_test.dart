// The library places on the drawing: a tool, a tap, and the thing lands there.
//
// A door used to need a wall held first and then landed in the middle of it, and
// a chair landed in the middle of the screen wherever he was looking. The tap
// already says which wall and where, so the tool takes it: the opening is cut
// where the finger is, the chair stands where the finger is, the row is the one
// the walls screen prints and the 3D cuts, and the tool stays in the hand so the
// next tap places the next one.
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

Future<void> _library(WidgetTester t, Finder item) async {
  await t.tap(find.byTooltip(tr('Add')));
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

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

Future<void> _drag(WidgetTester t, Offset from, Offset to) async {
  final TestGesture g = await t.startGesture(from);
  await t.pump(const Duration(milliseconds: 16));
  final Offset step = (to - from) / 4;
  for (int i = 0; i < 4; i++) {
    await g.moveBy(step);
    await t.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  // The keys this file presses, checked once: a key the dictionary does not hold
  // comes back as the English word, and a tap on English on an Arabic screen is
  // a test that passes on the defect it exists to catch.
  setUpAll(() {
    for (final String key in <String>[
      'Door',
      'Measure between two points',
    ]) {
      expect(translations.containsKey(key), isTrue,
          reason: 'the test passes a key to tr(); if the dictionary does not hold '
              'it, tr returns the key and the tap lands on English on an Arabic screen');
    }
  });


  testWidgets('a drag with the ruler measures, and never draws a wall', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();
    await _tool(tester, find.text(tr('Measure between two points')).last);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _drag(tester, c.center + const Offset(-60, -60), c.center + const Offset(60, -20));

    expect(planSourceOf(s.project).walls, isEmpty,
        reason: 'the ruler does not draw: a wall behind a measurement is the fault he named');
    expect(measureRows(s.project).length, 1,
        reason: 'the drag is the distance, from where the finger went down to where it lifted');
  });

  testWidgets('a drag with the door tool in his hand draws nothing either', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    await _library(tester, find.text(tr('Door')).last);
    // The pen goes down after the tool is in his hand: that is the state the
    // fault was measured in - a tool armed and the sheet still drawing.
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _drag(tester, c.center + const Offset(-60, -60), c.center + const Offset(60, -20));

    expect(planSourceOf(s.project).walls, isEmpty,
        reason: 'an armed tool owns the tap and the drag together');
    expect(openingRows(s.project), isEmpty);
  });

  testWidgets('a drag with no tool in his hand still draws a wall', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _drag(tester, c.center + const Offset(-60, -60), c.center + const Offset(60, -20));

    expect(planSourceOf(s.project).walls.length, 1,
        reason: 'the drawing itself is untouched: a drag with the pen and no tool is a wall');
  });

  test('every tool in PlanTool says what it does with a drag, and the list is pinned', () {
    expect(PlanTool.values, <PlanTool>[
      PlanTool.none,
      PlanTool.pen,
      PlanTool.eraser,
      PlanTool.hand,
      PlanTool.column,
      PlanTool.beam,
      PlanTool.opening,
      PlanTool.item,
      PlanTool.measure,
      PlanTool.cut,
      PlanTool.place,
      PlanTool.angle,
    ], reason: 'a mode added to the enum has to be decided here, not added in silence');
    const Set<PlanTool> leavesTheDrag = <PlanTool>{PlanTool.none, PlanTool.pen, PlanTool.hand};
    for (final PlanTool t in PlanTool.values) {
      expect(PlanCanvasState.toolOwnsDrag(t), !leavesTheDrag.contains(t),
          reason: '$t must say what it does with a drag');
    }
  });
}
