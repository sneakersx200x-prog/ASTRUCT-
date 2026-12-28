// Four beam calculations of their own, each held to its engine: the number on
// the card is the number the engine returned for the inputs the test typed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/corbel_engine.dart';
import 'package:astruct/engine/design/beam/deep_beam_engine.dart';
import 'package:astruct/engine/design/beam/doubly_reinforced.dart';
import 'package:astruct/engine/design/beam/section_properties.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/beam_extras.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

Future<void> _type(WidgetTester tester, Map<String, String> values) async {
  for (final MapEntry<String, String> e in values.entries) {
    await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
  }
  await tester.pump();
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the doubly reinforced section prints the steel the engine sizes',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const DoublyReinforcedCard()));
    await tester.pump();
    await _type(tester, <String, String>{
      'dr_fcu': '30',
      'dr_fy': '400',
      'dr_mu': '420',
    });

    final DoublyReinforcedResult r = designDoublyReinforced(
      width: 250,
      d: 500,
      dPrime: 40,
      fcu: 30,
      fy: 400,
      muKnm: 420,
    );
    expect(
      find.text('${r.as.toStringAsFixed(0)} mm2'),
      findsOneWidget,
      reason: 'the tension steel the engine sized is not on the card',
    );
    expect(
      find.text('${r.asPrime.toStringAsFixed(0)} mm2'),
      findsOneWidget,
      reason: 'the compression steel the engine sized is not on the card',
    );
  });

  testWidgets('the corbel prints the steel and the clause rows',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const CorbelCard()));
    await tester.pump();
    await _type(tester, <String, String>{
      'cb_qu': '200',
      'cb_a': '150',
      'cb_d': '400',
      'cb_hf': '500',
      'cb_hm': '300',
      'cb_fcu': '30',
      'cb_fy': '400',
    });

    final CorbelDesign r = designCorbel(
      const CorbelInput(
        quN: 200000,
        nuN: 0,
        geometry: CorbelGeometry(
          aMm: 150,
          dMm: 400,
          heightAtFaceMm: 500,
          heightAtMidMm: 300,
        ),
        widthMm: 300,
        fcuNPerMm2: 30,
        fyNPerMm2: 400,
      ),
    );
    expect(
      find.text('${r.asMm2.toStringAsFixed(0)} mm2'),
      findsOneWidget,
      reason: 'the tension steel the engine sized is not on the card',
    );
    expect(
      find.textContaining(r.checks.first.nameKey),
      findsWidgets,
      reason: 'the corbel rows are not the engine\'s',
    );
  });

  testWidgets('the deep beam prints the critical section the engine finds',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const DeepBeamCard()));
    await tester.pump();
    await _type(tester, <String, String>{
      'db_qu': '400',
      'db_fcu': '30',
      'db_gc': '1.5',
      'db_qcu': '1.0',
      'db_qumax': '4.0',
    });

    final DeepBeamDesign r = designDeepBeam(
      const DeepBeamInput(
        quN: 400000,
        muNmm: 0,
        widthMm: 300,
        effectiveDepthMm: 1200,
        clearSpanMm: 2400,
        fcuNPerMm2: 30,
        gammaC: 1.5,
        qcuOrdinaryNPerMm2: 1.0,
        quMaxOrdinaryNPerMm2: 4.0,
      ),
    );
    expect(
      find.text('${r.criticalSectionMm.toStringAsFixed(0)} mm'),
      findsOneWidget,
      reason: 'the critical section the engine found is not on the card',
    );
  });

  testWidgets('the T section prints the area and the second moment',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const SectionPropertiesCard()));
    await tester.pump();

    // The engine's own reference example: flange 1200 x 250, overall 700, web
    // 300. Area 435000 mm2.
    final SectionProperties p = tSectionProperties(
      const TSection(
        flangeWidthMm: 1200,
        flangeThicknessMm: 250,
        overallDepthMm: 700,
        webWidthMm: 300,
      ),
    );
    expect(p.areaMm2, 435000);
    expect(
      find.text('${p.areaMm2.toStringAsFixed(0)} mm2'),
      findsOneWidget,
      reason: 'the area the engine computed is not on the card',
    );
    expect(
      find.text('${p.inertiaAboutXMm4.toStringAsExponential(3)} mm4'),
      findsOneWidget,
      reason: 'the second moment the engine computed is not on the card',
    );
  });
}
