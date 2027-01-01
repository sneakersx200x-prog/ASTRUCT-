// The columns screen, held to the engine: the page builds its own config from
// the open project, the engine designs, and the section the engine chose is the
// section on the page. A screen that opens and shows a table it did not compute
// is the defect this test exists to catch.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: ColumnsScreen()),
      ),
    );

/// The sheet's own building, at the inputs the columns need: 15 × 12 m, three
/// bays each way, five floors, C30/400.
Project _project({double ke = 1.0}) => Project(
      name: 'b501q',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4, 4],
          'floors': 5.0,
          'storeyHeights': <double>[3.5, 3, 3, 3, 3],
          'columnSideM': 0.5,
          // The page designs nothing until the end case and the bracing are
          // answered: the bracing became a question of its own, and a fixture
          // that leaves it unstated now measures a page with no groups on it.
          'columnEndCase': 1,
          'columnBraceX': 1,
          'columnBraceY': 1,
          'braceConditions': true,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'loads': <String, dynamic>{
          'gConc': 25.0,
          'finishes': 1.995,
          'plaster': 0.4,
          'partitions': 1.0,
          'extra': 0.0,
          'roofFinishes': 2.0,
          'live': 2.0,
          'roofLive': 2.0,
        },
        'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
        // The exposure section is a required input now: the column's cover is
        // read through Table 4-13, and a project that has not answered it has
        // no cover and no design. The page then prints the refusal and no card,
        // which is the design working on a project that never answered - so the
        // fixture answers, and the cards it draws are the ones under test.
        'cover': <String, dynamic>{'crackSection': 'first'},
        'column': <String, dynamic>{'ke': ke},
      },
    );

