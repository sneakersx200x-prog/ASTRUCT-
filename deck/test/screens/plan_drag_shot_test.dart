// The sheet moves under the finger: the same project, before and after one drag.
//
// The pictures are the subject. A drag that pans is only proven by two shots of
// one drawing, and the numbers beside them: the transform moves by the finger's
// own distance, and the project's rows are the same rows.
//
//   flutter test test/screens/plan_drag_shot_test.dart --update-goldens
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

import '../support/shot_ledger.dart';

Future<void> _fonts() async {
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

Widget _host(AppState state, Widget page) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: page),
  ),
);

Project _project() => Project(name: 'رسمة');

void main() {
  setUpAll(_fonts);

  testWidgets('one drawing, before and after the drag', (
    WidgetTester tester,
  ) async {
    // Every picture this test takes is compared; a difference is collected and
    // reported at the end, not thrown at the first one.
    final ShotLedger shots = ShotLedger(
      tester: tester,
      known: const <String, String>{},
      prefix: 'goldens',
      log: (String m) => print('SHOT $m'),
    );
    useLanguageForSession('ar');
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_host(state, const PlanEditorScreen()));
    await tester.pumpAndSettle();

    final PlanCanvasState canvas =
        tester.state<PlanCanvasState>(find.byType(PlanCanvas));
    final Rect rect = tester.getRect(find.byType(PlanCanvas));

    // The pen, by the double tap that picks it up.
    final Offset empty = rect.topLeft + const Offset(18, 18);
    await tester.tapAt(empty);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(empty);
    await tester.pump();

    // A wall, so the sheet has something on it to see move.
    await tester.tapAt(rect.topLeft + const Offset(90, 300));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tapAt(rect.topLeft + const Offset(260, 300));
    await tester.pumpAndSettle();
    // The run ends here: the two pictures are of one wall and a pan, and a
    // pending wall in the second one would be the picture of something else.
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    final Offset before = canvas.view.origin;
    final Object? rowsBefore = state.project!.modules['walls']?['rows'];
    await shots.shoot(find.byType(PlanCanvas), 'drag_before_360');

    // One drag, by a finger that moves 80 px left and 70 px up.
    final TestGesture g =
        await tester.startGesture(rect.topLeft + const Offset(200, 500));
    await tester.pump();
    await g.moveBy(const Offset(-40, -35));
    await tester.pump();
    await g.moveBy(const Offset(-40, -35));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();

    final Offset after = canvas.view.origin;
    final Object? rowsAfter = state.project!.modules['walls']?['rows'];
    // ignore: avoid_print
    print('view before: $before');
    // ignore: avoid_print
    print('view after:  $after');
    // ignore: avoid_print
    print('moved: ${after - before}');
    // ignore: avoid_print
    print('rows after drag: $rowsAfter');

    // The sheet moved by the finger's own distance, and the project did not.
    expect(after - before, const Offset(-80, -70));
    expect(rowsAfter.toString(), rowsBefore.toString());

    await shots.shoot(find.byType(PlanCanvas), 'drag_after_360');

    // A wall started and a finger down further along it: the pending wall and
    // the snap chip are on the sheet, and the pen's badge has to stand clear of
    // them both.
    await tester.tapAt(rect.topLeft + const Offset(140, 400));
    await tester.pump();
    final TestGesture chip =
        await tester.startGesture(rect.topLeft + const Offset(250, 480));
    await tester.pump();
    await shots.shoot(find.byType(PlanCanvas), 'pen_badge_and_chip_360');
    await chip.up();
    await tester.pump();
    clearLanguageOverride();
    shots.report();
  });
}
