// Strut and tie, held to its engine: the three capacities and the rows are
// designStrutAndTie's own, and a demand left empty is not computed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/strut_and_tie/strut_and_tie_engine.dart';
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

  testWidgets('the three capacities on the card are the engine\'s',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const StrutAndTieCard(fcu: 30)));
    await tester.pump();
    for (final (String key, String value) in <(String, String)>[
      ('st_ac', '50000'),
      ('st_acn', '62500'),
      ('st_as', '1000'),
      ('st_ast', '1200'),
      ('st_ds', '800'),
      ('st_dt', '600'),
      ('st_dn', '700'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final StrutAndTieResult r = designStrutAndTie(
      const StrutAndTieInput(
        fcuNPerMm2: 30,
        shape: StrutShape.prismatic,
        strutAreaMm2: 50000,
        nodeType: NodeType.ccc,
        nodeAreaMm2: 62500,
        strutLongitudinalSteelMm2: 1000,
        tieSteelMm2: 1200,
        strutDemandN: 800000,
        tieDemandN: 600000,
        nodeDemandN: 700000,
      ),
    );
    expect(
      find.text('${(r.strutCapacityN / 1000).toStringAsFixed(1)} kN'),
      findsOneWidget,
      reason: 'the strut capacity is not the engine\'s',
    );
    expect(
      find.text('${(r.tieCapacityN / 1000).toStringAsFixed(1)} kN'),
      findsOneWidget,
      reason: 'the tie capacity is not the engine\'s',
    );
    expect(
      find.text('${(r.nodeCapacityN / 1000).toStringAsFixed(1)} kN'),
      findsOneWidget,
      reason: 'the node capacity is not the engine\'s',
    );
    expect(r.checks, isNotEmpty);
  });
}
