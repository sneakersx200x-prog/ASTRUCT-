// The three equilibrium inputs are on the card, with where they came from.
//
// The sliding row compares against a friction coefficient and an acceptance
// factor, and until now the card that lists every other input the design uses
// did not list these three: a reader saw a check he could not trace to a
// number. A value with no mark reads as the app's own, so each one prints its
// source, and a project that has not entered one says `not entered` instead of
// printing nothing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _open(WidgetTester t, Project p) async {
  useLanguageForSession('en');
  final AppState state = AppState(webFonts: false)..openProject(p);
  addTearDown(state.dispose);
  await t.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: const Scaffold(body: FootingsScreen()),
    ),
  ));
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('the card prints the three inputs with their source',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(420, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await _open(t, referenceProject());
    expect(find.text('Friction coefficient'), findsOneWidget);
    expect(find.text('Required sliding factor'), findsOneWidget);
    expect(find.text('Required overturning factor'), findsOneWidget);
    expect(find.text('0.55'), findsOneWidget);
    // `default`, not `from the project`: no page in the app writes these three
    // yet, so the number is the engine's reference value and the mark says so.
    expect(find.text('default'), findsWidgets);
  });

  testWidgets('a project that has not entered one says so', (WidgetTester t) async {
    t.view.physicalSize = const Size(420, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final Project p = referenceProject();
    p.setValue('footings', 'frictionCoefficient', null);
    await _open(t, p);
    expect(find.text('not entered'), findsWidgets,
        reason: 'the row prints nothing and the reader cannot tell whether the '
            'coefficient is zero, absent, or the app\'s');
  });
}
