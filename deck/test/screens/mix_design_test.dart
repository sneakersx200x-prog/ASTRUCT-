// The concrete mix, held to mix_design: no proportions before the fifteen
// inputs are entered, and afterwards the cement, sand and gravel the engine
// computes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/material_takeoff.dart';
import 'package:astruct/engine/design/quantities/mix_design.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/quantities/quantities_screen.dart';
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

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the mix the engine computes is the mix on the card',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const MixDesignCard(fcuMpa: 30)));
    await tester.pump();
    expect(find.textContaining('not computed'), findsWidgets);

    for (final (String key, String value) in <(String, String)>[
      ('mx_s', '4'),
      ('mx_sand', '40'),
      ('mx_cmin', '300'),
      ('mx_sgc', '3.15'),
      ('mx_sgs', '2.65'),
      ('mx_sgg', '2.70'),
      ('mx_bs', '1600'),
      ('mx_bg', '1500'),
      ('mx_air', '2'),
      ('mx_k', '1.64'),
      ('mx_wc', '0.50'),
      ('mx_adm', '1.0'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final MixDesign mix = MixDesign.compute(
      const MixInputs(
        fcuMpa: 30,
        slump: SlumpClass.s50to100,
        maxAggregateMm: 20,
        stdDeviationMpa: 4,
        sandPercent: 40,
        minCementKgM3: 300,
        sgCement: 3.15,
        sgSand: 2.65,
        sgGravel: 2.70,
        sandBulkKgM3: 1600,
        gravelBulkKgM3: 1500,
        airPercent: 2,
        k: 1.64,
        maxWaterCement: 0.50,
        admixturePercent: 1.0,
      ),
    );
    expect(
      find.text('${mix.cementKgM3.toStringAsFixed(0)} kg/m3'),
      findsOneWidget,
      reason: 'the cement the engine computed is not on the card',
    );
    expect(
      find.text('${mix.waterCementRatio.toStringAsFixed(3)}'),
      findsOneWidget,
      reason: 'the water to cement ratio is not the engine\'s',
    );
    expect(
      find.text('${mix.sandKgM3.toStringAsFixed(0)} kg/m3'),
      findsOneWidget,
      reason: 'the sand the engine computed is not on the card',
    );

    // The material bill multiplies the same mix by the volumes, so the two
    // cannot be two mixes.
    for (final (String key, String value) in <(String, String)>[
      ('tk_conc', '100'),
      ('tk_mort', '20'),
      ('tk_plast', '40'),
      ('tk_floor', '10'),
      ('tk_sfill', '15'),
      ('tk_wext', '30'),
      ('tk_wint', '12'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final MaterialTakeoff t = MaterialTakeoff.compute(
      MaterialTakeoffInputs(
        mix: mix,
        concreteVolumeM3: 100,
        mortarVolumeM3: 20,
        plasterVolumeM3: 40,
        floorMortarVolumeM3: 10,
        sandFillVolumeM3: 15,
        externalWallVolumeM3: 30,
        internalWallVolumeM3: 12,
        masonryMortar: MortarMix.oneToFour,
        plasterMortar: MortarMix.oneToFour,
        externalBrick: BrickType.all.first,
        internalBrick: BrickType.all.first,
      ),
    );
    expect(
      find.text(t.cementBags.toStringAsFixed(0)),
      findsOneWidget,
      reason: 'the cement bags the bill counts are not on the card',
    );
    expect(
      find.text('${t.bricksTotal.toStringAsFixed(0)}'),
      findsOneWidget,
      reason: 'the bricks the bill counts are not on the card',
    );
  });
}
