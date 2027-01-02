// Every snap has a switch, and the switch does what it says.
//
// A snap that cannot be turned off is a prison: the page has seven of them, and
// until now only the square one could be turned off. This holds both halves of
// the promise - the menu shows the state of every snap, and turning one off
// really stops it catching the point.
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
import 'package:astruct/plan_editor/plan_geometry.dart';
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
  tester.view.physicalSize = const Size(390, 844);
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

Future<void> _menu(WidgetTester t) async {
  await t.tap(find.byTooltip(tr('More tools')));
  await t.pumpAndSettle();
}

Future<void> _snaps(WidgetTester t) async {
  await t.tap(find.byTooltip(tr('More tools')));
  await t.pumpAndSettle();
  await t.tap(find.text(tr('Snaps')).last);
  await t.pumpAndSettle();
}

Future<void> _closeSnaps(WidgetTester t) async {
  await t.tap(find.text(tr('DONE')).last);
  await t.pumpAndSettle();
}

/// Whether the switch whose label is [label] is on. The label is the finder the
/// caller wrote with its own literal, so the English-finder guard reads the
/// words the test actually looks for instead of a variable it cannot decide.
bool _checked(WidgetTester t, Finder label) {
  final Finder tile = find.ancestor(
    of: label,
    matching: find.byType(CheckboxListTile),
  );
  return t.widget<CheckboxListTile>(tile).value ?? false;
}

