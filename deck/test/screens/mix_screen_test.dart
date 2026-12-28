// The mix page prints the cubic metre the engine computed, and prints no mix
// while the block is half entered.
//
// A mix built from a half block is a mix of numbers nobody entered: the engine
// reads the block and names every key it does not hold, and the page prints that
// list instead of a mix.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/mix_design.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/mix/mix_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

/// The block his workbook holds, the one mix_design_test computes.
const MixInputs _hisBlock = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 4.0,
  sandPercent: 38.0,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.65,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 1.5,
  k: 1.64,
  maxWaterCement: 0.55,
  admixturePercent: 0.0,
);

Project _project({bool withMix = true}) => Project(
  name: 'M',
  modules: <String, Map<String, dynamic>>{
    if (withMix)
      'materials': <String, dynamic>{'mix': _hisBlock.toMap()},
  },
);

Widget _host(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: const Scaffold(body: MixScreen()),
  ),
);

void main() {
  // The page prints its words through the dictionary: the language is pinned
  // before the first pump so the test measures the screen and not the ambient
  // language.
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the mix prints the numbers the engine computed',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_host(state));
    await tester.pump();

    // The design card is under the fifteen fields: scroll to it before asking
    // for its rows, because a row that was never built is not a row that is
    // absent.
    await tester.scrollUntilVisible(find.text(tr('the mean strength')), 400,
        scrollable: find.byType(Scrollable).first);

    final MixDesign m = MixDesign.compute(_hisBlock);

    // The page's own rows, not numbers retyped here: the engine's answer is what
    // has to be on it.
    expect(find.text(m.cementKgM3.toStringAsFixed(1)), findsWidgets,
        reason: 'the cement content is not on the page');
    expect(find.text(m.sandKgM3.toStringAsFixed(1)), findsWidgets);
    expect(find.text(m.gravelKgM3.toStringAsFixed(1)), findsWidgets);
    expect(find.text(m.bagsPerM3.toStringAsFixed(3)), findsWidgets);
    // His block needs no correction, so the page says there is nothing to note
    // rather than leaving the row out.
    expect(m.notes, isEmpty, reason: 'the fixture was expected to need no note');
    expect(find.text(tr('nothing to note')), findsOneWidget);
  });

  testWidgets('a block nobody entered prints no mix at all',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project(withMix: false));
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.textContaining(tr('not computed')), findsWidgets);
    // The engine names every key the block does not hold, and the page prints
    // the list with the same words the fields above carry.
    expect(find.text('· ${tr('the concrete grade f_cu')}'), findsOneWidget);
    expect(find.text('· ${tr('the slump class')}'), findsOneWidget);
    // No mix, so no design rows.
    expect(find.text(tr('cement')), findsNothing);
    expect(find.text(tr('bags per cubic metre')), findsNothing);
  });
}
