// The grid comes from the drawing, at the drawing's own corner, and the sheet
// says so.
//
// The columns stand where the grid lines cross and the beams run between them,
// and the grid is the spans. A man who drew his plan had drawn the spans
// already, and the page kept them to itself and then refused every column
// without a word. The numbers are his own distances and his own corner, not one
// of them is invented, a grid he entered is never touched, nothing on his
// drawing moves, and when the page fills it in it says so.
@Tags(<String>['golden'])
library;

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

/// A project with everything the model needs except the grid.
Project _project() {
  final Project p = Project(name: 'جديد');
  p.setValue('model', 'floors', 1);
  p.setValue('model', 'storeyHeights', <double>[3.0]);
  p.setValue('model', 'columnSideM', 0.4);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.15);
  return p;
}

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

Future<void> _room(WidgetTester tester) async {
  await tester.tap(find.byTooltip(tr('Add')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(tr('A whole room')).last);
  await tester.pumpAndSettle();
}

Future<void> _generate(WidgetTester tester) async {
  await tester.tap(find.byTooltip(tr('More tools')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(tr('Generate the grid from the drawing')).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(tr('Generate')).last);
  await tester.pumpAndSettle();
}

({double x, double y}) _corner(AppState s) {
  final List<PlanWall> walls = planSourceOf(s.project).walls;
  final double x = walls.map((PlanWall w) => math.min(w.a.dx, w.b.dx)).reduce(math.min);
  final double y = walls.map((PlanWall w) => math.min(w.a.dy, w.b.dy)).reduce(math.min);
  return (x: x, y: y);
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('a drawn room writes the spans and their corner, and says so', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    expect(s.project!.numbers('model', 'xSpans', const <double>[]), isEmpty);

    await _room(tester);
    expect(s.project!.numbers('model', 'xSpans', const <double>[]), isEmpty,
        reason: 'drawing does not generate the grid: he asks for it, so that the '
            'model does not change under him while he draws');

    await _generate(tester);

    expect(s.project!.numbers('model', 'xSpans', const <double>[]), <double>[4.0],
        reason: 'the room he drew is 4.00 across');
    expect(s.project!.numbers('model', 'ySpans', const <double>[]), <double>[3.5]);
    final ({double x, double y}) c = _corner(s);
    expect(s.project!.maybeNumber('plan', 'gridOriginX'), c.x,
        reason: 'the grid comes to his corner, and the drawing does not move');
    expect(s.project!.maybeNumber('plan', 'gridOriginY'), c.y);
    expect(find.byKey(const Key('grid-from-plan')), findsOneWidget,
        reason: 'a page that fills in an input says so on the sheet');

    // A second room does not rewrite a grid that now exists: generating again
    // keeps the lines the model has and only adds the ones it does not.
    await _room(tester);
    await _generate(tester);
    expect(s.project!.numbers('model', 'xSpans', const <double>[]), <double>[4.0],
        reason: 'the grid he has is never touched');
  });

  testWidgets('a column lands on the corner he taps', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    await _room(tester);
    await _generate(tester);
    expect(s.model, isNotNull, reason: 'the grid exists, so the model does');

    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Column: tap a crossing')).last);
    await tester.pumpAndSettle();

    final ({double x, double y}) corner = _corner(s);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final PlanCanvasPainter p = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint x) => x.painter)
        .whereType<PlanCanvasPainter>()
        .first;
    await tester.tapAt(c.topLeft + p.view.toScreen(Offset(corner.x, corner.y)));
    await tester.pumpAndSettle();

    final Object? cols = s.project!.modules['model']?['columns'];
    expect(cols, isNotNull, reason: 'a column stands on the corner he tapped');
    expect((cols! as List).length, 1);

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_grid_from_drawing.png'));
  });

  testWidgets('the drawing gives its lines and crossings, and the model keeps what it had', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    // An L: a horizontal wall, and a vertical one standing on its end. An L is
    // two lines each way, and the vertical wall is the only thing that gives
    // the second y line - so erasing it really does take a line out of the
    // drawing, which is what the kept-line rule is about.
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();
    await tester.tapAt(c.center + const Offset(-80, 60));
    await tester.pump();
    await tester.tapAt(c.center + const Offset(80, 60));
    await tester.pump();
    await tester.tapAt(c.center + const Offset(80, -60));
    await tester.pumpAndSettle();
    expect(planSourceOf(s.project).walls.length, 2, reason: 'an L is two walls');

    await tester.tap(find.byTooltip(tr('More tools')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Generate the grid from the drawing')).last);
    await tester.pumpAndSettle();
    // What it will do is on the screen before it does it.
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text(tr('Cancel')).last);
    await tester.pumpAndSettle();
    expect(s.project!.numbers('model', 'xSpans', const <double>[]), isEmpty,
        reason: 'Cancel writes nothing');

    await _generate(tester);
    final List<double> xs = s.project!.numbers('model', 'xSpans', const <double>[]);
    final List<double> ys = s.project!.numbers('model', 'ySpans', const <double>[]);
    expect(xs, hasLength(1), reason: 'the L is two x lines and one span between them');
    expect(ys, hasLength(1), reason: 'and two y lines');

    // The vertical wall goes: the y line it gave must not go with it.
    final PlanWall vertical = planSourceOf(s.project)
        .walls
        .firstWhere((PlanWall w) => (w.a.dx - w.b.dx).abs() < 1e-6);
    final PlanCanvasPainter p = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint x) => x.painter)
        .whereType<PlanCanvasPainter>()
        .first;
    await tester.tap(find.byTooltip(
        tr('Pick the eraser up: tap a wall or a piece to delete it')));
    await tester.pumpAndSettle();
    await tester.tapAt(c.topLeft + p.view.toScreen(vertical.mid));
    await tester.pumpAndSettle();
    expect(planSourceOf(s.project).walls.length, 1, reason: 'one wall went');

    await tester.tap(find.byTooltip(tr('More tools')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Generate the grid from the drawing')).last);
    await tester.pumpAndSettle();
    expect(find.text(tr('these lines are in the model and not in the drawing, and they stay')),
        findsOneWidget,
        reason: 'the page says which lines the drawing no longer has, instead of deleting them');
    await tester.tap(find.text(tr('Generate')).last);
    await tester.pumpAndSettle();
    expect(s.project!.numbers('model', 'ySpans', const <double>[]), ys,
        reason: 'the line the erased wall gave is still the model\'s');
  });

  PlanCanvasPainter painter(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((CustomPaint x) => x.painter)
      .whereType<PlanCanvasPainter>()
      .first;

  Future<void> arm(WidgetTester tester, Finder item) async {
    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  testWidgets('a column tapped beside a crossing lands on the crossing itself', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    await _room(tester);
    await _generate(tester);
    final ({double x, double y}) corner = _corner(s);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final PlanCanvasPainter p = painter(tester);
    await arm(tester, find.text(tr('Column: tap a crossing')).last);

    // A finger is not a pixel: the tap is a few pixels off the crossing, and
    // the column still stands exactly on it.
    await tester.tapAt(c.topLeft + p.view.toScreen(Offset(corner.x, corner.y)) + const Offset(6, -5));
    await tester.pumpAndSettle();

    final List<dynamic>? cols = s.project!.modules['model']?['columns'] as List<dynamic>?;
    expect(cols, isNotNull, reason: 'a tap beside the crossing puts the column on it');
    expect(cols!.length, 1);

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_column_on_crossing.png'));
  });

  testWidgets('a column tapped away from every crossing says where it stands', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    await _room(tester);
    await _generate(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await arm(tester, find.text(tr('Column: tap a crossing')).last);

    await tester.tapAt(c.center);
    await tester.pumpAndSettle();

    expect(s.project!.modules['model']?['columns'], isNull,
        reason: 'the middle of a room is not a crossing');
    expect(find.text(tr('a column stands on a crossing: tap where two grid lines meet')),
        findsOneWidget,
        reason: 'the tool says what it wants instead of doing nothing in silence');
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_column_miss.png'));
  });

  testWidgets('the beam tool says what it is standing on: a column, or a span', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    await _room(tester);
    await _generate(tester);
    final ({double x, double y}) corner = _corner(s);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final PlanCanvasPainter p = painter(tester);

    // A column on the corner, so there is something for the beam to stand on.
    await arm(tester, find.text(tr('Column: tap a crossing')).last);
    await tester.tapAt(c.topLeft + p.view.toScreen(Offset(corner.x, corner.y)));
    await tester.pumpAndSettle();

    await arm(tester, find.text(tr('Beam: tap a span')).last);
    await tester.tapAt(c.topLeft + p.view.toScreen(Offset(corner.x, corner.y)));
    await tester.pumpAndSettle();
    expect(find.text(tr('that is a column: a beam runs on the span beside it')), findsOneWidget,
        reason: 'the column is the end of a beam, and the tool says so');

    await tester.tapAt(c.center);
    await tester.pumpAndSettle();
    expect(find.text(tr('a beam runs between two columns: tap the span between them')),
        findsOneWidget,
        reason: 'and a tap in the middle of a room is not a span either');
  });


  testWidgets('the eraser takes a door out of the wall and leaves the wall', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    await _room(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final PlanCanvasPainter p = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint x) => x.painter)
        .whereType<PlanCanvasPainter>()
        .first;
    final PlanWall wall = planSourceOf(s.project).walls.first;
    expect(openingRows(s.project).length, 1, reason: 'the room comes with one door');

    // A door on the wall, through the library and a tap.
    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Door')).last);
    await tester.pumpAndSettle();
    await tester.tapAt(c.topLeft + p.view.toScreen(wall.mid));
    await tester.pumpAndSettle();
    expect(openingRows(s.project).length, 2, reason: 'the library cut a second door');

    // The eraser on the door.
    await tester.tap(find.byTooltip(
        tr('Pick the eraser up: tap a wall or a piece to delete it')));
    await tester.pumpAndSettle();
    await tester.tapAt(c.topLeft + p.view.toScreen(wall.mid));
    await tester.pumpAndSettle();
    // The door he just cut is gone, the room's own door is still there, and the
    // wall it was cut in is whole: an eraser that takes the wall to remove a
    // door is an eraser that removes a room.
    expect(openingRows(s.project).length, 1, reason: 'one door went');
    expect(planSourceOf(s.project).walls.length, 4, reason: 'the wall stayed');
  });
}
