// The drawing page on a phone, in Arabic, at the size he holds it.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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
      'ySpans': <double>[4, 4],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
    },
    'walls': <String, dynamic>{
      'rows': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
        <String, dynamic>{'id': 'W2', 'x0': 0, 'y0': 6, 'x1': 8, 'y1': 6, 't': 250, 'h': 3100, 'level': 0},
        <String, dynamic>{'id': 'W3', 'x0': 0, 'y0': 0, 'x1': 0, 'y1': 6, 't': 200, 'h': 3100, 'level': 0},
      ],
      'openings': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'O1', 'wallId': 'W1', 'from': 2.5, 'width': 1.4, 'height': 1.2, 'sill': 0.9},
      ],
    },
  },
);

/// The same plan with a door, a window and a desk: the library on one picture.
Project _furnished() => Project(
  name: 'مفروشة',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
    },
    'walls': <String, dynamic>{
      'rows': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
        <String, dynamic>{'id': 'W2', 'x0': 0, 'y0': 6, 'x1': 8, 'y1': 6, 't': 250, 'h': 3100, 'level': 0},
        <String, dynamic>{'id': 'W3', 'x0': 0, 'y0': 0, 'x1': 0, 'y1': 6, 't': 200, 'h': 3100, 'level': 0},
      ],
      'openings': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'O1', 'wallId': 'W1', 'from': 3.4, 'width': 0.9, 'height': 2.1, 'sill': 0, 'kind': 'door'},
        <String, dynamic>{'id': 'O2', 'wallId': 'W2', 'from': 2.0, 'width': 1.2, 'height': 1.4, 'sill': 0.9, 'kind': 'window'},
      ],
    },
    'plan': <String, dynamic>{
      'items': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'B1', 'kind': 'bed', 'x': 1.3, 'y': 4.3, 'angle': 0, 'w': 1.6, 'd': 2.0},
        <String, dynamic>{'id': 'WR1', 'kind': 'wardrobe', 'x': 6.6, 'y': 5.2, 'angle': 0, 'w': 1.2, 'd': 0.6},
        <String, dynamic>{'id': 'D1', 'kind': 'desk', 'x': 4.2, 'y': 4.6, 'angle': 30, 'w': 1.4, 'd': 0.7},
        <String, dynamic>{'id': 'C1', 'kind': 'chair', 'x': 5.2, 'y': 3.9, 'angle': 0, 'w': 0.5, 'd': 0.5},
        <String, dynamic>{'id': 'WC1', 'kind': 'wc', 'x': 6.9, 'y': 0.9, 'angle': 0, 'w': 0.4, 'd': 0.7},
        <String, dynamic>{'id': 'BT1', 'kind': 'bathtub', 'x': 5.0, 'y': 0.7, 'angle': 0, 'w': 1.7, 'd': 0.75},
        <String, dynamic>{'id': 'CN1', 'kind': 'counter', 'x': 1.6, 'y': 0.6, 'angle': 0, 'w': 2.4, 'd': 0.6},
        <String, dynamic>{'id': 'K1', 'kind': 'sink', 'x': 3.4, 'y': 0.6, 'angle': 0, 'w': 0.8, 'd': 0.6},
      ],
    },
  },
);