Future<void> _drag(WidgetTester t, Offset from, Offset to) async {
  final TestGesture g = await t.startGesture(from);
  await t.pump(const Duration(milliseconds: 16));
  final Offset step = (to - from) / 4;
  for (int i = 0; i < 4; i++) {
    await g.moveBy(step);
    await t.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  // The keys this file presses, checked once: a key the dictionary does not hold
  // comes back as the English word, and a tap on English on an Arabic screen is
  // a test that passes on the defect it exists to catch.
  setUpAll(() {
    for (final String key in <String>[
      'Close the shape on its first point',
      'DONE',
      "Match the opposite wall's length",
      'Snap onto a wall',
      'Snap to forty-five degrees',
      'Snap to the grid',
      'Snap to the middle of a wall',
      'Snap to wall ends',
      'Snaps',
      'Square walls: hold the angle',
    ]) {
      expect(translations.containsKey(key), isTrue,
          reason: 'the test passes a key to tr(); if the dictionary does not hold '
              'it, tr returns the key and the tap lands on English on an Arabic screen');
    }
  });


  testWidgets('the grid switch is shown, and turning it off lets the point off the grid', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));

    // A point whose model coordinates are deliberately off the 0.25 m grid, so
    // "it is not on the grid" is a fact about the snap and not about the pixels.
    Offset to = c.center + const Offset(47, -53);
    Offset model = canvas.view.toModel(to - c.topLeft);
    int nudge = 0;
    while (((model.dx / 0.25).roundToDouble() * 0.25 - model.dx).abs() < 1e-6 &&
        ((model.dy / 0.25).roundToDouble() * 0.25 - model.dy).abs() < 1e-6) {
      to += const Offset(1, 1);
      model = canvas.view.toModel(to - c.topLeft);
      if (++nudge > 40) break;
    }

    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();

    await _snaps(tester);
    expect(_checked(tester, find.text(tr('Snap to the grid')).last), isTrue, reason: 'the grid is on when the page opens');
    await tester.tap(find.text(tr('Snap to the grid')));
    await tester.pumpAndSettle();
    expect(_checked(tester, find.text(tr('Snap to the grid')).last), isFalse, reason: 'the switch shows the state it is in');
    // Square too: the angle is its job, and this test is about the grid. With
    // it on, the end of the wall is squared to the start whatever the grid does.
    expect(_checked(tester, find.text(tr('Square walls: hold the angle')).last), isTrue);
    await tester.tap(find.text(tr('Square walls: hold the angle')));
    await tester.pumpAndSettle();
    expect(_checked(tester, find.text(tr('Square walls: hold the angle')).last), isFalse);
    await _closeSnaps(tester);

    await _drag(tester, c.center + const Offset(-90, 40), to);
    final Map<String, dynamic> row = wallRows(s.project).single;
    expect((row['x1'] as num).toDouble(), closeTo(model.dx, 1e-6),
        reason: 'with the grid off the drawing takes the point the finger is on');
    expect((row['y1'] as num).toDouble(), closeTo(model.dy, 1e-6));
  });

  test('every snap stops catching the point when its switch is off', () {
    const double px = 40; // 14 px of tolerance is 0.35 m here
    const PlanRunM w1 = PlanRunM('W1', Offset(0, 0), Offset(5, 0));

    SnapHit run(SnapSettings st,
            {Offset raw = Offset.zero,
            Offset? anchor,
            List<PlanRunM> runs = const <PlanRunM>[w1],
            Offset? chainStart,
            bool chainCanClose = false}) =>
        resolveSnap(
          raw: raw,
          anchor: anchor,
          runs: runs,
          points: <Offset>[for (final PlanRunM r in runs) ...<Offset>[r.a, r.b]],
          settings: st,
          pxPerM: px,
          chainStart: chainStart,
          chainCanClose: chainCanClose,
        );

    // The end of a wall.
    expect(run(const SnapSettings(), raw: const Offset(5.03, 0.02)).kind, SnapKind.endpoint);
    expect(run(const SnapSettings(endpoint: false), raw: const Offset(5.03, 0.02)).kind,
        isNot(SnapKind.endpoint));

    // The middle of a wall.
    expect(run(const SnapSettings(), raw: const Offset(2.52, 0.03)).kind, SnapKind.midpoint);
    expect(run(const SnapSettings(midpoint: false), raw: const Offset(2.52, 0.03)).kind,
        isNot(SnapKind.midpoint));

    // A right angle onto a wall.
    expect(
        run(const SnapSettings(), raw: const Offset(1.5, 0.05), anchor: const Offset(1.4, 3)).kind,
        SnapKind.perpendicular);
    expect(
        run(const SnapSettings(perpendicular: false), raw: const Offset(1.5, 0.05),
                anchor: const Offset(1.4, 3))
            .kind,
        isNot(SnapKind.perpendicular));

    // Square to the wall being drawn from.
    final SnapHit square = run(const SnapSettings(), raw: const Offset(3.1, 1.2), anchor: Offset.zero);
    expect(square.kind, SnapKind.ortho);
    expect(square.point.dy, 0.0);
    expect(run(const SnapSettings(ortho: false), raw: const Offset(3.1, 1.2), anchor: Offset.zero).kind,
        isNot(SnapKind.ortho));

    // The length of the wall opposite.
    final SnapHit same =
        run(const SnapSettings(), raw: const Offset(4.9, 5.1), anchor: const Offset(0, 5));
    expect(same.kind, SnapKind.equalRun);
    expect(same.point.dx, closeTo(5.0, 1e-9));
    expect(
        run(const SnapSettings(equalRun: false), raw: const Offset(4.9, 5.1),
                anchor: const Offset(0, 5))
            .kind,
        isNot(SnapKind.equalRun));

    // Forty-five degrees: taken when it is clearly nearer 45 than square, and
    // never when the finger is on a square angle.
    const List<PlanRunM> noWalls = <PlanRunM>[];
    final SnapHit diag = run(const SnapSettings(),
        runs: noWalls,
        raw: Offset(5 * math.cos(43 * math.pi / 180), 5 * math.sin(43 * math.pi / 180)),
        anchor: Offset.zero);
    expect(diag.kind, SnapKind.diagonal);
    expect((diag.point.dx.abs() - diag.point.dy.abs()).abs(), lessThan(1e-9),
        reason: 'a diagonal is 45 degrees: the two legs are the same');
    expect(
        run(const SnapSettings(diagonal: false),
                runs: noWalls,
                raw: Offset(5 * math.cos(43 * math.pi / 180), 5 * math.sin(43 * math.pi / 180)),
                anchor: Offset.zero)
            .kind,
        SnapKind.ortho,
        reason: 'with the switch off the wall is square, as it was before');
    // And square keeps its wall: three degrees off square is square.
    expect(
        run(const SnapSettings(),
                runs: noWalls,
                raw: Offset(3 * math.cos(3 * math.pi / 180), 3 * math.sin(3 * math.pi / 180)),
                anchor: Offset.zero)
            .kind,
        SnapKind.ortho);

    // Closing the shape on its first point.
    const List<PlanRunM> away = <PlanRunM>[PlanRunM('W1', Offset(6, 0), Offset(9, 0))];
    expect(
        run(const SnapSettings(), raw: const Offset(0.1, 0.05), runs: away,
                anchor: const Offset(3, 3), chainStart: Offset.zero, chainCanClose: true)
            .kind,
        SnapKind.close);
    expect(
        run(const SnapSettings(close: false), raw: const Offset(0.1, 0.05), runs: away,
                anchor: const Offset(3, 3), chainStart: Offset.zero, chainCanClose: true)
            .kind,
        isNot(SnapKind.close));
  });

  testWidgets('every snap is on one page, with its state and what it does', (WidgetTester tester) async {
    await _pump(tester);
    await _snaps(tester);
    // Every switch, named one by one: a list of literals the guard can read,
    // and a missing one reds this test by name.
    expect(find.text(tr('Square walls: hold the angle')), findsOneWidget);
    expect(_checked(tester, find.text(tr('Square walls: hold the angle')).last), isTrue);
    expect(find.text(tr('Snap to forty-five degrees')), findsOneWidget);
    expect(_checked(tester, find.text(tr('Snap to forty-five degrees')).last), isTrue);
    expect(find.text(tr('Snap to the grid')), findsOneWidget);
    expect(_checked(tester, find.text(tr('Snap to the grid')).last), isTrue);
    expect(find.text(tr('Snap to wall ends')), findsOneWidget);
    expect(_checked(tester, find.text(tr('Snap to wall ends')).last), isTrue);
    expect(find.text(tr('Snap to the middle of a wall')), findsOneWidget);
    expect(_checked(tester, find.text(tr('Snap to the middle of a wall')).last), isTrue);
    expect(find.text(tr('Snap onto a wall')), findsOneWidget);
    expect(_checked(tester, find.text(tr('Snap onto a wall')).last), isTrue);
    expect(find.text(tr("Match the opposite wall's length")), findsOneWidget);
    expect(_checked(tester, find.text(tr("Match the opposite wall's length")).last), isTrue);
    expect(find.text(tr('Close the shape on its first point')), findsOneWidget);
    expect(_checked(tester, find.text(tr('Close the shape on its first point')).last), isTrue);
    // Every switch says what it does, in half a line: a snap he has to try in
    // order to understand is a snap he turns off.
    expect(find.text(tr('a point near a wall lands on the wall itself, not beside it')),
        findsOneWidget);
    expect(find.text(tr('the run closes into a room when it comes back to where it started')),
        findsOneWidget);
    // The whole app, not the page: a dialog lives in the overlay above it.
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/plan_snaps_dialog.png'));
  });

  testWidgets('the forty-five switch: a drag at 43 degrees is diagonal, and square without it', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final PlanCanvasState canvas = tester.state<PlanCanvasState>(find.byType(PlanCanvas));

    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();

    // A drag at 43 degrees on the glass: 60 px across, 56 px up. The snap that
    // caught the point is read while the finger is still down, because that is
    // when it exists: on the lift the wall is committed and the hit is gone.
    final Offset from = c.center + const Offset(-30, 60);
    final TestGesture g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 16));
    for (int i = 0; i < 4; i++) {
      await g.moveBy(const Offset(15, -14));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_p(tester).hit?.kind, SnapKind.diagonal,
        reason: 'a drag is a wall too: the snap that took the point is the diagonal');
    await g.up();
    await tester.pumpAndSettle();
    final Map<String, dynamic> first = wallRows(s.project).single;
    final double dx1 = ((first['x1'] as num) - (first['x0'] as num)).toDouble();
    final double dy1 = ((first['y1'] as num) - (first['y0'] as num)).toDouble();
    expect((dx1.abs() - dy1.abs()).abs(), lessThan(1e-6),
        reason: '43 degrees is nearer 45 than square, so the wall is a diagonal');

    // The switch off: the same drag is a square wall.
    await _snaps(tester);
    expect(_checked(tester, find.text(tr('Snap to forty-five degrees')).last), isTrue);
    await tester.tap(find.text(tr('Snap to forty-five degrees')));
    await tester.pumpAndSettle();
    expect(_checked(tester, find.text(tr('Snap to forty-five degrees')).last), isFalse);
    await _closeSnaps(tester);

    final Offset from2 = c.center + const Offset(-30, -60);
    await _drag(tester, from2, from2 + const Offset(60, -56));
    final Map<String, dynamic> second = wallRows(s.project).last;
    final double dx2 = ((second['x1'] as num) - (second['x0'] as num)).toDouble();
    final double dy2 = ((second['y1'] as num) - (second['y0'] as num)).toDouble();
    expect((dx2.abs() - dy2.abs()).abs(), greaterThan(1e-3),
        reason: 'with the switch off the drawing does not take the diagonal');
    expect(canvas.view.pxPerM, greaterThan(0));
  });

  testWidgets('the mark on the sheet says which snap caught the point', (WidgetTester tester) async {
    await _pump(tester);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    await tester.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await tester.pumpAndSettle();

    // A finger held mid-drag at forty-five: the sheet shows the point, the mark
    // that says what caught it, and the chip that says it in words.
    final TestGesture g = await tester.startGesture(c.center + const Offset(-40, 70));
    await tester.pump(const Duration(milliseconds: 16));
    for (int i = 0; i < 3; i++) {
      await g.moveBy(const Offset(18, -17));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_snap_mark.png'));
    await g.up();
    await tester.pumpAndSettle();
  });
}
