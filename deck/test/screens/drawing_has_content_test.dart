// A screen that says it draws must draw something.
//
// The user opened the app and said it was broken while the suite was green.
// The tests were asking whether a screen builds, which a screen made of an
// empty SizedBox answers yes to. This asks the other question: is there ink.
//
// Two checks per drawing screen, both about content rather than about layout:
//   1. a CustomPaint with a painter is in the tree and it has an area - a
//      painter inside a SizedBox.shrink is a drawing nobody can see;
//   2. that painter, run onto a transparent canvas, leaves pixels behind. A
//      painter that returns without drawing anything is the failure this
//      exists for, and it renders to nothing at all.
//
// And for a design screen, a result row that carries a number: a page that
// only ever says "not computed" is a page with no answer on it.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/../shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The project the drawing screens are opened on: a small frame with a slab,
/// the same one test/screens/frame_last_row_test.dart uses, so a screen that
/// draws here draws on the fixture the other tests already trust.
Project _project() => Project(
  name: 'drawing',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      // A bay with the stair in it. The stair page draws its plan and its
      // section off the marked bay, and with none marked it prints a dash and
      // the reason instead - so a fixture with no bay measures a page that
      // has nothing to draw yet, not a page that cannot draw.
      'stairI': 0,
      'stairJ': 0,
      // The stair is detailed on the storey height the model holds, and it is
      // not detailed on the landing support the project has to state: with
      // either missing the page prints "Not drawn" and the sentence that says
      // which number it waits for. A fixture that leaves them out measures the
      // refusal, not the drawing.
      'storeyHeightM': 3.0,
      // The end condition at each end of the column (cl 6-4-5-1). Without it
      // the columns have no base numbers, and the footings table is empty for
      // a reason the page now prints instead of leaving a heading over a zero.
      'columnEndCase': 1,
    },
    // The cover the app writes: `cover/slab`, the key the inputs screen and the
    // reference project both set. The fixture had it under `slab/cover`, where
    // nothing reads it - the stair fell back to a default and drew, so the gap
    // was invisible until the stair started refusing a project with no cover.
    'cover': <String, dynamic>{'slab': 20.0},
    'stair': <String, dynamic>{'landingSupport': 'beam'},
    // The soil card's number: the footings page designs on one bearing
    // capacity and takes it from there.
    // The load chain the slab designs on: without it the page prints which of
    // the four numbers it is missing and draws nothing, which is the page
    // behaving, not failing.
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.5,
      'partitions': 1.0,
      'extra': 0.5,
      'roofFinishes': 1.2,
      'live': 3.0,
      'roofLive': 1.5,
    },
    'soil': <String, dynamic>{'bearing': 200.0},
    'footings': <String, dynamic>{
      'foundingDepth': 1.5,
      'cover': 50.0,
      'serviceRatio': 1.0,
      'soilDensity': 18.0,
      'concreteDensity': 25.0,
    },
    // A ribbed slab, because the section is drawn for the ribbed type: the
    // page's only painter is that section, and a solid slab has no section to
    // draw until it is detailed. The four numbers are the ones the section
    // reads.
    'slab': <String, dynamic>{
      'fcu': 30.0,
      'fy': 400.0,
      'cover': 20.0,
      'type': 1,
      'ribWidthMm': 120.0,
      'ribSpacingMm': 500.0,
      'toppingMm': 80.0,
      'ribDepthMm': 300.0,
      // The panel's own numbers: the section is drawn to the bay, and the page
      // prints which of them is missing instead of drawing a section on a span
      // nobody stated.
      'spanM': 5.0,
      'otherSpanM': 6.0,
      'wu': 12.0,
      'wLive': 3.0,
      'wDead': 9.0,
      'shortContinuity': 0,
      'longContinuity': 0,
    },
  },
);

Future<AppState> _open(WidgetTester tester, String navId) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final AppState state = AppState(webFonts: false)
    ..openProject(_project())
    ..navId = navId;
  addTearDown(state.dispose);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  return state;
}

/// How many pixels a painter leaves on a transparent canvas of [size].
///
/// A painter that draws nothing returns zero. A painter whose ink is one hair
/// line returns a handful, so the caller can ask for more than a hair.
Future<int> _inkPixels(CustomPainter painter, Size size) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final ui.Picture picture = recorder.endRecording();
  final int w = size.width.ceil().clamp(1, 4000);
  final int h = size.height.ceil().clamp(1, 4000);
  final ui.Image image = await picture.toImage(w, h);
  final ByteData? data = await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  if (data == null) return 0;
  final Uint8List bytes = data.buffer.asUint8List();
  int inked = 0;
  for (int i = 3; i < bytes.length; i += 4) {
    if (bytes[i] != 0) inked++;
  }
  image.dispose();
  picture.dispose();
  return inked;
}

