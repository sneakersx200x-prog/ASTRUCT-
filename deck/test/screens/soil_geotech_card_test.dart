// The geotech card, held to `geotech_engine`: the recommendation on the card is
// the engine's own call on the stored boreholes, and every case the engine
// refuses is printed as its own sentence rather than as an empty result.
//
// The number on the page is compared with a second call to the engine made in
// the test, not with a number typed here. A test that carries its own expected
// value passes on the day the engine changes and the page does not.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs/soil_geotech_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

const String _holes =
    '{"holes":[{"id":"BH1","gwt":3.0,"layers":['
    '{"from":0,"to":2,"kind":1,"spt":12,"gamma":18},'
    '{"from":2,"to":9,"kind":3,"cu":60,"gamma":17}]}]}';

Widget _host(AppState s, Project? p) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: SingleChildScrollView(
        child: SoilGeotechCard(project: p, save: (_) async => SaveResult.saved(DateTime(2026, 12, 28))),
      ),
    ),
  ),
);

Project _project({String? boreholes, double founding = 1.5}) => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'soil': <String, dynamic>{
      'bearing': 250.0,
      'foundingDepth': founding,
      'unitWeight': 18.0,
      if (boreholes != null) 'boreholes': boreholes,
    },
  },
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the recommendation and the area are the engine\'s own',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s, _project(boreholes: _holes)));
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey<String>('gt_load')), '8000');
    await tester.enterText(find.byKey(const ValueKey<String>('gt_area')), '180');
    await tester.pump();

    // The same call the card makes, from the same stored soil.
    final FoundationRecommendation? r = recommendFoundation(
      FoundationInputs(
        boreholes: readBoreholes(_holes).holes,
        foundingDepthM: 1.5,
        allowableBearingKpa: 250,
        totalServiceLoadKN: 8000,
        planAreaM2: 180,
      ),
    );
    expect(r, isNotNull, reason: 'the engine must recommend on this soil');

    // The kind, the area and the fraction are the engine's, character for
    // character: 32.0 m² is 8000 kN over 250 kN/m² and nothing else.
    expect(find.text(r!.kind.labelAr), findsOneWidget);
    expect(find.text('${r.requiredAreaM2.toStringAsFixed(1)} m²'), findsOneWidget);
    expect(
      find.text('${(r.areaFraction * 100).toStringAsFixed(1)} %'),
      findsOneWidget,
    );
    expect(r.requiredAreaM2, 32.0);
    expect(r.kind, FoundationKind.isolated);
  });

  testWidgets('no boreholes is a refusal, not an empty recommendation',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s, _project()));
    await tester.pump();

    expect(find.textContaining('no boreholes on the project'), findsOneWidget);
    // Nothing that reads as a result.
    expect(find.textContaining('Area the load needs'), findsNothing);
    expect(find.textContaining('Recommendation'), findsNothing);
  });

  testWidgets('a founding level under the last layer withholds the verdict',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(
      _host(s, _project(boreholes: _holes, founding: 12)),
    );
    await tester.pump();

    final String sentence = noLayerAtFoundingRefusal(
      arabic: true,
      foundingDepthM: 12,
      layersEndM: 9,
    );
    expect(find.text(sentence), findsOneWidget);
    expect(recommendFoundation(
      FoundationInputs(
        boreholes: readBoreholes(_holes).holes,
        foundingDepthM: 12,
        allowableBearingKpa: 250,
      ),
    ), isNull);
  });
}
