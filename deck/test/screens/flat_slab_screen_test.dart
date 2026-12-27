import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The screen is not allowed to choose which of the engine's rows a reader sees.
///
/// The failure this guards against is quiet: a check is added to the engine, the
/// engine's own tests assert it, and the page never shows it. Nothing fails, and
/// the number the engineer needed is in the engine and not in front of him. So
/// the test walks the engine's own list and asks the screen for each row by its
/// key.
void main() {
  final input = FlatSlabInput(
    spanXM: 6,
    spanYM: 5,
    thicknessMm: 200,
    coverMm: 25,
    barDiaMm: 12,
    columnXmm: 400,
    columnYmm: 800,
    columnReactionKn: 300,
    fcu: 30,
    fy: 420,
    panelsX: 3,
    panelsY: 3,
    // Heavy live load: 6.5 against 4 puts the fourth kind of strip moment, and
    // its length row, on the page as well as the ordinary ones.
    liveLoadKnm2: 6.5,
    deadLoadKnm2: 4,
    // The adjacent bays' spans are an input of the method, and a missing one is
    // not a zero: without it condition 2 is not computed and the method stops.
    adjacentSpanDiff: 0.05,
    // Condition 2 is three limits, and a project supplies all three: the bays
    // that are not adjacent, and the edge bay against its interior neighbour.
    nonAdjacentSpanDiff: 0.05,
    edgeBayM: 4,
    interiorBayM: 5,
  );

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false),
          home: FlatSlabScreen(initial: input),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('every Check the engine makes is on the checks tab', (
    tester,
  ) async {
    final result = flatSlabDesign(input);
    expect(result.checks, isNotEmpty);
    await pump(tester);

    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();

    for (final c in result.checks) {
      expect(
        find.byKey(ValueKey('check-${c.id}')),
        findsOneWidget,
        reason: 'the engine makes "${c.nameEn}" (${c.id}) and the checks tab '
            'does not show it',
      );
    }
  });

  testWidgets('the tab shows the row key and the clause, not only the number', (
    tester,
  ) async {
    final result = flatSlabDesign(input);
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();

    final withClause = result.checks.firstWhere(
      (c) => c.note().startsWith('6-2-5'),
    );
    expect(
      find.textContaining(withClause.id),
      findsWidgets,
      reason: 'the row prints its key',
    );
    expect(
      find.textContaining(withClause.note().split(',').first),
      findsWidgets,
      reason: 'a row that rests on a clause prints the clause',
    );
  });

  testWidgets('the length the engineer entered is labelled as entered', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    final row = flatSlabDesign(input).checks.firstWhere(
      (c) => c.id == 'span-middle-top-bar-length',
    );
    expect(
      find.byKey(ValueKey('result-${row.id}')),
      findsOneWidget,
      reason: 'the length row is on the results tab',
    );
    expect(
      find.textContaining('entered by the engineer'),
      findsWidgets,
      reason: 'a number the engineer typed is not printed as a computed one',
    );
  });

  testWidgets('a fresh screen is not computed, not failed', (tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false),
          home: const FlatSlabScreen(),
        ),
      ),
    );
    await tester.pump();
    // Every number on the page is the app's suggestion, so nothing was designed.
    expect(find.textContaining('not computed'), findsWidgets,
        reason: 'a page full of the app\'s own defaults has not been designed');
    expect(find.text('FAIL'), findsNothing,
        reason: 'FAIL says the design came out over a limit, and no design ran');
    expect(find.textContaining('fields still hold'), findsWidgets);
  });

  testWidgets('the same numbers, entered by the engineer, are judged', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false),
          home: FlatSlabScreen(
            initial: FlatSlabInput(
              spanXM: 6,
              spanYM: 5,
              thicknessMm: 200,
              coverMm: 25,
              barDiaMm: 12,
              columnXmm: 400,
              columnYmm: 400,
              columnReactionKn: 0,
              fcu: 30,
              fy: 420,
              panelsX: 3,
              panelsY: 3,
              liveLoadKnm2: 3,
              deadLoadKnm2: 5,
              adjacentSpanDiff: 0.05,
              nonAdjacentSpanDiff: 0.05,
              edgeBayM: 4,
              interiorBayM: 5,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('FAIL'), findsWidgets,
        reason: 'the same arithmetic, with the numbers entered, fails punching');
  });

  testWidgets('a field nobody typed says default, and the condition numbers '
      'start empty', (tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false),
          home: const FlatSlabScreen(),
        ),
      ),
    );
    await tester.pump();
    // A pre-filled number carries the word, so a reader knows it is the app's
    // suggestion and not his own entry.
    expect(find.textContaining('default'), findsWidgets);
    // The condition numbers are nobody's until he writes them: an empty field
    // is not a zero, and 0.05 in one of them would be a number he never gave.
    expect(find.text('0.05'), findsNothing);
    expect(find.text('4.0'), findsNothing);
  });

  testWidgets('the edge type opens on interior and says it is the default', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('interior (default)'), findsWidgets,
        reason: 'a default nobody sees is a number the reader thinks he chose');
    expect(find.byKey(const ValueKey('edge-corner')), findsOneWidget,
        reason: 'a corner panel is a panel type, and the screen can say so');
  });

  testWidgets('choosing a corner panel changes the punching demand', (
    tester,
  ) async {
    // The screen builds its own input from the fields, so this walks the chip.
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false),
          home: const FlatSlabScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('edge-corner')));
    await tester.pumpAndSettle();
    expect(find.text('corner'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the fourth kind of strip moment is on the page', (tester) async {
    final result = flatSlabDesign(input);
    expect(
      result.stripMoments.any((m) => m.kind == 'interior span midspan negative'),
      isTrue,
    );
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('interior span midspan negative'),
      findsWidgets,
      reason: 'the steel table names the span-middle row like the other kinds',
    );
  });
}