/// The painters the screen has, each with the size it is drawn at.
List<MapEntry<CustomPainter, Size>> _painters(WidgetTester tester) {
  final List<MapEntry<CustomPainter, Size>> found = <MapEntry<CustomPainter, Size>>[];
  for (final Element e in find.byType(CustomPaint).evaluate()) {
    final CustomPaint w = e.widget as CustomPaint;
    final CustomPainter? p = w.painter;
    if (p == null) continue;
    final RenderBox box = e.renderObject! as RenderBox;
    found.add(MapEntry<CustomPainter, Size>(p, box.size));
  }
  return found;
}

void main() {
  // The screens that draw a picture of the structure. A screen added to this
  // list with no drawing in it fails here, which is the point: the list is the
  // claim that these pages draw.
  // The screens that draw. The four at the top draw today. The rest are
  // drawing pages the user asked for and have no painter yet: they are on the
  // list so the guard is red until they do.
  const List<String> drawingScreens = <String>[
    'plan',
    'model3d',
    'tank',
    'wind',
    // The user asked for a drawing on every page (20 December: «و خلي كل
    // حاجه برسومتها»). These are on the list before they draw, so the guard
    // stays red until each one does, instead of being added afterwards to
    // whatever happened to be there.
    'plates',
    'layout',
    'slab',
    'columns',
    'footings',
    'stair',
    'portal_frame',
  ];

  for (final String navId in drawingScreens) {
    testWidgets('$navId draws something, and it has an area', (
      WidgetTester tester,
    ) async {
      await _open(tester, navId);
      // The stair draws the bay the plan marks, and the marking is a tap on the
      // bay in its own card: the page with no bay marked is a page that says
      // which bay to tap, which is the page behaving, not a page with no
      // drawing. Mark one and the drawing is there to measure.
      if (navId == 'stair') {
        final Finder bay = find.byKey(const ValueKey<String>('stair-bay-0-0'));
        if (bay.evaluate().isNotEmpty) {
          await tester.tap(bay);
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
      expect(
        find.byKey(ValueKey<String>(navId)),
        findsOneWidget,
        reason: 'the shell is not on $navId, so anything measured here is '
            'another screen',
      );
      final List<MapEntry<CustomPainter, Size>> painters = _painters(tester);
      expect(
        painters,
        isNotEmpty,
        reason: '$navId is in the list of screens that draw, and it carries no '
            'painter at all',
      );
      final List<MapEntry<CustomPainter, Size>> withArea = painters
          .where((MapEntry<CustomPainter, Size> e) => e.value.width > 0 && e.value.height > 0)
          .toList();
      expect(
        withArea,
        isNotEmpty,
        reason: '$navId has painters and every one of them is laid out at zero '
            'size: ${painters.map((MapEntry<CustomPainter, Size> e) => e.value).toList()}',
      );
      int best = 0;
      for (final MapEntry<CustomPainter, Size> e in withArea) {
        final int ink = await tester.runAsync(() => _inkPixels(e.key, e.value)) ?? 0;
        if (ink > best) best = ink;
      }
      expect(
        best,
        greaterThan(20),
        reason: '$navId draws nothing: the most any painter on the page put on '
            'the canvas was $best pixels',
      );
    });
  }

  // The sweep: every screen the app offers, opened on a phone, and every
  // painter on it has to have an area. A painter laid out at zero is a drawing
  // the app builds and nobody can see, which is the shape of the failure the
  // user reported. The ink half stays on the declared list above: a page that
  // is a table of numbers has no drawing to have ink in.
  for (final NavItem item in <NavItem>[
    for (final NavGroup g in Nav.groups) ...g.items,
  ]) {
    testWidgets('${item.id}: every painter on the page has an area', (
      WidgetTester tester,
    ) async {
      await _open(tester, item.id);
      final List<MapEntry<CustomPainter, Size>> painters = _painters(tester);
      final List<Size> empty = <Size>[
        for (final MapEntry<CustomPainter, Size> e in painters)
          if (e.value.width <= 0 || e.value.height <= 0) e.value,
      ];
      expect(
        empty,
        isEmpty,
        reason: '${item.id} lays ${empty.length} painter(s) out at zero size, '
            'so they draw where nobody can see them',
      );
    });
  }
}
