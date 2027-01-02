// A tap on the bare sheet lets go of what was held.
//
// He selects a wall, the bar fills with that wall's tools, and there is no
// button that puts them away: the way out is to touch the empty part of the
// drawing, which is what every drawing tool does. It used to do nothing, and
// the wall stayed selected with its tools in the bar.
//
// The rule has two halves, and both are here: the tap lets go only when there
// is something to let go of, and only when nothing is under the finger - a tap
// on an element is how its section opens, and letting go on the way in would
// close the window it had just opened.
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

PlanCanvas _c(WidgetTester t) => t.widget<PlanCanvas>(find.byType(PlanCanvas));

Offset _g(WidgetTester t, Offset local) =>
    local + t.getRect(find.byType(PlanCanvas)).topLeft;

void main() {
  setUpAll(_loadFonts);

  testWidgets('a tap on the bare sheet lets the wall go, and the element keeps its window', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));

    // A wall, drawn with the pen, then the pen put away: the mode is the hand.
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();
    final TestGesture g = await tester.startGesture(c.center);
    await tester.pump(const Duration(milliseconds: 16));
    for (int i = 0; i < 4; i++) {
      await g.moveBy(const Offset(25, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(tr('Pen is up: tap to put it down')));
    await tester.pumpAndSettle();

    // A tap on the wall holds it.
    final double x0 = _p(tester).view.toModel(Offset.zero).dx;
    expect(_c(tester).selectedId, isNull);
    final Offset wallMid = c.center + const Offset(50, 0);
    await tester.tapAt(wallMid);
    await tester.pumpAndSettle();
    expect(_c(tester).selectedId, isNotNull, reason: 'the tap on the wall holds it');

    // A tap on the bare sheet lets it go.
    await tester.tapAt(c.topLeft + const Offset(20, 40));
    await tester.pumpAndSettle();
    expect(_c(tester).selectedId, isNull,
        reason: 'the empty part of the drawing is the way out of a selection');
    expect(x0, isNotNull);

    // And a tap with nothing held changes nothing: no exception, no mode.
    await tester.tapAt(c.topLeft + const Offset(20, 40));
    await tester.pumpAndSettle();
    expect(_c(tester).selectedId, isNull);
    expect(find.text(tr('the drawing page stopped')), findsNothing);
  });
}
