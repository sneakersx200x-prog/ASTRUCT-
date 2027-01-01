// The tool in his hand, on the sheet.
//
// The bar showed which button was lit and the sheet said nothing: the thing
// about to happen under the finger had no shape of its own. Every tool now
// draws itself at the point the snap chose, and this test presses on the glass
// for each one rather than asking a button what colour it is.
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

Future<void> _tapTool(WidgetTester t, String tip) async {
  await t.tap(find.byTooltip(tr(tip)));
  await t.pumpAndSettle();
}

/// Puts a finger down, looks at the sheet, and lifts it.
Future<PlanTool?> _toolUnderFinger(WidgetTester t, Offset at) async {
  final TestGesture g = await t.startGesture(at);
  await t.pump(const Duration(milliseconds: 16));
  final PlanTool tool = _p(t).tool;
  final bool ring = _p(t).finger != null;
  expect(ring, isTrue, reason: 'a finger on the glass is a cursor on the glass');
  await g.up();
  await t.pumpAndSettle();
  expect(_p(t).finger, isNull, reason: 'the cursor leaves with the finger');
  return tool;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('every tool has its own shape under the finger', (WidgetTester tester) async {
    await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));

    expect(await _toolUnderFinger(tester, c.center), PlanTool.none,
        reason: 'the bare sheet is the arrow');

    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    expect(await _toolUnderFinger(tester, c.center), PlanTool.pen);

    await _tapTool(tester, 'Pick the eraser up: tap a wall or a piece to delete it');
    expect(await _toolUnderFinger(tester, c.center), PlanTool.eraser);

    await _tapTool(tester, 'Eraser is up: tap to put it down');
    await _tapTool(tester, 'Hand: drag the sheet, do not draw on it');
    expect(await _toolUnderFinger(tester, c.center), PlanTool.hand);

    await _tapTool(tester, 'Hand: tap to draw again');
    await _tapTool(tester, 'Add');
    await tester.tap(find.text(tr('Column: tap a crossing')).last);
    await tester.pumpAndSettle();
    expect(await _toolUnderFinger(tester, c.center), PlanTool.column);

    await _tapTool(tester, 'Add');
    await tester.tap(find.text(tr('Beam: tap a span')).last);
    await tester.pumpAndSettle();
    expect(await _toolUnderFinger(tester, c.center), PlanTool.beam);
  });

  testWidgets('the ring sits on the point the snap chose', (WidgetTester tester) async {
    await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');

    final TestGesture g = await tester.startGesture(c.center);
    await tester.pump(const Duration(milliseconds: 16));
    for (int i = 0; i < 4; i++) {
      await g.moveBy(const Offset(18, -9));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final PlanCanvasPainter p = _p(tester);
    expect(p.tool, PlanTool.pen);
    expect(p.finger, isNotNull);
    expect(p.snapAt, isNotNull,
        reason: 'the ring is on the snapped point, not on the raw finger');
    expect(p.snapAt, isNot(p.finger),
        reason: 'a grid snap that moved the point moves the ring with it');

    // The picture the man sees while he is still holding: the run, the ring on
    // the snapped point, and the length and angle in the chip before he lifts.
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_tool_cursor_drag.png'));
    await g.up();
    await tester.pumpAndSettle();
  });
}
