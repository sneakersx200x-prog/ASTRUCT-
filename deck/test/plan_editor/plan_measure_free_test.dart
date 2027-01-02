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

Future<void> _tool(WidgetTester t, Finder item) async {
  await t.tap(find.byTooltip(tr('More tools')));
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


  testWidgets('two points in empty space are measured, snapped to the grid, and kept', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    expect(planSourceOf(s.project).walls, isEmpty, reason: 'nothing on the sheet to measure against');

    await _tool(tester, find.text(tr('Measure between two points')).last);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(c.center + const Offset(-70, -120));
    await tester.pumpAndSettle();
    await tester.tapAt(c.center + const Offset(50, -40));
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> rows = measureRows(s.project);
    expect(rows.length, 1, reason: 'a distance between two points in space is a distance');
    for (final String k in <String>['ax', 'ay', 'bx', 'by']) {
      final double v = (rows.single[k] as num).toDouble();
      final double step = (v / 0.25).roundToDouble() * 0.25;
      expect((v - step).abs() < 1e-6, isTrue,
          reason: '$k is on the 0.25 m grid, so the number is a number he can trust');
    }
  });
}
