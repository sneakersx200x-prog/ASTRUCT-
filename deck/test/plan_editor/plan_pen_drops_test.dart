// The pen goes up by itself after a placement from the library.
//
// It used to stay armed, so the drag a man made right after placing a column -
// the one that means "let me look at it" - drew a wall he never asked for.
// Nothing is inferred: the pen glyph and the canvas badge read the same value,
// so the mode change is seen.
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

Project _project() => Project(name: 'جديد');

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

PlanCanvasPainter _p(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint c) => c.painter)
    .whereType<PlanCanvasPainter>()
    .first;

void main() {
  setUpAll(_loadFonts);

  testWidgets('a placement from the library puts the pen up, and the drag pans', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);

    // The pen is up to start with; the library is what used to raise it.
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();
    expect(find.text(tr('Drawing on: two taps stop it')), findsOneWidget,
        reason: 'the pen is armed, and the sheet says so');

    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('A whole room')).last);
    await tester.pumpAndSettle();

    // The placement puts the pen up, and the two things that show the mode
    // follow it: the glyph on the bar and the badge on the sheet.
    expect(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')),
        findsOneWidget, reason: 'the pen is up again after a placement');
    expect(find.text(tr('Drawing on: two taps stop it')), findsNothing,
        reason: 'the badge goes with the pen, or the mode is inferred not seen');

    final int walls = planSourceOf(state.project).walls.length;
    expect(walls, 4, reason: 'the room is four walls');

    // The drag he makes to look at what he placed pans the sheet: it does not
    // draw a fifth wall across the room.
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final Offset before = _p(tester).view.toScreen(Offset.zero);
    final TestGesture g = await tester.startGesture(canvas.center);
    await tester.pump();
    await g.moveBy(const Offset(40, 30));
    await tester.pump();
    await g.moveBy(const Offset(60, 40));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();

    expect(planSourceOf(state.project).walls.length, walls,
        reason: 'a drag after a placement looks around, it does not draw');
    expect(_p(tester).view.toScreen(Offset.zero), isNot(before),
        reason: 'the sheet moved under the finger');

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_after_placement.png'));
  });
}
