import 'dart:io';
import 'dart:typed_data';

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

/// The empty sheet's two sentences. Kept as constants so a test asks for the
/// same words the page prints, and a key that goes missing fails here instead
/// of quietly printing English on an Arabic screen.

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
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

Widget _app(AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const PlanEditorScreen(),
      ),
    );

Future<AppState> _open(WidgetTester t) async {
  useLanguageForSession('ar');
  final AppState app = AppState(webFonts: false)
    ..isAr = true
    ..openProject(Project(name: 'جديد'));
  addTearDown(app.dispose);
  t.view.devicePixelRatio = 1.0;
  t.view.physicalSize = const Size(360, 780);
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(app));
  await t.pumpAndSettle();
  return app;
}

PlanCanvasPainter _p(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint c) => c.painter)
    .whereType<PlanCanvasPainter>()
    .first;

Future<void> _pen(WidgetTester t) async {
  await t.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  // The state the user was in: a new project, no rows, and the page says
  // nothing about how a row gets made. A grid that looks finished while it
  // holds nothing is the screen that gets called broken.
  testWidgets('an empty sheet names the + that starts it', (WidgetTester t) async {
    await _open(t);
    expect(find.text(tr('no rows yet: tap + and pick Wall, then drag on the sheet')), findsOneWidget,
        reason: 'a new project must say how the first row is made');
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/plan_empty_sheet.png'));
  });

  // Picking the pen up used to take that sentence away and leave the badge that
  // says how to stop. The words change with the pen; the line stays.
  testWidgets('the pen being down keeps a line on the sheet', (WidgetTester t) async {
    await _open(t);
    await _pen(t);
    expect(find.text(tr('the pen is down: drag on the sheet to draw a wall')), findsOneWidget);
    expect(find.text(tr('no rows yet: tap + and pick Wall, then drag on the sheet')), findsNothing,
        reason: 'one line at a time: the pen-down sentence replaces the other');
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/plan_empty_sheet_pen_down.png'));
  });

  // The measurement this change exists for: with the finger still down the
  // sheet shows the line and the length. Before it, two shots taken either side
  // of a move were byte for byte the same, because the painter read the run
  // from an anchor that only exists once a wall is committed.
  testWidgets('the first wall shows itself while the finger is still down', (
    WidgetTester t,
  ) async {
    final AppState app = await _open(t);
    await _pen(t);
    final Rect r = t.getRect(find.byType(PlanCanvas));
    final TestGesture g = await t.startGesture(r.topLeft + const Offset(60, 330));
    await t.pump();
    await g.moveBy(const Offset(60, 10));
    await t.pump();
    await g.moveBy(const Offset(120, 40));
    await t.pump();

    final PlanCanvasPainter p = _p(t);
    expect(p.dragFrom, isNotNull,
        reason: 'the painter must read the running drag, or the sheet is dead');
    expect(p.anchor, isNull, reason: 'no wall is committed yet');
    expect(find.text(tr('no rows yet: tap + and pick Wall, then drag on the sheet')), findsNothing,
        reason: 'the empty line steps aside while a wall is being drawn');
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/plan_drag_preview.png'));

    await g.up();
    await t.pumpAndSettle();
    final PlanSource s = planSourceOf(app.project);
    expect(s.walls.length, 1, reason: 'lifting the finger keeps the wall');
    expect(_p(t).dragFrom, isNull);
  });

  // The line the man is drawing is not the only thing that moved: the wall
  // lands, and the empty line is gone for good.
  testWidgets('the wall that lands ends the empty sheet', (WidgetTester t) async {
    final AppState app = await _open(t);
    await _pen(t);
    final Rect r = t.getRect(find.byType(PlanCanvas));
    final TestGesture g = await t.startGesture(r.topLeft + const Offset(60, 330));
    await t.pump();
    await g.moveBy(const Offset(60, 10));
    await t.pump();
    await g.moveBy(const Offset(120, 40));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect(planSourceOf(app.project).walls.length, 1);
    expect(find.text(tr('no rows yet: tap + and pick Wall, then drag on the sheet')), findsNothing);
    expect(find.text(tr('the pen is down: drag on the sheet to draw a wall')), findsNothing);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/plan_one_wall_drawn.png'));
  });
}