Future<AppState> _pump(WidgetTester tester) async {
  addTearDown(tester.view.reset);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 844);
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(_project());
  await tester.pumpWidget(_app(state));
  await tester.pumpAndSettle();
  return state;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('the wall being drawn, with its snap and its length', (WidgetTester tester) async {
    await _pump(tester);
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));

    final TestGesture g = await tester.startGesture(canvas.topLeft + const Offset(120, 470));
    await tester.pump();
    await g.moveTo(canvas.topLeft + const Offset(300, 474));
    await tester.pump();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_draw.png'),
    );
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a door, a window and a desk on one canvas', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_furnished());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);
    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_library.png'),
    );
  });

  testWidgets('the furniture in the sheet, where it can be typed and deleted', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_furnished());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -620));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_items_sheet.png'),
    );
  });

  testWidgets('a measurement between two points, and a desk standing on a wall', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    // A desk put on the bottom wall, which is a mistake the drawing should say.
    state.project!.put(StorageKey.planItems, <Map<String, dynamic>>[
      <String, dynamic>{'id': 'D1', 'kind': 'desk', 'x': 5.5, 'y': 0, 'angle': 0, 'w': 1.4, 'd': 0.7},
    ]);
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);

    await tester.tap(find.byIcon(Icons.straighten));
    await tester.pump();
    // The two ends of W2, which the wall itself states as 8.00: the measurement
    // has to say the same number the wall says.
    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));
    await tester.tapAt(origin + canvas.screenOf(const Offset(0, 6)));
    await tester.pump();
    await tester.tapAt(origin + canvas.screenOf(const Offset(8, 6)));
    await tester.pump();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_measure.png'),
    );
  });

  testWidgets('a wall offset beside a wall, and the gap measured between them', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));

    // Hold the bottom wall and offset it 1.20 m to the inside of the room.
    await tester.longPressAt(origin + canvas.screenOf(const Offset(4, 0)));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.build_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Offset the selected wall')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1.20');
    await tester.pump();
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();

    // The gap between the wall and the wall it came from.
    await tester.tap(find.byIcon(Icons.straighten));
    await tester.pump();
    final PlanCanvasState c2 = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    await tester.tapAt(origin + c2.screenOf(const Offset(4, 0)));
    await tester.pump();
    await tester.tapAt(origin + c2.screenOf(const Offset(4, 1.2)));
    await tester.pump();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_offset.png'),
    );
  });

  testWidgets('a wall trimmed back to the wall it meets: 2.00 m, and the row says 2.00', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    state.project!.put(StorageKey.wallsRows, <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W2', 'x0': 4, 'y0': -2, 'x1': 4, 'y1': 2, 't': 250, 'h': 3100, 'level': 0},
    ]);
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));
    await tester.longPressAt(origin + canvas.screenOf(const Offset(1, 0)));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.build_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Cut a wall back to this one')));
    await tester.pumpAndSettle();
    await tester.tapAt(origin + canvas.screenOf(const Offset(4, 1.5)));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_trim.png'),
    );
  });

  testWidgets('a wall grown to reach the wall it stops short of: 2.00 becomes 4.00', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    state.project!.put(StorageKey.wallsRows, <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 2, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W2', 'x0': 4, 'y0': -2, 'x1': 4, 'y1': 2, 't': 250, 'h': 3100, 'level': 0},
    ]);
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);

    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));
    await tester.longPressAt(origin + canvas.screenOf(const Offset(4, 1.5)));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.build_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Grow a wall until it reaches this one')));
    await tester.pumpAndSettle();
    await tester.tapAt(origin + canvas.screenOf(const Offset(1.8, 0)));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_extend.png'),
    );
  });

  testWidgets('two walls 150 mm apart: one label, not two on top of each other', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    state.project!.put(StorageKey.wallsRows, <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 8, 'y1': 0, 't': 150, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W2', 'x0': 0, 'y0': 0.15, 'x1': 8, 'y1': 0.15, 't': 150, 'h': 3100, 'level': 0},
      <String, dynamic>{'id': 'W3', 'x0': 0, 'y0': 0, 'x1': 0, 'y1': 0.15, 't': 150, 'h': 3100, 'level': 0},
    ]);
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_close_walls.png'),
    );
  });

  testWidgets('the page with the sheet closed: the canvas is the page', (WidgetTester tester) async {
    await _pump(tester);
    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_closed.png'),
    );
  });

  testWidgets('the page with the sheet open: the rows, and the drawing above them', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_open.png'),
    );
  });

  testWidgets('the length on the drawing is legible at phone size, measured', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    final TextPainter tp = TextPainter(
      text: const TextSpan(
        text: '8.00',
        style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 390);
    expect(tp.height, greaterThanOrEqualTo(11));
    expect(tp.width, greaterThanOrEqualTo(20));
    // ignore: avoid_print
    print('MEASURED: 8.00 at 11 px is ${tp.width.toStringAsFixed(1)} x ${tp.height.toStringAsFixed(1)} px');
  });

  testWidgets('a wall drawn at an angle keeps its angle on the paper', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Offset origin = tester.getTopLeft(find.byType(PlanCanvas));
    // Out of square mode first: square is the default, and a square snap takes
    // every wall to 0/90/180/270, so there is no angle to draw until it is off.
    await tester.tap(find.byIcon(Icons.crop_square));
    await tester.pump();
    // Inside the room, on empty drawing: a tap on a wall's end picks that end up
    // instead of starting a wall, which is a different job.
    await tester.tapAt(origin + canvas.screenOf(const Offset(1, 3)));
    await tester.pump();
    await tester.tapAt(origin + canvas.screenOf(const Offset(4, 5)));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_angle.png'),
    );
  });

  testWidgets('a whole room in one press: four walls, a door, and every piece named', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _arm(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('A whole room')));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_editor_room.png'),
    );
  });
}
