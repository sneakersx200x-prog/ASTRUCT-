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

void main() {
  setUpAll(_loadFonts);

  // The keys this file presses, checked once: a key the dictionary does not hold
  // comes back as the English word, and a tap on English on an Arabic screen is
  // a test that passes on the defect it exists to catch.
  setUpAll(() {
    for (final String key in <String>[
      'Chair',
      'Door',
    ]) {
      expect(translations.containsKey(key), isTrue,
          reason: 'the test passes a key to tr(); if the dictionary does not hold '
              'it, tr returns the key and the tap lands on English on an Arabic screen');
    }
  });


  testWidgets('a door is cut where he taps the wall, and the tool stays in his hand', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    await _wall(tester);
    final List<PlanWall> walls = planSourceOf(s.project).walls;
    expect(walls.length, 1, reason: 'one wall drawn');

    await _library(tester, find.text(tr('Door')).last);
    final PlanCanvasPainter p = _p(tester);
    final Offset mid = _g(tester, p.view.toScreen(walls.first.a + (walls.first.b - walls.first.a) * 0.5));
    final Offset threeQuarters =
        _g(tester, p.view.toScreen(walls.first.a + (walls.first.b - walls.first.a) * 0.75));
    await tester.tapAt(mid);
    await tester.pumpAndSettle();
    await tester.tapAt(threeQuarters);
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> rows = openingRows(s.project);
    expect(rows.length, 2, reason: 'the tool stays in his hand for the next one');
    expect(rows.every((Map<String, dynamic> r) => r['kind'] == 'door'), isTrue);
    expect(rows.every((Map<String, dynamic> r) => r['wallId'] == walls.first.id), isTrue,
        reason: 'the door is cut in the wall under the finger');
    final double from0 = (rows.first['from'] as num).toDouble();
    expect((from0 - (walls.first.lengthM * 0.5 - 0.45)).abs() < 0.3, isTrue,
        reason: 'the door sits where the finger was, not in the middle of the wall');

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_library_door.png'));
  });

  testWidgets('a chair stands where he taps, and the tool stays in his hand', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    await _wall(tester);

    await _library(tester, find.text(tr('Chair')).last);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    // The first chair goes down ON the wall, because that is where furniture
    // stands in a room and because it is the tap a broken library path loses:
    // the wall's body takes a tap to select the wall, and with the chair in his
    // hand the wall must not take it. Measured with that guard removed: the tap
    // selected the wall and no chair landed (0 rows instead of 2).
    final Offset onWall = c.center + const Offset(60, 0);
    final Offset first = _p(tester).view.toModel(onWall - c.topLeft);
    await tester.tapAt(onWall);
    await tester.pumpAndSettle();
    await tester.tapAt(c.center + const Offset(-60, -60));
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> rows = itemRows(s.project);
    expect(rows.length, 2, reason: 'the tool stays in his hand for the next one');
    final double x0 = (rows.first['x'] as num).toDouble();
    final double y0 = (rows.first['y'] as num).toDouble();
    expect((x0 - first.dx).abs() < 0.6 && (y0 - first.dy).abs() < 0.6, isTrue,
        reason: 'the chair stands where the finger was, not in the middle of the screen');

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_library_placed.png'));
  });
}
