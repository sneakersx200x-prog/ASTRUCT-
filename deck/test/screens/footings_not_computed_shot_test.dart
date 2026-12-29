// The footings page in its two states, each with the picture that shows it.
//
// The designed state: the project has its soil and its grades, the two densities
// open on the engine's declared defaults, and the page prints its footings. The
// rows name what the two equilibrium checks are short of - the horizontal load
// with 8-7-3-2-3 and 8-7-3-2-4, and the overturning moment.
//
// The not-computed state: a density the engineer has cleared says "not known",
// and the page designs nothing and says which input it is waiting for. The
// default fills the field, so this state cannot be reached by leaving the
// project empty - it is reached by saying so, which is the point.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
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

/// Two storeys in the model and two in the seismic table: one building, so the
/// set is not refused for the storey count before it prints anything.
const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.0, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.0, deadKN: 3900, liveKN: 900, elasticDriftM: 0.007),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

Project _project() => Project(
  name: 'footings page',
  modules: <String, Map<String, dynamic>>{
    // The bearing capacity lives on the soil card (Inputs!C90); this page
    // reads it and has no field of its own for it.
    'soil': <String, dynamic>{'bearing': 250},
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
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
    'slab': <String, dynamic>{'fcu': 30, 'fy': 400},
    kSeismicModule: <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_seismic),
    },
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('the page designs its footings, and the rows say what is missing',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The engineer's own numbers, the two densities included: the engine holds
    // no default for them, so a page that does not state them has no design -
    // and this is the picture of the state where he has.
    const Map<String, String> typed = <String, String>{
      'foundingDepth': '1.5',
      'cover': '75',
      'fcu': '30',
      'fy': '400',
      'serviceRatio': '1.4',
      'soilDensity': '18',
      'concreteDensity': '25',
    };
    for (final MapEntry<String, String> e in typed.entries) {
      await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
      await tester.pumpAndSettle();
    }

    // The page names the clauses that decide the horizontal load and the two
    // checks, whether it computed them or is waiting for the load: 8-7-3-2-4 is
    // the torsional amplification both sentences carry, and 8-8-2-4 is the
    // check itself.
    expect(find.textContaining('8-7-3-2-4'), findsWidgets,
        reason: 'the page must name the clause that decides the horizontal load');
    expect(find.textContaining('8-8-2-4'), findsWidgets);

    await expectLater(
      find.byType(FootingsScreen),
      // The numbers in this picture moved when the arithmetic under them was
      // corrected, and the layout did not. Before: 243 0.99 247 4.50x4.50 with
      // moments 242667 and 506045. After: 225 1.37 343 4.60x4.60 with moments
      // 225289 and 456234. Cause: E_v from the construction type (Table 8-4) and
      // the dead part of a line load being a fraction of the area load rather
      // than of a span. The picture is regenerated for that reason, not for a
      // shape change.
      matchesGoldenFile('goldens/footings_designed_ar.png'),
    );
    clearLanguageOverride();
  });

  testWidgets('a density said to be unknown designs nothing, and names it',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    const Map<String, String> typed = <String, String>{
      'foundingDepth': '1.5',
      'cover': '75',
      'fcu': '30',
      'fy': '400',
      'serviceRatio': '1.4',
    };
    for (final MapEntry<String, String> e in typed.entries) {
      await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
      await tester.pumpAndSettle();
    }
    // The engineer clears the density: the field is empty, the engine is told
    // null, and the page says what it is waiting for instead of designing on
    // the app's default. A project that never opens the page is a different
    // case: there the default stands, and that is the picture above.
    for (final String key in <String>['soilDensity', 'concreteDensity']) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), '');
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('كثافة'), findsWidgets,
        reason: 'the page must name the density it is waiting for');

    await expectLater(
      find.byType(FootingsScreen),
      matchesGoldenFile('goldens/footings_not_computed_ar.png'),
    );
    clearLanguageOverride();
  });
}
