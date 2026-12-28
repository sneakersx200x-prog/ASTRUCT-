// The slab panel's deflection, held to the engine: no number before the fifteen
// inputs are entered, and afterwards the deflections the engine computed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_deflection.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_extras.dart';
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

  testWidgets('the card stops until the numbers the project does not hold are '
      'entered', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const SlabDeflectionCard()));
    await tester.pump();
    expect(find.textContaining('not computed'), findsWidgets);

    for (final (String key, String value) in <(String, String)>[
      ('sd_l', '4000'),
      ('sd_t', '140'),
      ('sd_d', '115'),
      ('sd_fcu', '30'),
      ('sd_fy', '400'),
      ('sd_as', '400'),
      ('sd_m', '12'),
      ('sd_wd', '6'),
      ('sd_wl', '3'),
      ('sd_z', '2.0'),
      ('sd_mu', '0'),
      ('sd_sus', '0.5'),
      ('sd_z1', '2.0'),
      ('sd_z2', '1.4'),
      ('sd_ef', '0.0130208'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final SlabPanelDeflection? r = slabPanelDeflection(
      const SlabPanelDeflectionInput(
        shortSpanMm: 4000,
        thicknessMm: 140,
        effectiveDepthMm: 115,
        fcu: 30,
        fy: 400,
        asProvidedMm2: 400,
        momentServiceKnm: 12,
        wDeadKnm2: 6,
        wLiveKnm2: 3,
        zeta: 2.0,
        muDash: 0,
        elasticFactor: 0.0130208,
        elasticFactorBasis: 'test',
        sustainedLiveFraction: 0.5,
        zeta1: 2.0,
        zeta2: 1.4,
      ),
    );
    expect(r, isNotNull, reason: 'the engine must compute at these inputs');
    expect(
      find.text(
        '${r!.deltaTotalMm.toStringAsFixed(1)} / '
        '${r.limitTotalMm.toStringAsFixed(1)} mm',
      ),
      findsOneWidget,
      reason: 'the total deflection the engine computed is not on the card',
    );
    expect(
      find.text('${r.deltaIncrementalMm.toStringAsFixed(1)} mm'),
      findsOneWidget,
      reason: 'the incremental deflection the engine computed is not on the card',
    );
  });
}
