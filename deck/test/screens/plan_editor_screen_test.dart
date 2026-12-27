// The drawing page: the canvas takes the screen, and the rows are the same rows.
//
// Two taps draw a wall, and the row is in the project before anything else
// happens: the canvas has no wall of its own. A number typed in the sheet is
// written to the same row, and the drawing reads it back.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _app(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    home: const Scaffold(body: PlanEditorScreen()),
  ),
);

Project _project() => Project(
  name: 'رسمة',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
    },
  },
);

List<Map<String, dynamic>> _rows(AppState state) {
  final Object? raw = state.project!.modules['walls']?['rows'];
  return <Map<String, dynamic>>[
    for (final Object? r in (raw as List? ?? <Object?>[]))
      if (r is Map) Map<String, dynamic>.from(r),
  ];
}

void main() {
  testWidgets('the canvas is the page: it takes every pixel the sheet does not', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();

    final Size canvas = tester.getSize(find.byType(PlanCanvas));
    expect(canvas.width, 390);
    expect(canvas.height, greaterThan(844 - 48 - 42 - 3));
  });

  testWidgets('two taps draw a wall, and the wall is a row in the project', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();

    final List<Map<String, dynamic>> rows = _rows(state);
    expect(rows, hasLength(1));
    final Map<String, dynamic> row = rows.single;
    expect(row['id'], 'W1');
    final double dx = (row['x1'] as num).toDouble() - (row['x0'] as num).toDouble();
    final double dy = (row['y1'] as num).toDouble() - (row['y0'] as num).toDouble();
    expect((dx * dx + dy * dy) > 1, isTrue);
    expect(dy.abs() < 1e-9, isTrue);
    expect(row['h'], 3100);
  });

  testWidgets('the sheet shows the row, and a number typed in it moves the wall', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();

    expect(find.text('W1'), findsNothing);
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();
    expect(find.text('W1'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(2), '12.5');
    await tester.pump(const Duration(milliseconds: 500));

    expect(_rows(state).single['x1'], 12.5);
  });

  testWidgets('dragging an end moves the wall, and it is the same row', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final Offset end = canvas.center + const Offset(140, 0);
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(end);
    await tester.pump();

    final Map<String, dynamic> drawn = _rows(state).single;
    expect(drawn['id'], 'W1');
    final double x1 = (drawn['x1'] as num).toDouble();

    // Pick the end up and pull it back along the wall.
    final TestGesture g = await tester.startGesture(end);
    await tester.pump();
    await g.moveBy(const Offset(-70, 0));
    await tester.pump();
    await g.up();
    await tester.pump();

    final List<Map<String, dynamic>> rows = _rows(state);
    expect(rows, hasLength(1));
    expect(rows.single['id'], 'W1');
    expect((rows.single['x1'] as num).toDouble(), lessThan(x1));
    // The other end did not move: a drag moves one end, not the wall.
    expect(rows.single['x0'], drawn['x0']);
  });

  testWidgets('undo puts the drawing back the way it was', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();
    expect(_rows(state), hasLength(1));

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();

    expect(_rows(state), isEmpty);
  });

  testWidgets('a project with no walls says so instead of showing an empty grid', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();

    expect(find.textContaining('حيطان'), findsWidgets);
  });
}
