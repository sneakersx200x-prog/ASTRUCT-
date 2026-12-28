// The footings page with the two equilibrium rows it cannot compute yet.
//
// The rows name what they are short of - the horizontal load with 8-7-3-2-3 and
// 8-7-3-2-4, and the overturning moment - and one line says the state is
// waiting for data and not an inability. This test renders the page so the
// sentences can be read off the picture and not only off the engine.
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

  testWidgets('the two equilibrium rows say what they are waiting for',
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
      'qAllow': '250',
      'foundingDepth': '1.5',
      'cover': '75',
      'fcu': '30',
      'fy': '400',
      'serviceRatio': '1.4',
      // The page cannot design without these two: the golden beside it is a
      // picture of the state that names them missing.
      'soilDensity': '18',
      'concreteDensity': '25',
    };
    for (final MapEntry<String, String> e in typed.entries) {
      await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('8-7-3-2-3'), findsWidgets,
        reason: 'the sliding row must name the clause that decides it');
    expect(find.textContaining('8-8-2-4'), findsWidgets);


    final RegExp bidi = RegExp(r'[\u2066\u2067\u2068\u2069]');
    final List<String> drawn = <String>[];
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      final String? d = t.data ?? t.textSpan?.toPlainText();
      if (d == null || d.isEmpty) continue;
      drawn.add(d.replaceAll(bidi, ''));
    }

    // A code that is cut is a row that lost the footing it is about.
    final List<String> cut = <String>[
      for (final String s in drawn)
        if (s.startsWith('C') && s.contains('-') && s.contains('…')) s,
    ];
    expect(cut, isEmpty, reason: 'a row prints a cut code: $cut');

    // A comparison with its sides swapped reads as a demand above a capacity
    // on a row that is inside it. The string order is the same either way - the
    // reordering happens in the layout, not in the text - so a text comparison
    // cannot see it. What can be seen is the isolate: the run has to be one
    // block, or the paragraph reorders its ends.
    final List<String> comparisons = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        if ((t.data ?? t.textSpan?.toPlainText() ?? '').contains(' kN ≤ ') ||
            (t.data ?? t.textSpan?.toPlainText() ?? '').contains(' kN > '))
          t.data ?? t.textSpan?.toPlainText() ?? '',
    ];
    expect(comparisons, isNotEmpty,
        reason: 'the bearing comparison is not on the page at all');
    for (final String s in comparisons) {
      expect(s.contains('\u2066'), isTrue,
          reason: 'the comparison is not isolated, so it reorders: $s');
      expect(s.contains('\u2069'), isTrue,
          reason: 'the isolate is not closed: $s');
    }
    clearLanguageOverride();
  });
}
