// The two foundations that are not a pad under a column of this building: the
// combined footing of two columns and the pad under a fence post. Each card is
// held to its engine: the numbers the page prints are the engine's own.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/design/foundation/fence_pad_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/foundation/foundation_extras.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _hostWith(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: child),
  ),
);

/// A project that holds the site's two soil numbers, so the card can seed them.
Project _projectWithSoil() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4, 4],
      'floors': 5.0,
      'storeyHeights': <double>[3.5, 3, 3, 3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'soil': <String, dynamic>{
      'eSoilKnm2': 18000.0,
      'kSoilKnm3': 22000.0,
    },
  },
);

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the combined footing prints the geometry and pressure of the '
      'engine', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(440, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const CombinedFootingCard()));
    await tester.pump();

    for (final (String key, String value) in <(String, String)>[
      ('cf_p1', '1800'),
      ('cf_p2', '1200'),
      ('cf_qall', '250'),
      ('cf_esoil', '20000'),
      ('cf_k', '20000'),
      ('cf_fcu', '30'),
      ('cf_fy', '400'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final CombinedFootingDesign? d = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(
        p1Kn: 1800,
        p2Kn: 1200,
        spacingMm: 5000,
        widthMm: 2000,
        thicknessMm: 800,
        qAllKnm2: 250,
        eSoilKnm2: 20000,
        kSoilKnm3: 20000,
        fcu: 30,
        fy: 400,
      ),
    );
    expect(d, isNotNull, reason: 'the engine must design at these inputs');

    expect(
      find.textContaining(
        '${d!.lengthMm.toStringAsFixed(0)} × ${d.i.widthMm.toStringAsFixed(0)}',
      ),
      findsOneWidget,
      reason: 'the base the engine adopted is not the base on the page',
    );
    expect(
      find.textContaining(d.qMaxKnm2.toStringAsFixed(1)),
      findsWidgets,
      reason: 'the pressure the engine computed is not on the page',
    );
    expect(
      find.textContaining(
        '${(d.utilisation * 100).toStringAsFixed(1)} %',
      ),
      findsOneWidget,
      reason: 'the utilisation the engine computed is not on the page',
    );
    expect(
      find.textContaining(d.relativeStiffnessKr.toStringAsFixed(4)),
      findsOneWidget,
      reason: 'the stiffness ratio the engine computed is not on the page',
    );
    expect(
      find.textContaining(d.stripLoadKnm.toStringAsFixed(1)),
      findsOneWidget,
      reason: 'the strip load the engine computed is not on the page',
    );
    expect(
      find.textContaining(d.quMaxKnm2.toStringAsFixed(1)),
      findsWidgets,
      reason: 'the ultimate pressure the engine computed is not on the page',
    );
  });

  testWidgets('without the two soil numbers the combined footing is not '
      'computed', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(440, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const CombinedFootingCard()));
    await tester.pump();
    for (final (String key, String value) in <(String, String)>[
      ('cf_qall', '250'),
      ('cf_fcu', '30'),
      ('cf_fy', '400'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    // A footing designed on a soil nobody measured is a number about another
    // site: no design, and the card names what it waits on.
    expect(
      find.textContaining('the soil modulus E_soil from the soil report'),
      findsOneWidget,
    );
    expect(
      find.textContaining('the Winkler modulus K from the soil report'),
      findsOneWidget,
    );
    expect(CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(qAllKnm2: 250, fcu: 30, fy: 400),
    ), isNull);
  });

  testWidgets('the two soil numbers come from the project, not the card',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(440, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false)
      ..openProject(_projectWithSoil());
    addTearDown(s.dispose);
    await tester.pumpWidget(_hostWith(s, const CombinedFootingCard()));
    await tester.pump();

    // The card seeds E_soil and K from the project, so a footing designed on
    // this site does not need them typed again.
    final CombinedFootingDesign? d = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(
        qAllKnm2: 250,
        eSoilKnm2: 18000,
        kSoilKnm3: 22000,
        fcu: 30,
        fy: 400,
      ),
    );
    expect(d, isNotNull);
    for (final (String key, String value) in <(String, String)>[
      ('cf_qall', '250'),
      ('cf_fcu', '30'),
      ('cf_fy', '400'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();
    expect(
      find.textContaining(d!.relativeStiffnessKr.toStringAsFixed(4)),
      findsOneWidget,
      reason: 'the stiffness the seeded soil gives is not on the card',
    );
  });

  testWidgets('the fence post pad prints the checks the engine built',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(440, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const FencePadCard()));
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey<String>('fp_qall')), '150');
    await tester.pump();

    final List<Check> checks = fencePadChecks(
      nwKN: 12,
      mwKNm: 9,
      widthM: 0.8,
      lengthM: 0.8,
      qAllKPa: 150,
      pcExtensionMm: 150,
      pcThicknessMm: 200,
    );

    final Check pressure = checks.first;
    expect(
      find.textContaining(
        '${pressure.value!.toStringAsFixed(2)} ${pressure.unit} / '
        '${pressure.limit!.toStringAsFixed(2)}',
      ),
      findsOneWidget,
      reason: 'the pressure the engine computed is not on the page',
    );
    expect(find.textContaining(pressure.verdict.mark), findsWidgets);

    final Check kern = checks[1];
    expect(
      find.textContaining(
        '${kern.value!.toStringAsFixed(2)} ${kern.unit} / '
        '${kern.limit!.toStringAsFixed(2)}',
      ),
      findsOneWidget,
      reason: 'the eccentricity the engine computed is not on the page',
    );

    final ({double widthM, double lengthM, double thicknessMm}) layer =
        plainConcreteLayer(
      padWidthM: 0.8,
      padLengthM: 0.8,
      extensionMm: 150,
      thicknessMm: 200,
    );
    expect(
      find.textContaining(
        '${(layer.widthM * 1000).toStringAsFixed(0)} × '
        '${(layer.lengthM * 1000).toStringAsFixed(0)}',
      ),
      findsOneWidget,
      reason: 'the plain-concrete layer is not the one the engine sizes',
    );
  });
}
