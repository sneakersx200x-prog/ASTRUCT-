// The combinations card, held to `combination_engine`: the envelope on the page
// is the engine's own call on the cases that were typed, and every refusal the
// engine makes is printed with its clause and page rather than dropped.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart' show BuildingUse;
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/loads/combinations_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: const Scaffold(
      body: SingleChildScrollView(child: CombinationsCard()),
    ),
  ),
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the envelope is the engine\'s own on the typed cases',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    // Nothing typed is nothing to combine: no zero, no empty envelope.
    expect(find.textContaining('No combination'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey<String>('cb_d')), '1000');
    await tester.enterText(find.byKey(const ValueKey<String>('cb_l')), '400');
    await tester.enterText(find.byKey(const ValueKey<String>('cb_w')), '100');
    await tester.pump();

    final CombinationReport r = runCombinations(
      cases: const <LoadCase>[
        LoadCase(name: 'D', type: LoadCaseType.dead, effects: <String, double>{'N': 1000}),
        LoadCase(name: 'L', type: LoadCaseType.live, effects: <String, double>{'N': 400}),
        LoadCase(name: 'W', type: LoadCaseType.wind, effects: <String, double>{'N': 100}),
      ],
      use: BuildingUse.residential,
      deadTotalKN: 1000,
      liveTotalKN: 400,
    );

    expect(r.results, isNotEmpty);
    expect(find.text('${r.results.length}'), findsOneWidget);

    // The largest N and the combination that gives it, character for character.
    final CombinationValue top = r.envelopeMax['N']!;
    expect(
      find.text('${top.value.toStringAsFixed(1)} kN — ${top.combinationId}'),
      findsOneWidget,
    );
    expect(top.combinationId, '3-2');
    expect(top.value, 2100.0);
    expect(r.gates, isEmpty, reason: 'three complete cases are not a refusal');
  });

  testWidgets('a seismic case with no building use is a gate, not a number',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey<String>('cb_d')), '1000');
    await tester.enterText(find.byKey(const ValueKey<String>('cb_s')), '200');
    await tester.pump();

    final CombinationReport r = runCombinations(
      cases: const <LoadCase>[
        LoadCase(name: 'D', type: LoadCaseType.dead, effects: <String, double>{'N': 1000}),
        LoadCase(name: 'S', type: LoadCaseType.seismic, effects: <String, double>{'N': 200}),
      ],
      use: null,
    );
    expect(r.gates, isNotEmpty, reason: 'alpha is unanswered and that is a gate');

    // The gate's own sentence, with the clause and the page it came from.
    final CombinationGate g = r.gates.first;
    expect(find.textContaining('${g.clause} · ${g.page}'), findsOneWidget);
  });
}
