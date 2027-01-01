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

/// A hollow-block floor: 300 mm overall, 60 mm topping, 120 mm ribs at 400 mm
/// clear space. The block's density is the engineer's, so it is here only when
/// a test gives it.
Project _hollow({double? blockKnm3}) => Project(
  name: 'H',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.3,
    },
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
    'slab': <String, dynamic>{
      'type': 1,
      'toppingMm': 60.0,
      'ribWidthMm': 120.0,
      'ribSpacingMm': 400.0,
      'ribDepthMm': 300.0,
      if (blockKnm3 != null) 'blockKnm3': blockKnm3,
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
  testWidgets('a hollow floor is weighed as hollow, not as solid concrete',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_hollow(blockKnm3: 13));
    await tester.pumpWidget(_host(state));
    await tester.pump();

    // Hand arithmetic: topping 0.06 * 25 = 1.500, ribs (120/520) * 0.24 * 25 =
    // 1.384615, blocks (400/520) * 0.24 * 13 = 2.400, total 5.284615.
    expect(find.text('5.28'), findsWidgets,
        reason: 'the page weighed the floor as solid concrete (7.50) instead of '
            'reading the hollow floor the project says it has');
    expect(find.text('7.50'), findsNothing);
  });

  testWidgets('a hollow floor with no block density names the field it lacks',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_hollow());
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.textContaining(tr('not computed')), findsWidgets);
    // The bullet, not the word anywhere on the page: the list under "nothing is
    // computed until these are entered" is what has to name the field.
    expect(find.text('\u00b7 ${tr('Block density')}'), findsOneWidget,
        reason: 'the chain refused and the page did not say which field stopped '
            'it, so the engineer is told to go and look');
  });
}
