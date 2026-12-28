// The deflection of one span, held to the engine: the section comes from the
// design, the nine numbers the project does not hold are typed, and the
// deflections on the card are the engine's own.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_deflection.dart';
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

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the card stops until the numbers the project does not hold are '
      'entered', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _host(
        const BeamDeflectionCard(
          widthMm: 250,
          depthMm: 600,
          effectiveDepthMm: 550,
          asMm2: 1000,
          spanMm: 5000,
          fcu: 30,
          fy: 400,
        ),
      ),
    );
    await tester.pump();

    // Nothing typed yet: no number and no verdict, and the card names what it
    // waits on instead of computing on an invented E_c.
    expect(find.textContaining('Modulus of the concrete E_c'), findsWidgets);
    expect(find.textContaining('not computed'), findsWidgets);

    for (final (String key, String value) in <(String, String)>[
      ('df_asd', '500'),
      ('df_ec', '24000'),
      ('df_n', '8.5'),
      ('df_wd', '15'),
      ('df_wl', '8'),
      ('df_sus', '0.5'),
      ('df_z1', '2.0'),
      ('df_z2', '1.4'),
      ('df_sf', '0.0130208'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final BeamDeflection r = beamDeflection(
      const BeamDeflectionInputs(
        widthMm: 250,
        depthMm: 600,
        effectiveDepthMm: 550,
        spanMm: 5000,
        asMm2: 1000,
        asDashMm2: 500,
        fcu: 30,
        fy: 400,
        eNmm2: 24000,
        modularRatio: 8.5,
        wDeadKnm: 15,
        wLiveKnm: 8,
        sustainedLiveFraction: 0.5,
        zeta1: 2.0,
        zeta2: 1.4,
        supportFactor: 0.0130208,
      ),
    );

    expect(
      find.text(
        '${r.totalCheck.deltaMm.toStringAsFixed(1)} / '
        '${r.totalCheck.allowedMm.toStringAsFixed(1)} mm',
      ),
      findsOneWidget,
      reason: 'the total deflection the engine computed is not on the card',
    );
    expect(
      find.text('${r.deltaLiveMm.toStringAsFixed(1)} mm'),
      findsOneWidget,
      reason: 'the live load deflection the engine computed is not on the card',
    );
  });
}
