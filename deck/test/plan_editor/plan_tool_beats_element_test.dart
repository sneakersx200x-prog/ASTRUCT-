// The tool wins: a finger with the pen in his hand draws, it does not grab.
//
// He drew a wall, then went to carry on from its end, and the end was taken
// first: the old wall's end followed his finger and made an angle, and no
// second wall was started. The tool has to win over the thing under it, or no
// tool works anywhere near a drawing that already exists.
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

List<PlanWall> _walls(AppState s) => planSourceOf(s.project).walls;

Future<void> _tapTool(WidgetTester t, String tip) async {
  await t.tap(find.byTooltip(tr(tip)));
  await t.pumpAndSettle();
}

Future<void> _drag(WidgetTester t, Offset from, Offset by, {int steps = 4}) async {
  final TestGesture g = await t.startGesture(from);
  await t.pump(const Duration(milliseconds: 16));
  for (int i = 0; i < steps; i++) {
    await g.moveBy(by / steps.toDouble());
    await t.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('a drag from the end of a wall starts the next wall', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _drag(tester, c.center, const Offset(100, 0));
    final PlanWall first = _walls(s).first;
    expect(_walls(s).length, 1);

    // The gesture he makes to carry the drawing on: down on the end, drag away.
    await _drag(tester, _g(tester, _p(tester).view.toScreen(first.b)), const Offset(0, -80));

    expect(_walls(s).length, 2, reason: 'a second wall, not the first one moved');
    final PlanWall a = _walls(s)[0];
    expect(a.a, first.a, reason: 'the first wall keeps its start');
    expect(a.b, first.b, reason: 'and its end');
    expect(_walls(s)[1].a, first.b, reason: 'the new wall starts where the old one ended');

    // The tool is still in his hand: a third drag, with no trip to the bar.
    await _drag(tester, c.center + const Offset(-80, 90), const Offset(60, 0));
    expect(_walls(s).length, 3, reason: 'the pen stays in his hand after a wall');

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_second_wall_from_the_end.png'));
  });

  testWidgets('a tap with the column out does not select a wall', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await _tapTool(tester, 'Pick the pen up: drag on the sheet to draw a wall');
    await _drag(tester, c.center, const Offset(100, 0));
    await _tapTool(tester, 'Pen is up: tap to put it down');
    await _tapTool(tester, 'Add');
    await tester.tap(find.text(tr('Column: tap a crossing')).last);
    await tester.pumpAndSettle();

    final PlanWall w = _walls(s).first;
    final Offset mid = (_p(tester).view.toScreen(w.a) + _p(tester).view.toScreen(w.b)) / 2;
    await tester.tapAt(_g(tester, mid));
    await tester.pumpAndSettle();

    expect(tester.widget<PlanCanvas>(find.byType(PlanCanvas)).selectedId, isNull,
        reason: 'the tool owns the tap: the wall is not selected under it');
    // And with no grid there is no crossing, so the sheet names what is
    // missing instead of doing nothing at all.
    final Iterable<String> texts =
        tester.widgetList<Text>(find.byType(Text)).map((Text x) => x.data ?? '');
    // The page is Arabic, so the sentence is the dictionary's: a test that
    // looks for the English key would pass on a page nobody translated.
    expect(texts.any((String x) => x.contains('الشبكة')), isTrue,
        reason: 'a tool that can do nothing says why, in the page language');
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_column_names_the_gap.png'));
  });
}
