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
  await t.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
  await t.pumpAndSettle();
  return app;
}

PlanCanvasPainter _p(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint c) => c.painter)
    .whereType<PlanCanvasPainter>()
    .first;

void main() {
  setUpAll(_loadFonts);

  // He filmed a preview that never became a wall, and the readout jumped
  // 13.00 m to 47.76 m in one frame: the view zoomed, which only two fingers
  // do. A hand holding a phone rests on the glass and a long thumb reaches
  // past the line it draws, so on a real phone a second contact during a drag
  // is the rule. While a wall is being drawn that contact is ignored: the wall
  // lands and the view does not move.
  testWidgets('a second finger during a wall drag does not take the wall', (
    WidgetTester t,
  ) async {
    final AppState app = await _open(t);
    final Rect r = t.getRect(find.byType(PlanCanvas));
    final double before = _p(t).view.pxPerM;

    final TestGesture a = await t.startGesture(r.topLeft + const Offset(70, 300));
    await t.pump();
    await a.moveBy(const Offset(40, 20));
    await t.pump();
    // A palm, or a thumb resting past the line, lands mid-drag.
    final TestGesture b = await t.startGesture(r.topLeft + const Offset(200, 500));
    await t.pump();
    await b.moveBy(const Offset(-40, -60));
    await t.pump();
    await a.moveBy(const Offset(60, 20));
    await t.pump();
    await b.up();
    await t.pump();
    await a.moveBy(const Offset(20, 10));
    await t.pump();
    await a.up();
    await t.pumpAndSettle();

    expect(planSourceOf(app.project).walls.length, 1,
        reason: 'the finger that started the line ends it: the wall lands');
    expect(_p(t).view.pxPerM, closeTo(before, 1e-9),
        reason: 'a second contact during a draw must not zoom the sheet');
    expect(find.text(tr('a second finger came down mid-drag')), findsNothing,
        reason: 'the draw is no longer taken away, so nothing is reported');
  });

  // The other silent gate: a press that became a drag while a wall was under
  // the finger. The wall must land, because the pen was down and the line was
  // drawn - ending it in the hold branch dropped it without a word.
  testWidgets('a long press on a wall that turns into a drag still lands it', (
    WidgetTester t,
  ) async {
    final AppState app = await _open(t);
    final Rect r = t.getRect(find.byType(PlanCanvas));

    // One wall first, so there is a body to press on.
    final TestGesture first = await t.startGesture(r.topLeft + const Offset(70, 300));
    await t.pump();
    await first.moveBy(const Offset(60, 15));
    await t.pump();
    await first.moveBy(const Offset(60, 15));
    await t.pump();
    await first.up();
    await t.pumpAndSettle();
    expect(planSourceOf(app.project).walls.length, 1, reason: 'the first wall lands');

    // Now a press that stays put long enough to be a long press, on that
    // wall's body, and then drags: the pen is down, so it draws.
    final TestGesture g = await t.startGesture(r.topLeft + const Offset(130, 315));
    await t.pump(const Duration(milliseconds: 700));
    await g.moveBy(const Offset(60, 40));
    await t.pump();
    await g.moveBy(const Offset(40, 30));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();

    expect(planSourceOf(app.project).walls.length, 2,
        reason: 'the pen was down and the line was drawn: it is a wall, '
            'even though the press started as a hold');
  });

  // A drag that ends where it started, or a line of 3 cm, is a drag he drew and
  // got nothing from. The words carry the length: '3 cm' is an answer where
  // 'less than 5 cm' is a rule. The formatter is what the canvas calls, so the
  // number in the bar is this number.
  test('a line too short to be a wall carries its length', () {
    // The number in the words is the number that was measured: 3 cm for a
    // 3 cm line, 4 for a 4 cm one, and nothing at all once it is a wall.
    expect(shortLineMessage(0.03),
        trf('the line is {0} cm and the least is 5 cm', <String>['3']));
    expect(shortLineMessage(0.04),
        trf('the line is {0} cm and the least is 5 cm', <String>['4']));
    expect(shortLineMessage(0.03), isNot(shortLineMessage(0.04)),
        reason: 'two different lines do not print the same length');
    expect(shortLineMessage(0.05), isNull, reason: '5 cm is a wall');
    expect(shortLineMessage(2.4), isNull);
  });

  // No project open: the sheet still draws, so a wall used to go nowhere in
  // silence. It says so now.
  testWidgets('a wall with no project open says so', (WidgetTester t) async {
    useLanguageForSession('ar');
    final AppState app = AppState(webFonts: false)..isAr = true;
    addTearDown(app.dispose);
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(360, 780);
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(app));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await t.pumpAndSettle();

    final Rect r = t.getRect(find.byType(PlanCanvas));
    final TestGesture g = await t.startGesture(r.topLeft + const Offset(70, 300));
    await t.pump();
    await g.moveBy(const Offset(60, 20));
    await t.pump();
    await g.moveBy(const Offset(40, 20));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();

    expect(find.text(tr('No project open')), findsOneWidget,
        reason: 'a wall with nowhere to go is said out loud');
  });

  // A tap with the pen armed is how a chain gets its next point. It is not a
  // dropped line, and reporting it as one put a red bar across the page for the
  // most ordinary gesture on it - and pushed the canvas down under the next
  // tap. Ten tests in the page's own file were red because of it.
  testWidgets('a tap with the pen armed is not a dropped line', (
    WidgetTester t,
  ) async {
    final AppState app = await _open(t);
    final Rect r = t.getRect(find.byType(PlanCanvas));

    await t.tapAt(r.topLeft + const Offset(80, 300));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fault-bar')), findsNothing,
        reason: 'a tap that places a point is not a drag that went wrong');

    await t.tapAt(r.topLeft + const Offset(220, 320));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fault-bar')), findsNothing);
    expect(planSourceOf(app.project).walls.length, 1,
        reason: 'the two taps are one wall, drawn as a chain');
  });
}
