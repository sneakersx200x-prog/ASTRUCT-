// The chip follows the finger, and it is never on the point being drawn.
//
// Pinned in the corner, the number and the line were at two ends of the glass.
// On the point itself is worse: it covers the thing being drawn. This presses
// in each of the four corners - where a chip pinned to a side or to the top
// would leave the sheet or cover the line - and asks the painter where the box
// ended up.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math' as math;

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
  await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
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

  for (final (String name, Offset from, Offset by) in <(String, Offset, Offset)>[
    ('the top-left corner', const Offset(30, 40), const Offset(60, 30)),
    ('the top-right corner', const Offset(330, 40), const Offset(-60, 30)),
    ('the bottom-left corner', const Offset(30, 640), const Offset(60, -30)),
    ('the bottom-right corner', const Offset(330, 640), const Offset(-60, -30)),
  ]) {
    testWidgets('the chip stays on the sheet and off the line, from $name', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      final Rect c = tester.getRect(find.byType(PlanCanvas));
      final TestGesture g = await tester.startGesture(c.topLeft + from);
      await tester.pump(const Duration(milliseconds: 16));
      for (int i = 0; i < 3; i++) {
        await g.moveBy(by / 3);
        await tester.pump(const Duration(milliseconds: 16));
      }

      final PlanCanvasPainter p = _p(tester);
      final Rect? chip = p.readoutRect;
      expect(chip, isNotNull, reason: 'a run in progress reads out its length');
      expect(chip!.left, greaterThanOrEqualTo(0.0));
      expect(chip.top, greaterThanOrEqualTo(0.0));
      expect(chip.right, lessThanOrEqualTo(c.width),
          reason: 'a chip off the edge is worse than a chip in the corner');
      expect(chip.bottom, lessThanOrEqualTo(c.height));
      expect(chip.contains(p.snapAt ?? p.finger!), isFalse,
          reason: 'the chip must not cover the point being drawn');
      final Offset finger = p.finger!;
      // Beside the finger: the gap from the finger to the nearest edge of the
      // box is the offset the chip is placed at, not the width of the screen.
      final double dx = math.max(0, math.max(chip.left - finger.dx, finger.dx - chip.right));
      final double dy = math.max(0, math.max(chip.top - finger.dy, finger.dy - chip.bottom));
      expect(math.sqrt(dx * dx + dy * dy), lessThan(45),
          reason: 'the chip is beside the finger, not across the screen');
      await g.up();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('with room to the right the chip goes up and to the right', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final Offset at = c.topLeft + const Offset(110, 380);
    final TestGesture g = await tester.startGesture(at);
    await tester.pump(const Duration(milliseconds: 16));
    await g.moveBy(const Offset(40, 20));
    await tester.pump(const Duration(milliseconds: 16));

    final PlanCanvasPainter p = _p(tester);
    final Rect chip = p.readoutRect!;
    final Offset finger = p.finger!;
    expect(chip.left, greaterThan(finger.dx), reason: 'to the right of the finger');
    expect(chip.bottom, lessThan(finger.dy), reason: 'above the finger');
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_readout_beside_finger.png'));
    await g.up();
    await tester.pumpAndSettle();
  });
}
