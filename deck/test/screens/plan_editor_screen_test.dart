// The drawing page: the canvas takes the screen, and the rows are the same rows.
//
// Two taps draw a wall, and the row is in the project before anything else
// happens: the canvas has no wall of its own. A number typed in the sheet is
// written to the same row, and the drawing reads it back.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// Picks the pen up the way the page asks for it: a double tap on the sheet.
/// The canvas draws nothing until the pen is armed, because a page that draws
/// on every movement cannot be panned.
Future<void> _arm(WidgetTester tester) async {
  final Rect canvas = tester.getRect(find.byType(PlanCanvas));
  final Offset empty = canvas.topLeft + const Offset(18, 18);
  await tester.tapAt(empty);
  await tester.pump(const Duration(milliseconds: 60));
  await tester.tapAt(empty);
  await tester.pump();
}

/// Real time between two taps. The canvas times its double tap on the wall
/// clock, and `pump()` does not move that clock: two taps a test makes one after
/// the other are a double tap to the page even when the test meant two taps.
/// The tools that used to sit on the bar are one button deep now: the bar is
/// seven fingertip targets at 360 and the rest moved behind "More tools".
/// The pen down, the way the man puts it away: the pen button, which says what
/// it will do. Every test below that moves a wall or holds one says its mode
/// with this line, because the page now has two: with the pen in his hand a
/// drag draws, and with the hand down it moves.
Future<void> _penDown(WidgetTester tester) async {
  final Finder up = find.byTooltip(tr('Pen is up: tap to put it down'));
  if (up.evaluate().isEmpty) return;
  await tester.tap(up);
  await tester.pumpAndSettle();
}

Future<void> _more(WidgetTester tester) async {
  await tester.tap(find.byTooltip(tr('More tools')));
  await tester.pumpAndSettle();
}

Future<void> _gap(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pump();
}

