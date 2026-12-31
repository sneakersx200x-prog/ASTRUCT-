// The 3D page: the project's own building, and the layers that read it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/tools/crack_width.dart'
    show ExposureSection;

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/footings_for_3d.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/painters/building_3d.dart';
import 'package:astruct/screens/model_3d_screen.dart';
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
    home: const Scaffold(body: Model3DScreen()),
  ),
);

/// A project with the geometry the model needs, and four walls on its plan: the
/// same rows the drawing page writes.
Project _project() => Project(
  name: '3D',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 3,
      'storeyHeights': <double>[3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'walls': <String, dynamic>{
      'rows': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'W1', 'x0': 0, 'y0': 0, 'x1': 15, 'y1': 0, 't': 250, 'h': 3100, 'level': 0},
        <String, dynamic>{'id': 'W2', 'x0': 0, 'y0': 12, 'x1': 15, 'y1': 12, 't': 250, 'h': 3100, 'level': 0},
      ],
    },
  },
);

void main() {
  setUpAll(_loadFonts);

  testWidgets('the page draws the project, and the walls are a layer he opens', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    Building3DPainter painter() {
      final CustomPaint paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate((Widget w) => w is CustomPaint && w.painter is Building3DPainter),
      );
      return paint.painter! as Building3DPainter;
    }

    // The walls he drew are in the model - which is the whole point of the
    // page: AppState.model passes none, so a screen on that model draws a frame
    // standing in nothing.
    final int withWalls = painter().boxes.length;
    expect(withWalls, greaterThan(0));

    // Walls closed is the default: the frame is what a structural view reads.
    expect(painter().boxes.any((B3Box b) => b.kind == 'wall'), isFalse);

    await tester.tap(find.text(tr('Walls')));
    await tester.pumpAndSettle();
    expect(
      painter().boxes.where((B3Box b) => b.kind == 'wall').length,
      2,
      reason: 'opening the layer shows the two walls the plan holds',
    );
    expect(painter().boxes.length, withWalls + 2);
  });

  testWidgets('a tap on the picture selects the element under it, and a second '
      'tap puts it down', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    final Finder paintFinder = find.byWidgetPredicate(
        (Widget w) => w is CustomPaint && w.painter is Building3DPainter);
    Building3DPainter painter() =>
        tester.widget<CustomPaint>(paintFinder).painter! as Building3DPainter;

    expect(painter().selectedKey, isNull, reason: 'the page opens on nothing');

    // The roof's top face: the one face in the picture nothing stands in front
    // of, so a tap on its centre is a tap on the plate and nothing else.
    final Size size = tester.getSize(paintFinder);
    final Offset origin = tester.getTopLeft(paintFinder);
    final B3Box roof = painter()
        .boxes
        .where((B3Box b) => b.kind == 'slab')
        .reduce((B3Box a, B3Box b) => a.z1 >= b.z1 ? a : b);
    final Offset roofCentre = painter().fitFor(size).at(
          (roof.x0 + roof.x1) / 2,
          (roof.y0 + roof.y1) / 2,
          roof.z1,
        );

    await tester.tapAt(origin + roofCentre);
    await tester.pumpAndSettle();
    expect(painter().selectedKey, isNotNull,
        reason: 'the tap landed on the roof and selected nothing');
    expect(painter().selectedKey, startsWith('slab:'));

    // The same tap again puts it down: a highlight the man cannot clear is a
    // highlight that is always there, and the next tap has nowhere to go.
    await tester.tapAt(origin + roofCentre);
    await tester.pumpAndSettle();
    expect(painter().selectedKey, isNull);

    // The margin is not the building: a tap on the page's corner selects nothing
    // rather than whatever is nearest.
    await tester.tapAt(origin + const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(painter().selectedKey, isNull);
  });

  testWidgets('a project with no geometry says so instead of drawing a default', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(Project(name: 'empty'));

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    expect(
      find.text(tr('the building needs its geometry before it can be drawn')),
      findsOneWidget,
    );
  });

  testWidgets('the page as he opens it, at phone size', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(Model3DScreen),
      matchesGoldenFile('goldens/model_3d_screen.png'),
    );
  }, tags: 'golden');

  testWidgets('the page in the light theme: the plates separate from the page too', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          home: const Scaffold(body: Model3DScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(Model3DScreen),
      matchesGoldenFile('goldens/model_3d_screen_light.png'),
    );
  }, tags: 'golden');

  testWidgets('no soil, no pads: the page says why instead of showing an empty '
      'picture', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    // Geometry and nothing else: no bearing pressure, so the footing design
    // refuses and no pad reaches the picture. The chip said "not computed" and
    // stopped, which tells a reader something is missing and not what.
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    // The first reason, in words, and a count of the rest: six joined
    // sentences under a picture is a wall, not a reason.
    // The headline: the clause before the first colon, plus the clause number.
    expect(find.textContaining('no stated ends'), findsWidgets,
        reason: 'the page shows the refusal, not an empty picture');
    expect(find.textContaining('cl 6-4-5-1'), findsWidgets,
        reason: 'the headline carries the clause number, which is the one thing '
            'that sends a reader to the page');
    expect(find.textContaining(' · +'), findsWidgets,
        reason: 'the reasons behind the first are counted, not printed');
  });

  testWidgets('the soil entered: the pads the design made stand under the '
      'columns, and the layer can be turned on', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);

    // The same building with the eight numbers the footings screen asks for. They
    // are the project's, so the 3D reads them: without them there is no design,
    // and with them the pads reach the model and the picture.
    final Project p = _project();
    for (final MapEntry<String, double> e in <String, double>{
      'qAllow': 200,
      'foundingDepth': 1.5,
      'cover': 50,
      'fcu': 30,
      'fy': 400,
      'serviceRatio': 1.4,
      'soilDensity': 18,
      'concreteDensity': 25,
    }.entries) {
      p.setValue('footings', e.key, e.value);
    }
    // The ends the columns stand on: the footing design runs the column design
    // inside itself, and a column with no stated ends has no base numbers for
    // it to take. This project states them, so there is a design to draw.
    p.setValue('model', 'columnEndCase', 1);
    // The column design also needs the building's loads, its grades and its
    // bracing answer, and this fixture carried none of the three: it designed
    // no column at all, so the pads it asserted on could never be there. The
    // eight footing numbers alone are not a building - the soil is read after
    // the columns are.
    for (final MapEntry<String, double> e in <String, double>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    }.entries) {
      p.setValue('loads', e.key, e.value);
    }
    p.setValue('slab', 'fcu', 30.0);
    p.setValue('slab', 'fy', 420.0);
    p.setValue('cover', 'slab', 25.0);
    // Braced in both directions, and the five conditions of cl 6-4-2 confirmed:
    // a stated direction without them has no H0/H table to read, so the column
    // design has no group and the footings have nothing to stand on.
    // And the exposure section, which the column's cover is read through:
    // without it there is no cover and the column design refuses before a pad
    // is sized.
    p.setValue('cover', kCrackSectionKey, ExposureSection.first.name);
    p.setValue('model', 'columnBraceX', 1);
    p.setValue('model', 'columnBraceY', 1);
    p.setValue('model', 'braceConditions', true);

    final BuildingModel base = modelFor3D(p)!;
    final PadsFor3D pads = footingsFor3D(base, p);
    // The soil is entered and the columns state their ends, so the design runs
    // and its pads reach the picture. Before the ends were passed through, the
    // same project drew nothing: the design inside the footing engine had no
    // rows for any column, and the layer was on over an empty picture.
    expect(pads.refusal, isNull);
    expect(pads.draws, isTrue,
        reason: 'refusal: ${pads.refusal} · whyNot: ${pads.whyNot} · '
            'skipped: ${pads.skipped.join(' / ')}');
    expect(pads.pads, isNotEmpty);
    expect(pads.unplaced, isEmpty);
    expect(pads.skipped, isEmpty);
    expect(pads.whyNot, isNull);
    expect(pads.summary, contains('pads on the picture'));
    expect(pads.summary, isNot(contains('no footing')));

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(p);

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    // A pad reached the model, so the chip is live and names the layer without
    // the "not computed" tail it carried while the layer had nothing to draw.
    final FilterChip chip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, tr('Footings')),
    );
    expect(chip.onSelected, isNotNull);
  });
}
