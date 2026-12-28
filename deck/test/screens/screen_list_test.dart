// One list of screens, held against the two places that used to carry their
// own: the shell's routes and the sidebar's rows.
//
// The dashboard counted a list written in its own file, the sidebar had a
// second, and `docs/screens.md` a third with its own statuses. They disagreed,
// and each disagreement printed as a number: the card said eleven of twenty
// while the nav opened sixteen, and the doc said sixteen were missing long
// after they had landed. The counter's list is the one that stays, and this
// test is what keeps it from being a copy.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/nav_items.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  test('every id the shell opens is in the counter, and opens something', () {
    final Set<String> counted = kScreens.map((ScreenEntry e) => e.id).toSet();
    final List<String> bad = <String>[];
    for (final String id in kRoutedIds) {
      if (screenFor(id) == null) {
        bad.add('$id: the list says routed, the switch does not');
      }
      if (!counted.contains(id)) bad.add('$id: routed and not counted');
    }
    expect(bad, isEmpty, reason: bad.join(' · '));
  });

  test('every row the sidebar shows is in the counter', () {
    final Set<String> counted = kScreens.map((ScreenEntry e) => e.id).toSet();
    final List<String> missing = <String>[
      for (final NavItem i in Nav.all)
        if (!counted.contains(i.id)) i.id,
    ];
    expect(missing, isEmpty, reason: 'nav rows with no entry: ${missing.join(' · ')}');
  });

  test('no screen is counted twice', () {
    final Set<String> seen = <String>{};
    final List<String> twice = <String>[];
    for (final ScreenEntry e in kScreens) {
      if (!seen.add(e.id)) twice.add(e.id);
    }
    expect(twice, isEmpty);
  });

  test('a state is never claimed without the route behind it', () {
    for (final ScreenEntry e in kScreens) {
      if (e.state == ScreenState.notInThisBuild) {
        expect(screenFor(e.id), isNull,
            reason: '${e.id} is routed and counted absent');
      } else {
        expect(screenFor(e.id), isNotNull,
            reason: '${e.id} is claimed and opens nothing');
      }
    }
  });

  testWidgets('the card prints the count the list holds, and says what it '
      'counts', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const Scaffold(body: DashboardScreen()),
        ),
      ),
    );
    await tester.pump();

    final int connected =
        kScreens.where((ScreenEntry e) => e.state == ScreenState.connected).length;
    expect(
      find.textContaining('$connected / ${kScreens.length}'),
      findsOneWidget,
      reason: 'the fraction on the card is not the list\'s own count',
    );
    expect(
      find.textContaining('connected = the page reads the open project'),
      findsOneWidget,
      reason: 'the count is printed without the definition it is counted by',
    );
    // A row's own state is on the page, so "not connected" is never a blank.
    for (final ScreenEntry e in kScreens) {
      expect(find.text(e.labelEn), findsWidgets, reason: '${e.id} has no row');
    }
  });
}