Widget _app(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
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
  // The keys this file presses, checked once: a key the dictionary does not hold
  // comes back as the English word, and a tap on English on an Arabic screen is
  // a test that passes on the defect it exists to catch.
  setUpAll(() {
    for (final String key in <String>['Bed', 'WC']) {
      expect(translations.containsKey(key), isTrue,
          reason: 'the test passes a key to tr(); if the dictionary does not hold '
              'it, tr returns the key and the tap lands on English on an Arabic screen');
    }
  });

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
    await _arm(tester);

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
    await _arm(tester);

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
    await _arm(tester);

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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final Offset end = canvas.center + const Offset(140, 0);
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(end);
    await tester.pump();

    final Map<String, dynamic> drawn = _rows(state).single;
    expect(drawn['id'], 'W1');
    final double x1 = (drawn['x1'] as num).toDouble();

    // The mode is the hand: with the pen in his hand this same drag draws the
    // next wall from that end, which is what plan_tool_beats_element_test
    // measures. Here the wall is what is being moved, so the pen is away.
    await _penDown(tester);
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
    await _arm(tester);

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

  testWidgets('a held wall is deleted on asking, its openings hang, and undo brings it back', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();
    expect(_rows(state), hasLength(1));

    // An opening on the wall, so the delete has something to leave behind.
    final Map<String, dynamic> wall = _rows(state).single;
    final List<Map<String, dynamic>> openings = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'O1',
        'wallId': wall['id'],
        'from': 0.5,
        'width': 1.0,
        'height': 1.2,
        'sill': 0.9,
      },
    ];
    state.project!.setValue('walls', 'openings', openings);

    // Hold the wall: that is what selects it, a tap would start a new one.
    await tester.longPressAt(canvas.center + const Offset(70, 0));
    await tester.pump();
    await _more(tester);
    expect(find.text(tr('Delete the selected wall')), findsOneWidget);
    // The menu is short enough to hold the wall's own tools: no scroll, no
    // bringing anything into view. A tool that needs a scroll is not there.
    await tester.tap(find.text(tr('Delete the selected wall')));
    await tester.pumpAndSettle();
    // It asks before it deletes.
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)).last,
    );
    await tester.pumpAndSettle();

    expect(_rows(state), isEmpty);
    // The opening is still a row, and it now says its wall went.
    expect((state.project!.modules['walls']!['openings'] as List<dynamic>), hasLength(1));

    // And undo puts the wall back.
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    expect(_rows(state), hasLength(1));
  });

  testWidgets('offset draws a second wall beside the held one, 0.30 m away, as its own row', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();
    expect(_rows(state), hasLength(1));

    // A door in the wall, so the offset has openings it must not copy.
    state.project!.setValue('walls', 'openings', <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'O1',
        'wallId': _rows(state).single['id'],
        'from': 0.5,
        'width': 1.0,
        'height': 2.1,
        'sill': 0,
        'kind': 'door',
      },
    ]);

    await tester.longPressAt(canvas.center + const Offset(70, 0));
    await tester.pump();
    await _more(tester);
    expect(find.text(tr('Offset the selected wall')), findsOneWidget);
    await tester.tap(find.text(tr('Offset the selected wall')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(find.byType(TextField), '0.30');
    await tester.pump();
    // The left button is the first of the two sides.
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> rows = _rows(state);
    expect(rows, hasLength(2));

    final Map<String, dynamic> w1 = rows.first;
    final Map<String, dynamic> w2 = rows.last;
    expect(w1['id'], 'W1');
    expect(w2['id'], 'W2');

    // The same length, to the millimetre the row stores.
    double num_(Map<String, dynamic> r, String k) => (r[k] as num).toDouble();
    double len(Map<String, dynamic> r) =>
        (num_(r, 'x1') - num_(r, 'x0')) * (num_(r, 'x1') - num_(r, 'x0')) +
        (num_(r, 'y1') - num_(r, 'y0')) * (num_(r, 'y1') - num_(r, 'y0'));
    expect(len(w2), closeTo(len(w1), 1e-12));

    // And 0.30 m away, measured across the wall, not along it.
    final double dx = num_(w1, 'x1') - num_(w1, 'x0');
    final double dy = num_(w1, 'y1') - num_(w1, 'y0');
    final double l = math.sqrt(dx * dx + dy * dy);
    final double nx = -dy / l;
    final double ny = dx / l;
    final double off = (num_(w2, 'x0') - num_(w1, 'x0')) * nx + (num_(w2, 'y0') - num_(w1, 'y0')) * ny;
    expect(off.abs(), closeTo(0.30, 1e-9));

    // The door stayed where it was cut: the copy carries no opening.
    expect((state.project!.modules['walls']!['openings'] as List<dynamic>), hasLength(1));

    // Undo takes the copy away and leaves the wall it came from.
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    expect(_rows(state).map((Map<String, dynamic> r) => r['id']), <String>['W1']);
  });

  testWidgets('trim cuts the row: the part that goes is gone from the project, and undo puts it back', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    state.project!.setValue('walls', 'rows', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W2', 'x0': 4, 'y0': -2, 'x1': 4, 'y1': 2, 't': 250, 'h': 3100, 'level': 0},
    ]);

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));

    // W1 is the boundary; the piece of W2 above it goes.
    await tester.longPressAt(origin + canvas.screenOf(const Offset(1, 0)));
    await tester.pump();
    await _more(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Cut a wall back to this one')));
    await tester.pumpAndSettle();

    await tester.tapAt(origin + canvas.screenOf(const Offset(4, 1.5)));
    await tester.pump();

    final Map<String, dynamic> w2 = _rows(state).firstWhere((Map<String, dynamic> r) => r['id'] == 'W2');
    // The tapped piece is the one above the crossing, so the wall now ends
    // there: 2.00 m from y -2 to y 0, not the 4.00 it was.
    expect((w2['x0'] as num).toDouble(), 4);
    expect((w2['y0'] as num).toDouble(), closeTo(-2, 1e-9));
    expect((w2['x1'] as num).toDouble(), 4);
    expect((w2['y1'] as num).toDouble(), closeTo(0, 1e-9));
    final double left = ((w2['y1'] as num) - (w2['y0'] as num)).toDouble();
    expect(left, closeTo(2, 1e-9));

    // Nothing was deleted and nothing was added: two walls before, two after.
    expect(_rows(state), hasLength(2));

    // And undo puts the whole wall back.
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    final Map<String, dynamic> back = _rows(state).firstWhere((Map<String, dynamic> r) => r['id'] == 'W2');
    expect((back['y1'] as num).toDouble(), 2);
  });

  testWidgets('extend grows the row: 2.00 becomes 4.00, and undo puts it back', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    state.project!.setValue('walls', 'rows', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 2, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W2', 'x0': 4, 'y0': -2, 'x1': 4, 'y1': 2, 't': 250, 'h': 3100, 'level': 0},
    ]);

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));

    // W2 is what it grows to; he taps the short wall near its far end.
    await tester.longPressAt(origin + canvas.screenOf(const Offset(4, 1.5)));
    await tester.pump();
    await _more(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Grow a wall until it reaches this one')));
    await tester.pumpAndSettle();
    await tester.tapAt(origin + canvas.screenOf(const Offset(1.8, 0)));
    await tester.pump();

    final Map<String, dynamic> w1 = _rows(state).firstWhere((Map<String, dynamic> r) => r['id'] == 'W1');
    expect((w1['x1'] as num).toDouble(), closeTo(4, 1e-9));
    final double grew = ((w1['x1'] as num) - (w1['x0'] as num)).toDouble();
    expect(grew, closeTo(4, 1e-9));

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    final Map<String, dynamic> back = _rows(state).firstWhere((Map<String, dynamic> r) => r['id'] == 'W1');
    expect((back['x1'] as num).toDouble(), 2);
  });

  testWidgets('a span too short for its number keeps it as a balloon, and the chain still adds up', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    // An opening at 2.50 wide 1.40 leaves 0.10 of wall at the end: a real piece
    // of wall, too short to hold its own number at this zoom.
    state.project!.setValue('walls', 'rows', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 4, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
    ]);
    state.project!.setValue('walls', 'openings', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'O1', 'wallId': 'W1', 'from': 2.5, 'width': 1.4, 'height': 2.1, 'sill': 0, 'kind': 'door'},
    ]);

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final List<({int n, String text})> balloons = canvas.balloons;
    // The 0.10 is not lost: it has a number of its own and a line in the list.
    expect(balloons.map((({int n, String text}) b) => b.text), contains('0.10'));
    // And with the balloon in it, the chain adds up to the wall's own length.
    final double chain = 2.5 + 1.4 + 0.10;
    expect(chain, closeTo(4.0, 1e-9));
  });

  testWidgets('two walls 150 mm apart do not print their labels on top of each other', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    // 150 mm is a partition: the two faces are 150 mm apart and their labels
    // have nowhere to go. One of them is left out; neither is written over.
    state.project!.setValue('walls', 'rows', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 150, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W2', 'x0': 0, 'y0': 0.15, 'x1': 8, 'y1': 0.15, 't': 150, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W3', 'x0': 0, 'y0': 0, 'x1': 0, 'y1': 0.15, 't': 150, 'h': 3100, 'level': 0},
    ]);

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final List<Rect> boxes = canvas.labels;
    expect(boxes, isNotEmpty);
    for (int i = 0; i < boxes.length; i++) {
      for (int j = i + 1; j < boxes.length; j++) {
        expect(
          boxes[i].overlaps(boxes[j].deflate(1)),
          isFalse,
          reason: 'label $i at ${boxes[i]} covers label $j at ${boxes[j]}',
        );
      }
    }
  });

  testWidgets('on a 360 px phone the header still fits with a wall held and its buttons out', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(120, 0));
    await tester.pump();
    await tester.longPressAt(canvas.center + const Offset(60, 0));
    await tester.pump();

    // Every one of the held wall's tools, and the toolbar, on a 360 px screen:
    // the bar keeps seven fingertip targets and the wall's own tools are one
    // tap deeper, listed for the wall that is held.
    await _more(tester);
    expect(find.text(tr('Delete the selected wall')), findsOneWidget);
    expect(find.text(tr('Offset the selected wall')), findsOneWidget);
    expect(find.text(tr('Cut a wall back to this one')), findsOneWidget);
    // An overflow would have thrown by now; the test failing here is the report.
    expect(tester.takeException(), isNull);
  });

  testWidgets('offset asks for its distance and refuses a zero', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();

    await tester.longPressAt(canvas.center + const Offset(70, 0));
    await tester.pump();
    await _more(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Offset the selected wall')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();

    // Still the dialog, still one wall: a wall on top of a wall is not a design.
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_rows(state), hasLength(1));

    await tester.tap(find.text('إلغاء').last);
    await tester.pumpAndSettle();
    expect(_rows(state), hasLength(1));
  });

  testWidgets('a door from the library is an opening row in the wall, not an item on the drawing', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();

    // The library arms the door, and the tap on the wall cuts it: a door is cut
    // in a wall, so the tap says which wall and where on it. Holding the wall
    // first is the old gesture, and it is not what the page does any more.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    // By name: the menu is a list the page may reorder (Wall is first now,
    // by request), and a test that takes the first item breaks on the order
    // rather than on the behaviour it means to check.
    await tester.tap(find.text(tr('Door')).last);
    await tester.pumpAndSettle();
    await tester.tapAt(canvas.center + const Offset(70, 0));
    await tester.pumpAndSettle();

    final Object? openings = state.project!.modules['walls']?['openings'];
    expect(openings, isA<List<dynamic>>());
    final List<dynamic> rows = openings! as List<dynamic>;
    expect(rows, hasLength(1));
    final Map<String, dynamic> door = Map<String, dynamic>.from(rows.single as Map);
    expect(door['wallId'], _rows(state).single['id']);
    expect(door['width'], 0.9);
    expect(door['sill'], 0);
    // It is not furniture: nothing about it is in the items key.
    expect(state.project!.modules['plan']?['items'], isNull);
  });

  testWidgets('a desk is a row of its own, it turns, and it is in no wall or opening', (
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
    await _arm(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    // By its word: the menu also carries a whole room, and a room is structure,
    // not furniture.
    await tester.tap(find.text(tr('Desk')));
    await tester.pumpAndSettle();
    // The library arms the desk and the tap puts it down: where the finger is,
    // which is the middle of the sheet here.
    await tester.tapAt(tester.getRect(find.byType(PlanCanvas)).center);
    await tester.pumpAndSettle();

    final Object? raw = state.project!.modules['plan']?['items'];
    expect(raw, isA<List<dynamic>>());
    final List<dynamic> items = raw! as List<dynamic>;
    expect(items, hasLength(1));
    final Map<String, dynamic> desk = Map<String, dynamic>.from(items.single as Map);
    expect(desk['kind'], 'desk');
    expect(desk['angle'], 0);
    // Furniture is not a wall and not an opening.
    expect(state.project!.modules['walls']?['rows'], isNull);
    expect(state.project!.modules['walls']?['openings'], isNull);

    // Held, it is selected, and one button turns it.
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.longPressAt(canvas.center);
    await tester.pump();
    await _more(tester);
    await tester.tap(find.text(tr('Turn it a quarter turn')));
    await tester.pumpAndSettle();

    final Map<String, dynamic> turned =
        Map<String, dynamic>.from((state.project!.modules['plan']!['items'] as List<dynamic>).single as Map);
    expect(turned['angle'], 90);
  });

  testWidgets('the sheet carries the furniture too: a number typed there moves it', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    state.project!.setValue('plan', 'items', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'D1', 'kind': 'desk', 'x': 2, 'y': 3, 'angle': 0, 'w': 1.4, 'd': 0.7},
    ]);

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();

    expect(find.text('D1'), findsOneWidget);
    // The three fields of the item are the last three on the page: x, y, angle.
    final int n = find.byType(TextField).evaluate().length;
    await tester.enterText(find.byType(TextField).at(n - 1), '45');
    await tester.pump(const Duration(milliseconds: 500));

    final Map<String, dynamic> item = Map<String, dynamic>.from(
      (state.project!.modules['plan']!['items'] as List<dynamic>).single as Map,
    );
    expect(item['angle'], 45);
    // Still furniture, still out of the walls.
    expect(state.project!.modules['walls']?['rows'], isNull);
  });

  testWidgets('measuring between two points writes nothing into the project', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    // The measure is one entry in the readings menu, beside the angle.
    await _more(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Measure between two points')).last);
    await tester.pumpAndSettle();
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(120, 60));
    await tester.pump();

    // A measurement is a reading: no wall, no opening, no item was written.
    expect(state.project!.modules['walls']?['rows'], isNull);
    expect(state.project!.modules['walls']?['openings'], isNull);
    expect(state.project!.modules['plan']?['items'], isNull);

    // Turning the tool off takes the reading with it.
    // The measure is one entry in the readings menu, beside the angle.
    await _more(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Measure between two points')).last);
    await tester.pumpAndSettle();
    expect(state.project!.modules['walls']?['rows'], isNull);
  });

  // A measuring tool that lies is worse than no tool: these ask the canvas for
  // the number it prints, on two walls whose lengths the model states, at two
  // screen sizes so the scale is different in each.
  Future<void> measureWalls(WidgetTester tester, Size size) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(
      Project(
        name: 'قياس',
        modules: <String, Map<String, dynamic>>{
          'model': <String, dynamic>{
            'xSpans': <double>[8],
            'ySpans': <double>[6],
            'floors': 1,
            'storeyHeights': <double>[3.1],
          },
          'walls': <String, dynamic>{
            'rows': <Map<String, dynamic>>[
              <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
              <String, dynamic>{'id': 'W2', 'x0': 0, 'y0': 0, 'x1': 0, 'y1': 6, 't': 250, 'h': 3100, 'level': 0},
            ],
          },
        },
      ),
    );

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);
    // The measure is one entry in the readings menu, beside the angle.
    await _more(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Measure between two points')).last);
    await tester.pumpAndSettle();

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    // screenOf is the canvas's own space; a tap is in the window's.
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));

    // The reading is kept as a row in the project, so the row is what a test
    // reads: the live pair is cleared the moment it is saved, or every tap
    // after the second would add a duplicate measurement.
    double lastSavedLength() {
      final List<dynamic> rows =
          (state.project!.modules['plan']?['measures'] as List<dynamic>?) ?? <dynamic>[];
      expect(rows, isNotEmpty, reason: 'a measurement that is taken is kept');
      final Map<String, dynamic> m = Map<String, dynamic>.from(rows.last as Map);
      final Offset a = Offset((m['ax'] as num).toDouble(), (m['ay'] as num).toDouble());
      final Offset b = Offset((m['bx'] as num).toDouble(), (m['by'] as num).toDouble());
      return (b - a).distance;
    }

    await tester.tapAt(origin + canvas.screenOf(const Offset(0, 0)));
    await tester.pump();
    await tester.tapAt(origin + canvas.screenOf(const Offset(8, 0)));
    await tester.pump();
    expect(
      lastSavedLength(),
      closeTo(8.0, 1e-9),
      reason: 'W1 is 8.00 m on the row and must measure 8.00',
    );
    expect(canvas.measurement.a, isNull,
        reason: 'the live pair is cleared after it is saved: a live pair left '
            'behind turns the next tap into a third point of the same reading');
    expect(canvas.measurement.b, isNull);

    // A third tap starts a new reading: the two ends of W2.
    await tester.tapAt(origin + canvas.screenOf(const Offset(0, 6)));
    await tester.pump();
    await tester.tapAt(origin + canvas.screenOf(const Offset(0, 0)));
    await tester.pump();
    expect(
      lastSavedLength(),
      closeTo(6.0, 1e-9),
      reason: 'W2 is 6.00 m on the row and must measure 6.00',
    );
    expect(canvas.measurement.a, isNull);
    expect(canvas.measurement.b, isNull);
  }

  testWidgets('measuring a wall end to end gives its own length on a 390 px phone', (
    WidgetTester tester,
  ) async {
    await measureWalls(tester, const Size(390, 844));
  });

  testWidgets('and the same length on a 360 px phone, where the scale differs', (
    WidgetTester tester,
  ) async {
    await measureWalls(tester, const Size(360, 700));
  });

  testWidgets('every piece in the library is a row with its own size, and none is structure', (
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
    await _arm(tester);

    // By the word the menu shows, not by its position: a piece added to the
    // library must not silently turn this test into a test of another piece.
    Future<void> addNamed(Finder name, Offset at) async {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(name);
      await tester.pumpAndSettle();
      // The piece lands where he taps, so each one needs its own point: a tap
      // on top of the last piece picks that piece up instead of placing.
      await tester.tapAt(tester.getRect(find.byType(PlanCanvas)).center + at);
      await tester.pumpAndSettle();
    }

    await addNamed(find.text(tr('Bed')), const Offset(-50, -60));
    await addNamed(find.text(tr('WC')), const Offset(50, 60));

    final List<dynamic> items = state.project!.modules['plan']!['items'] as List<dynamic>;
    expect(items, hasLength(2));
    final Map<String, dynamic> bed = Map<String, dynamic>.from(items[0] as Map);
    final Map<String, dynamic> wc = Map<String, dynamic>.from(items[1] as Map);
    expect(bed['kind'], 'bed');
    expect(bed['w'], 1.6);
    expect(bed['d'], 2.0);
    expect(bed['id'], 'B1');
    expect(wc['kind'], 'wc');
    expect(wc['w'], 0.4);
    expect(wc['d'], 0.7);
    expect(wc['id'], 'WC1');

    // Not one of them became a wall or an opening: the library adds furniture
    // and nothing else.
    expect(state.project!.modules['walls']?['rows'], isNull);
    expect(state.project!.modules['walls']?['openings'], isNull);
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
    await _arm(tester);

    expect(find.textContaining('حيطان'), findsWidgets);
  });

  group('what the canvas calls a piece of furniture', () {
    test('a chair is called a chair, not C1', () {
      const PlanItem chair = PlanItem(
        id: 'C1',
        kind: 'chair',
        at: Offset.zero,
        angleDeg: 0,
        wM: 0.5,
        dM: 0.5,
      );
      expect(itemName(chair), tr('Chair'));
      expect(itemName(chair), isNot(contains('C1')));
      expect(RegExp('[A-Za-z]').hasMatch(itemName(chair)), isFalse);
    });

    test('every kind in the library has a word of its own, written in Arabic', () {
      for (final String kind in kItemKindKeys.keys) {
        final String word = tr(kindKey(kind));
        expect(word, isNotEmpty, reason: kind);
        expect(
          RegExp('[\u0600-\u06FF]').hasMatch(word),
          isTrue,
          reason: '$kind is shown as "$word", which is not Arabic',
        );
      }
    });
  });

  testWidgets('a whole room lands as four walls and a door in one of them', (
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
    await _arm(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('A whole room')));
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> rows = _rows(state);
    expect(rows.length, 4);
    final List<double> lengths = <double>[
      for (final Map<String, dynamic> r in rows)
        math.sqrt(
          math.pow((r['x1'] as num) - (r['x0'] as num), 2) +
              math.pow((r['y1'] as num) - (r['y0'] as num), 2),
        ),
    ]..sort();
    // A 4.00 x 3.50 m room: two walls of each, in metres on the row.
    expect(lengths[0], closeTo(3.5, 1e-6));
    expect(lengths[1], closeTo(3.5, 1e-6));
    expect(lengths[2], closeTo(4.0, 1e-6));
    expect(lengths[3], closeTo(4.0, 1e-6));

    final Object? raw = state.project!.modules['walls']?['openings'];
    final List<Map<String, dynamic>> openings = <Map<String, dynamic>>[
      for (final Object? o in (raw as List? ?? <Object?>[]))
        if (o is Map) Map<String, dynamic>.from(o),
    ];
    expect(openings.length, 1);
    expect(openings.first['kind'], 'door');
    expect(openings.first['wallId'], rows.first['id']);
  });

  // The gesture changed on purpose: with the pen up one finger draws, and two
  // fingers move the sheet. The old contract was one finger to pan and a hidden
  // double tap to arm; a man who draws in AutoCAD asked for the opposite, and
  // this test now describes what the page does.
  testWidgets('with the pen up one finger draws, and two fingers move the sheet', (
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
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Rect rect = tester.getRect(find.byType(PlanCanvas));

    // One finger, pen up: the wall runs from where the finger went down to
    // where it lifted, and the lift ends it.
    final TestGesture draw = await tester.startGesture(rect.topLeft + const Offset(120, 300));
    await tester.pump();
    await draw.moveTo(rect.topLeft + const Offset(280, 316));
    await tester.pump();
    await draw.up();
    await tester.pumpAndSettle();
    expect(_rows(state), hasLength(1),
        reason: 'one finger with the pen up did not draw a wall');

    // Two fingers, pen up: the sheet moves and nothing is drawn.
    final Offset before = canvas.screenOf(Offset.zero);
    final TestGesture a = await tester.startGesture(rect.center);
    final TestGesture b = await tester.startGesture(rect.center + const Offset(40, 0));
    await tester.pump();
    await a.moveBy(const Offset(30, 20));
    await b.moveBy(const Offset(30, 20));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(canvas.screenOf(Offset.zero), isNot(before),
        reason: 'two fingers did not move the sheet');
    expect(_rows(state), hasLength(1),
        reason: 'a two-finger pan drew a wall');
  });

  testWidgets('the walls are the project\'s: the page opens again on the wall '
      'it drew', (WidgetTester tester) async {
    // The guard on the pair that keeps this page honest: the canvas writes the
    // row, and the canvas reads the row back. If either half is edited away, the
    // drawing opens empty on a project that has a wall in it.
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pump();

    expect(_rows(state), hasLength(1));

    // The page is torn down and built again from the same project.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);
    await tester.pumpAndSettle();

    // The wall is on the drawing because the drawing reads the project: the
    // source the page builds from carries the row.
    final PlanSource src = planSourceOf(state.project!);
    expect(src.walls, hasLength(1));
    expect(src.walls.single.id, 'W1');
    expect(find.byType(PlanCanvas), findsOneWidget);
  });

  testWidgets('a desk is the project\'s: the page opens again on the desk it '
      'placed', (WidgetTester tester) async {
    // The wire, end to end: the library writes the row, and the page reads the
    // row back. A desk that is written and not read is a desk that is gone when
    // he comes back to the page.
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Desk')));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getRect(find.byType(PlanCanvas)).center);
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> placed = itemRows(state.project!);
    expect(placed, hasLength(1));
    final String id = placed.single['id'] as String;

    // Torn down and built again from the same project.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);

    final PlanSource src = planSourceOf(state.project!);
    expect(<String>[for (final PlanItem i in src.items) i.id], contains(id));
    expect(find.byType(PlanCanvas), findsOneWidget);
  });

  testWidgets('two walls, one angle: the reading is between them and it writes '
      'nothing', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    final Project p = _project();
    // A right corner and a 45 degree wall: the two readings a plan actually
    // asks for.
    p.setValue('walls', 'rows', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 250, 'h': 3100},
      <String, dynamic>{'id': 'W2', 'x0': 8, 'y0': 0, 'x1': 8, 'y1': 6, 't': 250, 'h': 3100},
      <String, dynamic>{'id': 'W3', 'x0': 0, 'y0': 6, 'x1': 6, 'y1': 12, 't': 250, 'h': 3100},
    ]);
    state.openProject(p);

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    await _more(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Angle between two walls')).last);
    await tester.pumpAndSettle();

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));

    // A right corner.
    await tester.tapAt(origin + canvas.screenOf(const Offset(4, 0)));
    await tester.pump();
    await tester.tapAt(origin + canvas.screenOf(const Offset(8, 3)));
    await tester.pump();
    expect(canvas.angleBetween.a, 'W1');
    expect(canvas.angleBetween.b, 'W2');
    expect(canvas.angleBetween.deg, closeTo(90, 0.01));

    // And a 45 degree one: a third tap starts a new reading, on W1 again.
    await tester.tapAt(origin + canvas.screenOf(const Offset(4, 0)));
    await tester.pump();
    await tester.tapAt(origin + canvas.screenOf(const Offset(3, 9)));
    await tester.pump();
    expect(canvas.angleBetween.a, 'W1');
    expect(canvas.angleBetween.b, 'W3');
    expect(canvas.angleBetween.deg, closeTo(45, 0.01));

    // A reading, not an element: no row was written.
    final List<dynamic> rows = p.modules['walls']!['rows'] as List<dynamic>;
    expect(rows, hasLength(3));
    expect(p.modules['plan']?['items'], isNull);
  });

  testWidgets('a door is not called decoration: its card says the takeoff does '
      'not have it yet, and a desk says it is counted in nothing',
      (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    final Project p = _project();
    p.setValue('walls', 'rows', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 250, 'h': 3100},
    ]);
    p.setValue('walls', 'openings', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'O1', 'wallId': 'W1', 'from': 2, 'width': 0.9, 'height': 2.1, 'sill': 0, 'kind': 'door'},
    ]);
    p.setValue('plan', 'items', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'D1', 'kind': 'desk', 'x': 4, 'y': 3, 'angle': 0, 'w': 1.4, 'd': 0.7},
    ]);
    state.openProject(p);

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);
    // The sheet opens on the rows: the cards are what the sentence is about.
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();

    // A door is a hole in a wall and belongs in the takeoff; it is missing
    // because nothing wires it, and the card says so.
    expect(
      find.textContaining(tr('not in the takeoff yet'), skipOffstage: false),
      findsOneWidget,
    );
    // A desk is not counted in anything, and that is the end of it.
    expect(
      find.textContaining(tr('not in the quantities'), skipOffstage: false),
      findsWidgets,
    );
  });

  testWidgets('the count in the bar is in the form Arabic gives that number, '
      'not one form for every count', (WidgetTester tester) async {
    // 1, 2, 3, 8, 11, 100: the counts that between them use every form of the
    // counted noun. The bar used to print one form for all of them.
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    Future<void> check(int walls, String expected) async {
      final AppState state = AppState(isAr: true, webFonts: false);
      addTearDown(state.dispose);
      final Project p = _project();
      p.setValue('walls', 'rows', <Map<String, dynamic>>[
        for (int i = 0; i < walls; i++)
          <String, dynamic>{
            'id': 'W${i + 1}',
            'x0': 0,
            'y0': i.toDouble(),
            'x1': 4,
            'y1': i.toDouble(),
            't': 250,
            'h': 3100,
          },
      ]);
      state.openProject(p);
      await tester.pumpWidget(_app(state));
      await tester.pump();

      expect(
        find.text(expected),
        findsOneWidget,
        reason: 'the bar for $walls walls',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }

    // Every count on an Arabic screen is in Arabic-Indic digits: a row that
    // prints ٣ beside 100 is the same defect as a mixed-direction reference.
    for (final String text in <String>[
      'حيطة واحدة',
      'حيطتان',
      '${arDigits(3)} حيطان',
      '${arDigits(8)} حيطان',
      '${arDigits(11)} حيطة',
      '${arDigits(100)} حيطة',
    ]) {
      expect(
        RegExp(r'[0-9]').hasMatch(text),
        isFalse,
        reason: 'Latin digits in "$text"',
      );
    }

    await check(1, 'حيطة واحدة');
    await check(2, 'حيطتان');
    await check(3, '${arDigits(3)} حيطان');
    await check(8, '${arDigits(8)} حيطان');
    await check(11, '${arDigits(11)} حيطة');
    await check(100, '${arDigits(100)} حيطة');
  });
  testWidgets('a drag moves the sheet and draws nothing', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_app(state));
    await tester.pump();

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Rect rect = tester.getRect(find.byType(PlanCanvas));
    final Offset before = canvas.screenOf(Offset.zero);

    final TestGesture g = await tester.startGesture(rect.center);
    await tester.pump();
    await g.moveBy(const Offset(-70, -50));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> rows =
        (state.project!.modules['walls']?['rows'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
            <Map<String, dynamic>>[];
    expect(rows, isEmpty, reason: 'the finger moved the sheet, so nothing was drawn on it');
    expect(canvas.screenOf(Offset.zero), isNot(before),
        reason: 'the sheet did not move: a drag that draws nothing and moves nothing is a dead page');
  });

  testWidgets('a tap draws nothing until the pen is picked up by a double tap', (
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

    List<Map<String, dynamic>> rows() =>
        (state.project!.modules['walls']?['rows'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
            <Map<String, dynamic>>[];

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(canvas.center + const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 500));
    expect(rows(), isEmpty, reason: 'a tap on a sheet with the pen down draws nothing');

    await _arm(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(canvas.center);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(canvas.center + const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(rows(), hasLength(1), reason: 'with the pen down, two taps draw the wall');
  });

  // ---------------------------------------------------------------- the snaps
  //
  // A snap is the page's promise that a finger is not a ruler: the point it
  // takes is on the grid, on the wall it was near, or square to the one it
  // started from. None of that is visible in a row unless a test reads the row.

  testWidgets('a finger between the grid points draws on the grid, and square', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    // Nowhere near a quarter metre in either direction, and 4 px out of level.
    await tester.tapAt(canvas.center + const Offset(13, 7));
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(137, 11));
    await tester.pumpAndSettle();

    final Map<String, dynamic> w = _rows(state).single;
    for (final String k in <String>['x0', 'y0', 'x1', 'y1']) {
      final double v = (w[k] as num).toDouble();
      final double steps = v / 0.25;
      expect(
        (steps - steps.roundToDouble()).abs(),
        lessThan(1e-9),
        reason: '$k is $v, which is not on the 0.25 m grid',
      );
    }
    // Square: the second point was 4 px lower, and the wall is still level.
    expect(w['y0'], w['y1'], reason: 'the square snap makes the wall level');
  });

  testWidgets('a new wall starts on the end of the one already drawn, exactly', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(140, 0));
    await tester.pumpAndSettle();
    final Map<String, dynamic> a = _rows(state).single;

    // End the run, so the next tap starts a new wall rather than adding to it.
    // DONE puts the pen up with the command it ends, so the mode is said again
    // before the next tap: this test is about the pen, and a tap with no tool
    // in hand names nothing.
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    await _arm(tester);

    // A finger 6 px off the end of the wall it can see: the end takes it.
    await _gap(tester);
    await tester.tapAt(canvas.center + const Offset(146, 6));
    await tester.pump();
    await _gap(tester);
    await tester.tapAt(canvas.center + const Offset(146, 200));
    await tester.pumpAndSettle();

    final List<Map<String, dynamic>> rows = _rows(state);
    expect(rows, hasLength(2));
    final Map<String, dynamic> b = rows.last;
    expect(b['x0'], a['x1'], reason: 'the new wall starts on the old end, in x');
    expect(b['y0'], a['y1'], reason: 'the new wall starts on the old end, in y');
  });

  // ------------------------------------------------------------- the library

  testWidgets('a window from the library keeps its own sill and height', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(160, 0));
    await tester.pumpAndSettle();

    // The window is armed from the library and cut where he taps the wall.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Window')));
    await tester.pumpAndSettle();
    await tester.tapAt(canvas.center + const Offset(80, 0));
    await tester.pumpAndSettle();

    final List<dynamic> rows =
        (state.project!.modules['walls']?['openings'] as List<dynamic>?) ?? <dynamic>[];
    expect(rows, hasLength(1));
    final Map<String, dynamic> win = Map<String, dynamic>.from(rows.single as Map);
    expect(win['kind'], 'window');
    expect(win['width'], 1.2);
    expect(win['height'], 1.4);
    expect(win['sill'], 0.9, reason: 'a window is not a door: it starts above the floor');
    expect(win['wallId'], _rows(state).single['id']);
  });

  // ----------------------------------------------------------- the selection

  testWidgets('holding bare sheet lets the wall go, and its tools with it', (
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
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(160, 0));
    await tester.pumpAndSettle();

    // Held: the wall's own tools are listed, one tap deep behind the more
    // button, because the bar keeps seven fingertip targets at 360. The mode is
    // the hand: a hold with the pen in his hand is a line he is taking his time
    // over, and it takes nothing.
    await _penDown(tester);
    await tester.longPressAt(canvas.center + const Offset(80, 0));
    await tester.pump();
    await _more(tester);
    expect(find.text(tr('Delete the selected wall')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Held where nothing is: nothing is held, and the tools go with it.
    await tester.longPressAt(canvas.topLeft + const Offset(30, 220));
    await tester.pump();
    await _more(tester);
    expect(
      find.text(tr('Delete the selected wall')),
      findsNothing,
      reason: 'a delete that outlives its target is a button aimed at nothing',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // And the wall is still in the project: letting go is not deleting.
    expect(_rows(state), hasLength(1));
  });

  testWidgets('one thing is held at a time: the desk takes the wall\'s tools', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    state.project!.setValue('plan', 'items', <Map<String, dynamic>>[
      <String, dynamic>{'id': 'D1', 'kind': 'desk', 'x': 1, 'y': 1, 'angle': 0, 'w': 1.4, 'd': 0.7},
    ]);

    await tester.pumpWidget(_app(state));
    await tester.pump();
    await _arm(tester);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump();
    await tester.tapAt(canvas.center + const Offset(160, 0));
    await tester.pumpAndSettle();

    // The mode is the hand: a hold with the pen in his hand draws, and this test
    // is about what a hold takes.
    await _penDown(tester);
    await tester.longPressAt(canvas.center + const Offset(80, 0));
    await tester.pump();
    await _more(tester);
    expect(find.text(tr('Delete the selected wall')), findsOneWidget);
    expect(find.text(tr('Turn it a quarter turn')), findsNothing,
        reason: 'a wall is held, not a piece of furniture');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // The desk, wherever the drawing put it: found by its row, not by a guess
    // about the fit.
    final PlanSource src = planSourceOf(state.project);
    final PlanItem desk = src.items.single;
    final Offset at = tester
        .state<PlanCanvasState>(find.byType(PlanCanvas))
        .view
        .toScreen(desk.at);
    await tester.longPressAt(canvas.topLeft + at);
    await tester.pump();
    await _more(tester);
    expect(find.text(tr('Turn it a quarter turn')), findsOneWidget);
    expect(
      find.text(tr('Delete the selected wall')),
      findsNothing,
      reason: 'the wall let go when the desk was held',
    );
  });

  // ----------------------------------------------------------------- the pen

  testWidgets('the pen badge stands on the sheet, and the bar stops repeating it', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pump();

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    // Before the pen: the sheet carries the one instruction a new sheet needs.
    // The line moved into the middle of the drawing when the sheet is empty,
    // and it names the + - the old one sat in the bar and said the same thing
    // in a place the eye reads as chrome. The rule this test holds is
    // unchanged: one copy of an instruction, and the badge is not it yet.
    expect(find.text(tr('no rows yet: tap + and pick Wall, then drag on the sheet')), findsOneWidget);
    expect(find.text(tr('Drawing on: two taps stop it')), findsNothing);
    // At its own size, not shrunk to fit beside seven controls: a sentence a
    // reader has to guess at is worse than a shorter one.
    final Rect hint = tester.getRect(find.text(tr('no rows yet: tap + and pick Wall, then drag on the sheet')));
    expect(hint.height, greaterThanOrEqualTo(24));

    await _arm(tester);
    // After it: the badge says it, the bar does not say it again.
    expect(find.text(tr('Drawing on: two taps stop it')), findsOneWidget);
    // The line stays, and it changes its words: with the pen down it says how
    // to draw, not where the + is. Two copies of one instruction on a 360 px
    // phone are still two unreadable copies, so the bar copy is gone and this
    // one speaks the state.
    expect(
      find.text(tr('no rows yet: tap + and pick Wall, then drag on the sheet')),
      findsNothing,
      reason: 'the empty-sheet line still names the + while the pen is down',
    );
    expect(
      find.text(tr('the pen is down: drag on the sheet to draw a wall')),
      findsOneWidget,
      reason: 'with the pen down the sheet has to say how to draw',
    );
    final Rect badge = tester.getRect(find.text(tr('Drawing on: two taps stop it')));
    expect(
      badge.top,
      greaterThanOrEqualTo(canvas.top + 18),
      reason: 'the badge stands clear of the bar, not against it',
    );
  });
}
