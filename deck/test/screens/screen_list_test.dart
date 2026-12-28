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

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

int _count(Map<ScreenState, List<String>> byState, ScreenState s) {
  final List<String>? bucket = byState[s];
  return bucket == null ? 0 : bucket.length;
}

void main() {
  test('the counter\'s four numbers, read off the list the card prints', () {
    // The card's fraction is the list's own count, so the four numbers are read
    // here from the same list, in the run, and printed into the CI log. A number
    // in a note is a number nobody can check; this one comes back with the ids
    // behind it, and a screen that changes state moves it.
    final Map<ScreenState, List<String>> byState = <ScreenState, List<String>>{};
    for (final ScreenState s in ScreenState.values) {
      byState[s] = <String>[];
    }
    for (final ScreenEntry e in kScreens) {
      final List<String>? bucket = byState[e.state];
      expect(bucket, isNotNull, reason: '${e.id} has a state with no bucket');
      if (bucket == null) {
        continue;
      }
      bucket.add(e.id);
    }
    final int total = byState.values.fold<int>(0, (int a, List<String> b) => a + b.length);
    expect(total, kScreens.length,
        reason: 'a screen is in two states or in none, so the fraction is wrong');
    debugPrint('counter: ${_count(byState, ScreenState.connected)} connected / '
        '${_count(byState, ScreenState.opensWithoutProject)} opens without a project / '
        '${_count(byState, ScreenState.noEngine)} no engine / '
        '${_count(byState, ScreenState.notInThisBuild)} not in this build / '
        '${kScreens.length} total');
    for (final ScreenState s in ScreenState.values) {
      final List<String>? ids = byState[s];
      debugPrint('  ${s.name}: ${ids == null ? '' : ids.join(', ')}');
    }
  });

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
