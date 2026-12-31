// The gesture: a drag moves the sheet, and a wall is two taps that mean it.
//
//   flutter test test/screens/plan_gesture_shot_test.dart --update-goldens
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

// A sheet with no grid on it: the gesture is the subject, and a building's
// columns behind it would be the picture of something else.
Project _project() => Project(name: 'رسمة');

void main() {
  setUpAll(_fonts);

  testWidgets('a drag pans the sheet and draws nothing; two taps draw', (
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

    // The pen, by the double tap that picks it up: two taps close in time and
    // in place, the way the page's own tests arm it.
    final Offset empty = rect.topLeft + const Offset(18, 18);
    await tester.tapAt(empty);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(empty);
    await tester.pump();

    // A drag across the sheet: the sheet moves, and nothing is drawn.
    final TestGesture g =
        await tester.startGesture(rect.topLeft + const Offset(80, 420));
    await tester.pump();
    await g.moveTo(rect.topLeft + const Offset(240, 300));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('after drag: walls=${state.project!.modules['walls']}');
    await shots.shoot(find.byType(PlanCanvas), 'gesture_drag_360');

    // Two taps that mean a wall.
    await tester.tapAt(rect.topLeft + const Offset(80, 470));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tapAt(rect.topLeft + const Offset(250, 470));
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('after taps: walls=${state.project!.modules['walls']}');
    await shots.shoot(find.byType(PlanCanvas), 'gesture_two_taps_360');
    clearLanguageOverride();
    shots.report();
  });
}
