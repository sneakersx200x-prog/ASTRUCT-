import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('a wall dragged by its body moves, the sheet stays still', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);

    const PlanWall wall = PlanWall(
      id: 'w1',
      a: Offset(1, 1),
      b: Offset(4, 1),
      // 6 m thick so the middle of the fitted canvas is on it: this test is
      // about the gesture, not about how thick a wall is drawn.
      thicknessM: 6.0,
      heightM: 3.0,
      level: 0,
      designed: false,
    );
    const PlanSource src = PlanSource(
      walls: <PlanWall>[wall],
      openings: <PlanOpening>[],
      hanging: <PlanHanging>[],
    );

    String? movedId;
    Offset? movedA;
    Offset? movedB;

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      home: Scaffold(
        body: PlanCanvas(
          source: src,
          label: const TextStyle(),
          penArmed: false,
          onWallMoved: (String id, Offset a, Offset b) {
            movedId = id;
            movedA = a;
            movedB = b;
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // One wall on an empty sheet: the view fits it, so its body runs through
    // the middle of the canvas and a finger there is on the wall.
    final Rect rect = tester.getRect(find.byType(PlanCanvas));
    final Offset onWall = rect.center;
    await tester.dragFrom(onWall, const Offset(0, 40));
    await tester.pumpAndSettle();

    // ignore: avoid_print
    print('MOVE id=$movedId a=$movedA b=$movedB');
    expect(movedId, 'w1', reason: 'the wall under the finger was not taken');
    // A finger dragged 40 px down takes the wall down the sheet: the model's
    // y falls, and it falls by the 40 px in metres, not by a step of its own.
    expect(movedA!.dy, lessThan(1.0),
        reason: 'the wall did not travel with the finger');
    expect(1.0 - movedA!.dy, closeTo(40 / 97.3333, 0.02),
        reason: 'the wall moved by something other than the finger');
    expect((movedB! - movedA!).distance, closeTo(3.0, 0.001),
        reason: 'the wall changed length while it was moved');
    expect((movedB!.dy - movedA!.dy).abs(), lessThan(0.001),
        reason: 'the wall changed angle while it was moved');
  });

  testWidgets('a drag on bare sheet still pans', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);

    const PlanSource src = PlanSource(
      walls: <PlanWall>[],
      openings: <PlanOpening>[],
      hanging: <PlanHanging>[],
    );
    bool moved = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      home: Scaffold(
        body: PlanCanvas(
          source: src,
          label: const TextStyle(),
          penArmed: false,
          onWallMoved: (String id, Offset a, Offset b) => moved = true,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.dragFrom(
        tester.getRect(find.byType(PlanCanvas)).center, const Offset(0, 40));
    await tester.pumpAndSettle();
    expect(moved, isFalse, reason: 'a drag on bare sheet moved a wall');
  });
}
