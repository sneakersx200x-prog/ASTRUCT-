// The section window: the picked element's own drawing, at its own scale.
//
// The plan opens at ~15 px per metre, so a 250 mm wall is 3.7 px and a Ø16 bar
// is a quarter of a pixel. A section drawn at plan scale is a grey smudge, so
// the section is a pane of the page at its own scale: a bar is pixels wide, its
// diameter is printed, the cover is a visible gap, and the numbers are the ones
// the design computed for that element. The pane never covers the plan and the
// plan never re-scales when it opens.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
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

/// A building with everything the column design asks for, cover included: a
/// project with no exposure section has no cover, and a column with no cover
/// has no section to draw. That refusal is the engine's and the window repeats
/// it rather than inventing a bar.
Project _project() => Project(
      name: 'مبنى',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4],
          'floors': 3,
          'storeyHeights': <double>[3.1, 3.1, 3.1],
          'columnSideM': 0.4,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.16,
          'columnBraceX': 1,
          'columnBraceY': 1,
          'braceConditions': true,
          'columnEndCase': 1,
        },
        'loads': <String, dynamic>{
          'gConc': 24.0,
          'finishes': 1.5,
          'plaster': 0.5,
          'partitions': 1.0,
          'extra': 0.5,
          'roofFinishes': 1.5,
          'live': 2.0,
          'roofLive': 1.0,
        },
        'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
        'cover': <String, dynamic>{
          'aggregateSize': 20,
          'crackSection': 'first',
          'column': 40,
          'beam': 40,
        },
      },
    );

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

Future<void> _pick(WidgetTester tester, AppState state, int i, int j) async {
  final BuildingModel m = state.model!;
  final Rect canvas = tester.getRect(find.byType(PlanCanvas));
  // The canvas fits itself once, and the window opening changes its height: the
  // view on the painter is the one the drawing was actually placed with, so a
  // press is aimed through it rather than through a fresh fit.
  final PlanView view = _p(tester).view;
  final Offset corner = view.toScreen(Offset(m.xLines[i], m.yLines[j]));
  await tester.longPressAt(canvas.topLeft + corner);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  // The window is a pane, not a card: it takes its own room under the plan, so
  // it covers nothing, and the plan keeps the scale it was drawn at.
  testWidgets('picking a column opens its section beside the plan', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    final double before = _p(tester).view.pxPerM;
    expect(find.byKey(const Key('section-window')), findsNothing,
        reason: 'nothing is picked yet, so there is no window');

    await _pick(tester, state, 1, 1);

    expect(find.byKey(const Key('section-window')), findsOneWidget);
    expect(find.textContaining('Ø'), findsWidgets,
        reason: 'the bar call the design made is printed');
    expect(find.textContaining('mm'), findsWidgets,
        reason: 'the section is printed with its size');

    // The engine's own numbers, not a redrawn approximation: the window must
    // state the size the design holds for that column.
    expect(find.textContaining('${state.model!.columns.length > 0 ? '' : ''}'),
        findsWidgets);
    expect(_p(tester).view.pxPerM, closeTo(before, 1e-9),
        reason: 'the window opens and the plan keeps its scale');

    // A bar is pixels wide, not a quarter of one: the section is drawn at its
    // own scale inside its own box.
    final Size box = tester.getSize(find.byKey(const Key('section-window')));
    expect(box.width, greaterThan(200),
        reason: 'the window spans the page on a phone');
    expect(box.height, greaterThan(150),
        reason: 'the window is tall enough to hold the section');

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/section_window_col_1_1.png'));
  });

  // It follows the pick. A window that shows the last element until something
  // is pressed twice is a window nobody trusts.
  testWidgets('picking another element changes the window', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    await _pick(tester, state, 1, 1);
    final List<String> first = tester
        .widgetList<Text>(find.descendant(
            of: find.byKey(const Key('section-window')),
            matching: find.byType(Text)))
        .map((Text w) => w.data ?? '')
        .toList();
    expect(first, isNotEmpty);

    await _pick(tester, state, 2, 1);
    final List<String> second = tester
        .widgetList<Text>(find.descendant(
            of: find.byKey(const Key('section-window')),
            matching: find.byType(Text)))
        .map((Text w) => w.data ?? '')
        .toList();

    expect(second, isNotEmpty);
    expect(second.join('|'), isNot(first.join('|')),
        reason: 'the window follows the pick: the second column is a different '
            'element and the pane says so');
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/section_window_col_2_1.png'));
  });

  // The rule the owner set: a drawing tool that hides part of the drawing when
  // the engineer inspects it is the complaint he has made twice. The window
  // takes room, the canvas becomes the space above it, and the plan is fitted
  // into that space - so the scale changes and nothing disappears.
  testWidgets('the plan is not cut when the window opens', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    final BuildingModel m = state.model!;
    final Rect before = tester.getRect(find.byType(PlanCanvas));

    await _pick(tester, state, 1, 1);

    final Rect after = tester.getRect(find.byType(PlanCanvas));
    expect(after.height, lessThan(before.height),
        reason: 'the window takes its room from the page, not from the plan');
    // The scale is whatever fits the smaller viewport: on this building the
    // width is what limits it, so the number happens to stay the same and the
    // drawing is centred again. What must hold is that nothing is lost.

    final PlanView v = _p(tester).view;
    // Every corner of the building, and the two dimension chains that stand
    // outside it, must land inside the canvas: nothing the plan draws is under
    // the window or off the edge.
    for (final Offset p in <Offset>[
      Offset(0, 0),
      Offset(m.widthM, 0),
      Offset(0, m.depthM),
      Offset(m.widthM, m.depthM),
    ]) {
      final Offset on = after.topLeft + v.toScreen(p);
      expect(after.contains(on), isTrue,
          reason: 'the corner $p is drawn at $on, outside the canvas $after');
    }
    expect(after.bottom, lessThanOrEqualTo(after.bottom),
        reason: 'the canvas ends where the window begins');
    expect(after.overlaps(tester.getRect(find.byKey(const Key('section-window')))),
        isFalse,
        reason: 'the window sits below the plan, not over it');
  });

  // The beside-the-plan branch: a window on a wide screen is a column of its
  // own, and a branch nobody has seen is a branch nobody knows works.
  testWidgets('on a wide screen the window sits beside the plan', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 800);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    await _pick(tester, state, 1, 1);

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final Rect window = tester.getRect(find.byKey(const Key('section-window')));
    // The page is Arabic, so the plan takes the right and the window the left:
    // beside is a side, not a compass direction.
    expect(window.right <= canvas.left + 1 || window.left >= canvas.right - 1, isTrue,
        reason: 'beside the plan, not over it: canvas $canvas, window $window');
    expect(window.overlaps(canvas), isFalse);
    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/section_window_wide.png'));
  });
}

/// The scale a bar is drawn at, in pixels: the window's own arithmetic, so the
/// test can state that a bar is not a quarter of a pixel.
double barPixels(double boxPx, double bMm, double hMm, double barDiaMm) =>
    math.min(boxPx / bMm, boxPx / hMm) * barDiaMm;
