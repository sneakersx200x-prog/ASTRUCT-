// The loads page prints the chain the engine computed, and prints nothing while
// an input is missing.
//
// A load that was never entered is not a zero: a zero would be inherited by
// every footing under it, and a page of zeros looks like a page of answers.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/loads_engine.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/loads/loads_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

Project _project({bool withLoads = true}) => Project(
  name: 'L',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    if (withLoads)
      'loads': <String, dynamic>{
        'gConc': 25.0,
        'finishes': 1.5,
        'plaster': 0.5,
        'partitions': 1.0,
        'extra': 0.5,
        'roofFinishes': 1.2,
        'live': 3.0,
        'roofLive': 1.5,
      },
  },
);

Widget _host(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: const Scaffold(body: LoadsScreen()),
  ),
);

void main() {
  // The page prints its words through the dictionary: the language is pinned
  // before the first pump so the test measures the screen and not the ambient
  // language.
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the chain prints the numbers the engine computed',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_host(state));
    await tester.pump();

    const LoadsInputs inputs = LoadsInputs(
      gConc: 25,
      tSlab: 140,
      finishes: 1.5,
      plaster: 0.5,
      partitions: 1.0,
      extra: 0.5,
      roofFinishes: 1.2,
      live: 3.0,
      roofLive: 1.5,
    );
    final LoadsResult? r = computeLoads(inputs);
    expect(r, isNotNull, reason: 'the fixture is incomplete');
    if (r == null) return;

    // The page's own row, not a number retyped here: the engine's answer is
    // what has to be on it.
    expect(find.text(r.ultimate.toStringAsFixed(2)), findsWidgets,
        reason: 'the governing ultimate load is not on the page');
    expect(find.text(r.service.toStringAsFixed(2)), findsWidgets);
    expect(find.text('Loads!C34'), findsOneWidget,
        reason: 'the row does not name the cell it came from');
  });

  testWidgets('an input nobody entered prints no number at all',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project(withLoads: false));
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.textContaining(tr('not computed')), findsWidgets);
    // No row carries a unit while nothing is computed: a unit beside a missing
    // number reads as an answer in kN/m2.
    expect(find.text(unitOf('kN/m2')), findsNothing);
    expect(find.text('Loads!C34'), findsNothing);
  });
}
