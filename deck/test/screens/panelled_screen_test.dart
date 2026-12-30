// The crossed-beams page, on the real screen.
//
// The engine was tested by calling `panelledBeamFor` directly, which proves the
// arithmetic and says nothing about whether a reader can reach it. This test
// opens the page, enters the panel, and reads the numbers off the widgets: a
// screen that stopped calling the engine, or a key the engine stopped printing,
// fails here.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/panelled_beams.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/panelled/panelled_screen.dart';
import 'package:astruct/widgets/beam_section_drawing.dart';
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

Widget _host(Widget child, AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(_fonts);

  testWidgets('the page designs the beam the engine designs, on the screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final AppState state = AppState(webFonts: false);
    // The nominal maximum aggregate is the project's, and cl. 7-3-3-1 sets the
    // clear spacing from it: the page lays no bars out without one, so the
    // fixture states it the way a project would.
    state.openProject(
      Project(
        name: 'panelled',
        modules: <String, Map<String, dynamic>>{
          'panelled': <String, dynamic>{'aggregate': 20},
        },
      ),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(_host(const PanelledScreen(), state));
    await tester.pump(const Duration(milliseconds: 300));

    // The same inputs the page starts from, through the engine: the screen's
    // numbers are checked against the engine's, not against a copy of them.
    final PanelledShares shares = panelledShares(longSpanM: 6, shortSpanM: 5)!;
    // The load is not typed any more: the page computes the panel's average
    // from the slab, the beams and the build-up, and designs with it.
    final ({
      double slabKnm2,
      double beamKN,
      double areaM2,
      double averageKnm2,
      String basis,
    })
    average =
        panelledAverageLoad(
          shortSpanM: 5,
          longSpanM: 6,
          slabThicknessMm: 140,
          coveringKnm2: 1.5,
          liveKnm2: 2.0,
          beamWidthMm: 250,
          beamDepthMm: 600,
          totalBeamLengthM: 45,
        )!;
    final ({
      double tsLowMm,
      double tsHighMm,
      double wsKnm2,
      double dShortMm,
      double dLongMm,
      String basis,
    })
    slab =
        panelledSlabFor(
          shortSpanM: 5,
          slabThicknessMm: 140,
          coveringKnm2: 1.5,
          liveKnm2: 2.0,
        )!;
    final PanelledBeamDesign design = panelledBeamFor(
<<<<<<< HEAD
      nominalMaxAggMm: 20,
      wAverageKnm2: 12,
=======
      wAverageKnm2: average.averageKnm2,
>>>>>>> d0b50ca2 (panelled: the slab is computed on the page and the module reaches the sheet)
      share: shares.alpha,
      spacingM: 6,
      spanM: 5,
      otherSpacingM: 6,
      slabThicknessMm: 140,
      beamWidthMm: 250,
      beamDepthMm: 600,
      coverMm: 25,
      barMm: 16,
      fcu: 30,
      fy: 420,
    )!;

    expect(find.text('Crossed beams'), findsWidgets);
    // The slab the module carries: its thickness range, its depth both ways
    // and the steel, all from the engine and all on the page.
    expect(find.textContaining(average.averageKnm2.toStringAsFixed(2)), findsWidgets);
    expect(find.textContaining(slab.tsLowMm.toStringAsFixed(0)), findsWidgets);
    expect(find.textContaining(slab.dShortMm.toStringAsFixed(0)), findsWidgets);
    expect(find.textContaining(panelledSlabSteelMm2PerM.toStringAsFixed(0)), findsWidgets);
    // The effective depth is a number with its arithmetic beside it, not a
    // comment in a test.
    expect(find.textContaining('d = 600 - 25 - 8'), findsWidgets);
    expect(
      find.textContaining(design.effectiveDepthMm.toStringAsFixed(0)),
      findsWidgets,
    );
    expect(find.textContaining(design.designMomentKNm.toStringAsFixed(2)), findsWidgets);
    expect(find.textContaining(design.asMm2.toStringAsFixed(0)), findsWidgets);
    expect(find.textContaining(design.effectiveDepthMm.toStringAsFixed(0)), findsWidgets);
    // The verdict is a word on the sheet, not a colour: the legs row says
    // REVIEW because four bars over two legs is a detailing decision, and the
    // shear row says the section takes it.
    expect(find.text('REVIEW'), findsWidgets);
    expect(find.text('PASS'), findsWidgets);
    expect(find.textContaining('more bars than legs'), findsWidgets);
    // The page draws the section it designed: a module whose numbers print and
    // whose picture is missing leaves half the sheet empty.
    expect(find.byType(BeamSectionDrawing), findsOneWidget);
    expect(find.text('The drawing'), findsWidgets);
    final Size drawn = tester.getSize(find.byType(BeamSectionDrawing));
    // A drawing squeezed to a thumbnail is not a drawing: the section and its
    // numbers have to be readable at the size the page gives it.
    debugPrint('drawing on the page: ${drawn.width} x ${drawn.height} points');
    expect(drawn.width, greaterThanOrEqualTo(150));
    expect(drawn.height, greaterThanOrEqualTo(250));
    await expectLater(
      find.byType(PanelledScreen),
      matchesGoldenFile('goldens/panelled_screen_en.png'),
    );
    // The effective depth is measured to the steel, not to the bar's surface,
    // and it shrinks again when the bars need a second layer: the engine's
    // arithmetic is what the page prints, and this holds the two together.
    expect(design.effectiveDepthMm, lessThan(600 - 25 - 8));
    expect(design.effectiveDepthMm, greaterThan(600 - 25 - 8 - 16 - 26));
  });
}
