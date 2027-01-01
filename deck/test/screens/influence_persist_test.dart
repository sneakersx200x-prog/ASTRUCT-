// The influence page: the member he types is the project's, and the page opens
// on it again.
//
// The page held twelve numbers and five choices in memory only, and nothing on
// it said so. `own_member` prints that sentence in amber - "the member you
// enter is not saved in the project: close the app and you type it again" -
// and this page printed nothing: a span typed and closed was gone, silently.
// The numbers are the project's now, written as they are typed.
//
// Two things this file holds that a "it saves" test would not:
//   the boxes he did not touch are NOT written, because a number the page chose
//   must not be stored as a number he entered;
//   the choices are written with the numbers, because a span of six metres
//   under a pinned beam and the same span under a fixed one are two members.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/influence/influence_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

const String _module = 'influence';

Widget _page(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: const Scaffold(body: InfluenceScreen()),
  ),
);

/// A number as the page writes it back into its box.
String _text(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

void main() {
  Future<(Project, AppState)> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Project p = Project(name: 'P');
    final AppState state = AppState(isAr: false, webFonts: false)..openProject(p);
    addTearDown(state.dispose);
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();
    return (p, state);
  }

  const Map<String, double> typed = <String, double>{
    'span': 7.5, // m
    'section': 2.5, // m
    'magnitude': 25, // kN
    'axles': 3, // count
    'spacing': 1.5, // m
    'axleLoad': 40, // kN
  };

  testWidgets('the numbers he types are in the project, one key at a time',
      (WidgetTester tester) async {
    final (Project p, AppState _) = await open(tester);

    for (final MapEntry<String, double> e in typed.entries) {
      await tester.enterText(
          find.byKey(ValueKey<String>('influence-${e.key}')), '${e.value}');
      await tester.pumpAndSettle();
      expect(p.maybeNumber(_module, e.key), e.value,
          reason: '${e.key}: the page took ${e.value} and the project did not '
              'get it');
    }

    // The boxes he did not touch hold the page's own starting numbers. Writing
    // them would say he entered a truss he never opened.
    expect(p.modules[_module]!.containsKey('panels'), isFalse,
        reason: 'the truss panel count was never typed on this page');
    expect(p.modules[_module]!.containsKey('height'), isFalse,
        reason: 'the truss height was never typed on this page');
  });

  testWidgets('the page opens on the numbers it was closed on',
      (WidgetTester tester) async {
    final (Project _, AppState state) = await open(tester);

    for (final MapEntry<String, double> e in typed.entries) {
      await tester.enterText(
          find.byKey(ValueKey<String>('influence-${e.key}')), '${e.value}');
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();

    for (final MapEntry<String, double> e in typed.entries) {
      final TextField f = tester
          .widget<TextField>(find.byKey(ValueKey<String>('influence-${e.key}')));
      expect(f.controller?.text, _text(e.value),
          reason: '${e.key}: the page opened without the number he typed');
    }
  });

  testWidgets('a choice is written with the numbers, and the page opens on it',
      (WidgetTester tester) async {
    final (Project p, AppState state) = await open(tester);

    // The truss, not the beam: the same numbers mean a different member.
    await tester.tap(find.widgetWithText(ChoiceChip, tr('Truss')));
    await tester.pumpAndSettle();
    expect(p.maybeBool(_module, 'truss'), isTrue,
        reason: 'the member he chose is the project\'s');

    // And the truss's own boxes are on the page and reach it.
    await tester.enterText(
        find.byKey(const ValueKey<String>('influence-panels')), '4');
    await tester.pumpAndSettle();
    expect(p.maybeNumber(_module, 'panels'), 4);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('influence-panels')), findsOneWidget,
        reason: 'the page opened on the truss, not on the beam');
    expect(find.byKey(const ValueKey<String>('influence-span')), findsNothing,
        reason: 'the beam\'s span box is not on a truss page');
  });
}