/// The config the screen builds, from the same model, so the test can name the
/// number it expects to see.
ColumnsConfig _config(BuildingModel model) {
  // The model carries the deepest beam in millimetres; the config wants
  // millimetres. This multiplied by 1000, so the expected design was made with a
  // 450-metre beam: a clear height below zero, and sections the page never had.
  final double deepest = model.beamDepthPerLine.isEmpty
      ? 0
      : model.beamDepthPerLine.values
          .reduce((double a, double b) => a > b ? a : b);
  return ColumnsConfig(
    brace: BraceState.unbraced,
    fcu: 30,
    fy: 400,
    keManual: 1.0,
    coverMm: 25,
    nFloors: model.floors,
    hGroundM: model.storeyHeights!.first,
    hTypicalM: model.storeyHeights![1],
    beamMaxDepthMm: deepest,
  );
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the section the engine designs is the section on the page',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    // The page designs with the project's own lateral cases, so the test reads
    // the expected design the same way: what this asks is whether the page
    // prints what the engine designed, and a section pinned here would answer a
    // different question.
    // The page designs on the settled frame now, and the settled design is a
    // fixed point of a loop: two configs that agree on one pass can land on
    // different fixed points. So the expectation is the design the page's own
    // door hands back for this config - the same call the page makes - and what
    // is asserted is that the page prints it, not that a second copy of the
    // loop agrees with the first.
    final ColumnsDesign? fromDoor = s.columnsDesignFor(_config(model));
    expect(fromDoor, isNotNull,
        reason: 'the app must hand back a design for this building');
    final ColumnsDesign expected = fromDoor!;
    expect(expected.groups, isNotEmpty,
        reason: 'the engine must design this building; an empty table proves nothing');

    // The page is a lazy ListView: a row below the fold is not built, so a
    // finder that never scrolled reports it as missing. The page is walked to
    // its end, collecting the words it printed on the way, and the engine's
    // sections are then asked for in that collection. Scrolling per section
    // does not work: the same section is printed by several groups, and a
    // finder for it is not unique.
    // The page's own scrollable, not the first one in the tree: the mode
    // buttons and the cards bring their own, and a drag aimed at one of those
    // moves nothing - the page never scrolled, so the cards under the fold were
    // never built and the test called the page silent.
    final Finder list = find.byType(ListView).first;
    final Set<String> printed = <String>{};
    // The codes the drawings themselves carry, gathered while the page is
    // walked: a section off the viewport is disposed, so its painter is read
    // here and not after the scroll.
    final Set<String> drawnCodes = <String>{};
    void collect() {
      for (final Element e in find.byType(Text).evaluate()) {
        final String? d = (e.widget as Text).data;
        if (d != null) printed.add(d);
      }
      for (final Element e in find
          .byWidgetPredicate(
            (Widget w) => w is CustomPaint && w.painter is ColumnSectionPainter,
          )
          .evaluate()) {
        final ColumnSectionPainter p =
            (e.widget as CustomPaint).painter! as ColumnSectionPainter;
        if (p.code != null) drawnCodes.add(p.code!);
      }
    }

    collect();
    // To the end of the page, by the scroll position and not by drags. A drag
    // is a gesture, and the section drawings take gestures of their own (a bar
    // is picked by a finger on it): over a card the drag went to the drawing
    // and the page stood still, so the walk stopped fourteen groups short and
    // the last cards read as pages that print nothing.
    final ScrollableState sc = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)).first,
    );
    double at = 0;
    for (int i = 0; i < 400; i++) {
      collect();
      final double max = sc.position.maxScrollExtent;
      if (at >= max) break;
      at = at + 300 > max ? max : at + 300;
      sc.position.jumpTo(at);
      await tester.pump();
    }
    collect();
    final String page = printed.join('\n');
    for (final ColumnGroupResult g in expected.groups) {
      final String section =
          '${g.bMm.toStringAsFixed(0)}×${g.hMm.toStringAsFixed(0)}';
      // The card carries the group's code in its own title, and under it the
      // section the engine designed. A card that prints a section without the
      // code it belongs to is a number with no owner: nine identical sections
      // on one page, and no way to say which column the failing one is.
      expect(
        page.contains(g.code),
        isTrue,
        reason: 'the page has no card naming column ${g.code}',
      );
      // The drawing carries the code itself, not a label floating over it: a
      // section cropped out of the page - a screenshot of the picture alone -
      // says which column it is. A group the page refused to draw has no
      // painter, and there the sentence above it carries the code.
      if (g.bMm > 0 && g.hMm > 0 && g.barCount > 0 && !g.sectionTooSmall) {
        expect(
          drawnCodes.contains(g.code),
          isTrue,
          reason: 'the drawing of column ${g.code} does not carry its code',
        );
      }
      expect(
        page.contains(section),
        isTrue,
        reason: 'column ${g.code} is ${section} mm in the engine and the page '
            'does not print it',
      );
    }
  });

  testWidgets('a stated factor under the table is designed on and marked',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project(ke: 1.0));
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    final ColumnsConfig config = _config(model);
    // The mark is the key and its numbers, kept apart, so the page prints it in
    // the page's language. The screen test asserts the data the card renders
    // from: the card itself sits inside a list that builds only what is visible,
    // and a text finder here measures the scroll position, not the mark.
    expect(config.keMarkTemplate, isNotNull,
        reason: 'ke = 1.00 unbraced is under table 6-2');
    expect(config.keMarkArgs, hasLength(3));
    expect(config.keMarkArgs!.first, '1.00');
    expect(config.keMarkArgs!.last, '1.20',
        reason: 'the mark names the lowest cell it is compared with');
  });

  testWidgets('the section the page draws carries the ties and where its '
      'numbers came from', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();
    final BuildingModel model = s.model!;
    final ColumnsDesign expected = modelColumnDesign(
      model, lateralCasesOf(s.project!).cases, _config(model));
    final Map<String, ColumnGroupResult> byCode = <String, ColumnGroupResult>{
      for (final ColumnGroupResult g in expected.groups) g.code: g,
    };

    // Every section the page draws, gathered while it is walked: a card off
    // the viewport is disposed, and its painter with it.
    final List<ColumnSectionPainter> drawn = <ColumnSectionPainter>[];
    void collect() {
      for (final Element e in find
          .byWidgetPredicate(
            (Widget w) => w is CustomPaint && w.painter is ColumnSectionPainter,
          )
          .evaluate()) {
        drawn.add((e.widget as CustomPaint).painter! as ColumnSectionPainter);
      }
    }

    final Finder list = find.byType(ListView).first;
    final ScrollableState sc = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)).first,
    );
    double at = 0;
    for (int i = 0; i < 400; i++) {
      collect();
      final double max = sc.position.maxScrollExtent;
      if (at >= max) break;
      at = at + 300 > max ? max : at + 300;
      sc.position.jumpTo(at);
      await tester.pump();
    }
    collect();

    expect(drawn, isNotEmpty, reason: 'the page draws a section');
    // The drawing says where its numbers came from, on every card: a section
    // that prints 450 and 25 without saying who chose them is a drawing the
    // reader has to take on trust.
    final List<String> silent = <String>[
      for (final ColumnSectionPainter p in drawn)
        if (p.sourceNote == null || p.sourceNote!.trim().isEmpty) '${p.bMm}x${p.hMm}',
    ];
    expect(silent, isEmpty,
        reason: 'a section drawing does not say where its numbers came from: '
            '${silent.join(', ')}');

    // And the ties: the call on the drawing is the design's own spacings, not
    // a bar count with the spacing left to the site.
    final List<String> loose = <String>[
      for (final ColumnSectionPainter p in drawn)
        if (p.tieEndMm == null && p.tieMidMm == null) '${p.bMm}x${p.hMm}',
    ];
    expect(loose, isEmpty,
        reason: 'a section drawing carries no tie spacing: ${loose.join(', ')}');
    expect(byCode, isNotEmpty);
  });

  // ── the alpha field: written while he types, and never half-typed ──────────
  //
  // The field was written on the done key and on losing focus, and on nothing
  // else. The reason was right - a `1` on the way to `1.5` is not the joint's
  // ratio - but the cure left the page showing a design of the number before
  // the one in the box. It now waits a third of a second after the last
  // keystroke, the way the plan editor does: the number is the project's while
  // he types, and the half-typed one still never lands.
  testWidgets('the alpha reaches the project after the last keystroke, and not '
      'on the way there', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Project p = _project();
    final AppState s = AppState(isAr: false, webFonts: false)..openProject(p);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();

    final Finder field = find.byKey(const ValueKey<String>('alpha-alphaBottom'));
    expect(field, findsOneWidget);

    await tester.enterText(field, '1');
    await tester.pump(const Duration(milliseconds: 100));
    expect(p.maybeNumber('column', 'alphaBottom'), isNull,
        reason: 'a half-typed 1 is not the joint\'s ratio');

    await tester.enterText(field, '1.5');
    await tester.pump(const Duration(milliseconds: 100));
    expect(p.maybeNumber('column', 'alphaBottom'), isNull,
        reason: 'the wait starts again at every keystroke');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(p.maybeNumber('column', 'alphaBottom'), 1.5,
        reason: 'a third of a second after the last keystroke the number is the '
            'project\'s, with no button pressed');
  });

  testWidgets('the done key writes at once, without waiting', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Project p = _project();
    final AppState s = AppState(isAr: false, webFonts: false)..openProject(p);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(const ValueKey<String>('alpha-alphaBottom')), '0.8');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(p.maybeNumber('column', 'alphaBottom'), 0.8);
  });
}
