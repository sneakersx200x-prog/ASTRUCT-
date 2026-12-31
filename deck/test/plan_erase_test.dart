import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

const PlanWall _wall = PlanWall(
  id: 'w1',
  a: Offset(1, 1),
  b: Offset(4, 1),
  // 6 m thick so the middle of the fitted canvas is on it: the test is about
  // the tap, not about how thick a wall is drawn.
  thicknessM: 6.0,
  heightM: 3.0,
  level: 0,
  designed: false,
);

const PlanSource _src = PlanSource(
  walls: <PlanWall>[_wall],
  openings: <PlanOpening>[],
  hanging: <PlanHanging>[],
);

void main() {
  testWidgets('a tap with the eraser takes the wall and nothing else', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);

    String? erased;
    bool drawn = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      home: Scaffold(
        body: PlanCanvas(
          source: _src,
          label: const TextStyle(),
          penArmed: false,
          eraseMode: true,
          onWallErased: (String id) => erased = id,
          onWallDrawn: (Offset a, Offset b) => drawn = true,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final Rect rect = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(rect.center);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('ERASE tapped erased=$erased drawn=$drawn');
    expect(erased, 'w1', reason: 'the eraser did not take the wall under it');
    expect(drawn, isFalse, reason: 'the eraser tap also started a wall');
  });

  testWidgets('with the eraser down, a drag on bare sheet still pans', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    bool erased = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      home: Scaffold(
        body: PlanCanvas(
          source: const PlanSource(
            walls: <PlanWall>[],
            openings: <PlanOpening>[],
            hanging: <PlanHanging>[],
          ),
          label: const TextStyle(),
          penArmed: false,
          eraseMode: true,
          onWallErased: (String id) => erased = true,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.dragFrom(
        tester.getRect(find.byType(PlanCanvas)).center, const Offset(0, 40));
    await tester.pumpAndSettle();
    expect(erased, isFalse);
  });

  testWidgets('the eraser and the pen are one hand', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    useLanguageForSession('en');
    final AppState app = AppState(webFonts: false);
    app.openProject(Project(
      name: 'plan',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
        },
      },
    ));
    await tester.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: const PlanEditorScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    final Finder eraser = find.byTooltip(
        tr('Pick the eraser up: tap a wall or a piece to delete it'));
    expect(eraser, findsOneWidget, reason: 'the eraser is not on the bar');
    await tester.tap(eraser);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('ERASE bar eraserUp=${find.byTooltip(tr('Eraser is up: tap to put it down')).evaluate().isNotEmpty} '
        'penDown=${find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')).evaluate().isNotEmpty}');
    expect(find.byTooltip(tr('Eraser is up: tap to put it down')), findsOneWidget);
    // picking the pen puts the eraser down
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();
    expect(find.byTooltip(tr('Eraser is up: tap to put it down')), findsNothing);
    clearLanguageOverride();
  });
}
