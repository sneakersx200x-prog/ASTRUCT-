@Tags(<String>['golden'])
library;

// The slab's deflection row, drawn at the width a phone gives it.
//
// The row's sentence is not in the engine: it is a dictionary key, and this
// image is the proof that the Arabic side comes out of the dictionary with its
// numbers in the right order and the clause and page under it. The fonts are
// loaded first - an Arabic render with no Arabic face is a picture of boxes,
// and a picture of boxes proves nothing.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_deflection_for_line.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/screens/results/verification_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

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

const LoadModel _loads = LoadModel(
  slabThicknessM: 0.14,
  concreteKnm3: 25,
  sdlKnm2: 3,
  liveKnm2: 6,
  deadFactor: 1.4,
  liveFactor: 1.6,
  wallKnm2: 0,
  wallHeightM: 0,
);

Project _project({double? sustained}) {
  final Project p = Project(name: 'shot');
  p.modules['slab'] = <String, dynamic>{
    'fcu': 30.0,
    'fy': 400.0,
    // The two duration factors, stated: the engine has no default for them.
    'zeta1': 2.0,
    'zeta2': 1.2,
    if (sustained != null) 'sustainedLiveFraction': sustained,
  };
  p.modules['cover'] = <String, dynamic>{'slab': 20.0};
  return p;
}

ElementCheck _row(Project project) {
  final BuildingModel model = BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    loads: _loads,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
  final SlabPanels panels = slabPanelsForModel(model);
  expect(panels.panels, isNotEmpty);
  final TwoWayDesign design = panels.panels.first.design;
  final Check check = slabClauseChecks(design, elementId: 'S1')
      .firstWhere((Check c) => c.id == 'deflection');
  return ElementCheck(
    elementId: 'S1',
    elementName: 'Slab S1',
    elementKey: 'Slab {0}',
    elementCode: 'S1',
    check: check,
  );
}

Widget _app(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SafeArea(
            // Align, not a bare Padding: a Container under a Padding stretches
            // to the body's height, and the picture then carries a card's worth
            // of row and a screen's worth of empty black under it.
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(padding: const EdgeInsets.all(12), child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

/// One span of a 250 x 600 beam on a 6 m span, carrying 18 kN/m dead and 8
/// kN/m live at service, with 1200 mm2 of bottom steel: the numbers a real
/// interior line has, so the row is a picture of a beam and not of a fixture.
ElementCheck _beamRow() {
  final BeamSpanDeflection span = beamSpanDeflection(
    spanIndex: 0,
    spanMm: 6000,
    cantilever: false,
    supportFactor: 1 / 185,
    supportBasis: 'one end continuous, 1/185 (structural analysis)',
    widthMm: 250,
    depthMm: 600,
    effectiveDepthMm: 550,
    asMm2: 1200,
    asDashMm2: 0,
    fcu: 30,
    fy: 400,
    deadKnm: 18,
    liveKnm: 8,
    sustainedLiveFraction: 0.3,
    zeta1: 2.0,
    zeta2: 1.2,
  );
  return ElementCheck(
    elementId: 'X1',
    elementName: 'beam X1',
    elementKey: 'Beam {0}',
    elementCode: 'X1',
    check: beamDeflectionCheck(spans: <BeamSpanDeflection>[span], elementId: 'X1'),
  );
}

/// The card and nothing else: the page is pumped wide and tall, the card is
/// measured, and the surface is then set to the card's own size so the picture
/// carries the row and no empty screen under it.
Future<void> _shoot(
  WidgetTester tester,
  Widget row,
  String golden, {
  bool openAssumptions = false,
}) async {
  await _fonts();
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = const Size(720, 1500);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(row));
  await tester.pumpAndSettle();
  if (openAssumptions) {
    await tester.tap(find.textContaining('الافتراضات'));
    await tester.pumpAndSettle();
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}

void main() {
  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);

  testWidgets('the beam deflection row at 360', (WidgetTester tester) async {
    await _shoot(
      tester,
      CheckTile(row: _beamRow()),
      'goldens/beam_deflection_row_ar_360.png',
    );
  });

  testWidgets('the deflection row at 360: computed, Arabic, clause and page', (
    WidgetTester tester,
  ) async {
    await _shoot(
      tester,
      CheckTile(row: _row(_project(sustained: 0.3))),
      'goldens/deflection_row_ar_360.png',
    );
  });

  testWidgets('the deflection row at 360: the assumptions opened', (
    WidgetTester tester,
  ) async {
    await _shoot(
      tester,
      CheckTile(row: _row(_project(sustained: 0.3))),
      'goldens/deflection_row_ar_360_assumptions.png',
      openAssumptions: true,
    );
  });

  testWidgets('the deflection row at 360: no sustained share, NOT COMPUTED', (
    WidgetTester tester,
  ) async {
    await _shoot(
      tester,
      CheckTile(row: _row(_project())),
      'goldens/deflection_row_ar_360_not_computed.png',
    );
  });
}
