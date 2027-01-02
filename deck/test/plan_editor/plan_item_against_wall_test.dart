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

Future<void> _library(WidgetTester t, Finder item) async {
  await t.tap(find.byTooltip(tr('Add')));
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  // The keys this file presses, checked once: a key the dictionary does not hold
  // comes back as the English word, and a tap on English on an Arabic screen is
  // a test that passes on the defect it exists to catch.
  setUpAll(() {
    for (final String key in <String>[
      'Chair',
    ]) {
      expect(translations.containsKey(key), isTrue,
          reason: 'the test passes a key to tr(); if the dictionary does not hold '
              'it, tr returns the key and the tap lands on English on an Arabic screen');
    }
  });


  testWidgets('a chair tapped on a wall stands against its face, not inside it', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    await _wall(tester);
    final PlanWall wall = planSourceOf(s.project).walls.single;

    await _library(tester, find.text(tr('Chair')).last);
    await tester.tapAt(_g(tester, _p(tester).view.toScreen(wall.a + (wall.b - wall.a) * 0.5)));
    await tester.pumpAndSettle();

    final PlanItem it = planSourceOf(s.project).items.single;
    expect(itemInsideWall(it, wall), isFalse,
        reason: 'the piece is on the face, not in the wall');
    expect(itemAgainstWall(it, wall), isTrue,
        reason: 'it stands against the wall he touched it on');
    final PlanCanvas canvas = tester.widget<PlanCanvas>(find.byType(PlanCanvas));
    expect(canvas.overlappingItems.contains(it.id), isFalse,
        reason: 'nothing about it is a mistake, so nothing goes red');

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_item_against_wall.png'));

    // And the guard is still alive: the same piece put in the wall by hand (a
    // row the project holds, not a tap) is still a clash.
    s.writeValue(kPlanModule, kItemRowsKey, <Map<String, dynamic>>[
      <String, dynamic>{
        'id': it.id,
        'kind': it.kind,
        'x': wall.a.dx + (wall.b.dx - wall.a.dx) * 0.5,
        'y': wall.a.dy + (wall.b.dy - wall.a.dy) * 0.5,
        'w': it.wM,
        'd': it.dM,
      },
    ]);
    await tester.pumpAndSettle();
    final PlanItem inside = planSourceOf(s.project).items.single;
    expect(itemInsideWall(inside, wall), isTrue);
    expect(tester.widget<PlanCanvas>(find.byType(PlanCanvas)).overlappingItems.contains(inside.id),
        isTrue,
        reason: 'a piece inside the wall is the mistake the guard exists for');

  });
}
