// The dashboard's counter counts the rows the reader can press.
//
// It counted `kScreens` - the old tree's twenty-one names - so the first screen
// a reader opens said "13 / 21 connected · 8 Not in this build" while the
// sidebar beside it held twenty-five rows that all open a page. He read that as
// an app with nothing in it, which is what the card said.
//
// The card asks the nav now, and this holds it there: the numerator and the
// denominator are the nav's own rows, and every row the nav carries is counted.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState state) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: const Scaffold(body: DashboardScreen()),
      ),
    );

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the counter is the nav rows, and counts every one',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);

    await tester.pumpWidget(_host(state));
    await tester.pump();

    final int rows = Nav.all.length;
    final int routed = Nav.all.where((NavItem i) => navIdRouted(i.id)).length;
    // The fraction is printed inside a bidi isolate - `25 / 25` between two
    // marks - so the match is on the numbers, not on the whole line.
    expect(find.textContaining('$routed / $rows'), findsOneWidget,
        reason: 'the card must count the rows the sidebar carries');
    expect(find.textContaining('connected'), findsWidgets);
    // Every row of the nav is on the card, and none of them says it is missing.
    for (final NavItem i in Nav.all) {
      expect(find.text(i.label(false)), findsOneWidget,
          reason: '${i.id} is a row of the sidebar and not on the card');
    }
    expect(find.text('Not in this build'), findsNothing,
        reason: 'every row of this nav opens a page');
  });

  testWidgets('a name the nav does not carry is not on the card',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);

    await tester.pumpWidget(_host(state));
    await tester.pump();

    // The old list's names that this app has no row for. They are what made the
    // card read as a build that was missing eight screens.
    for (final String name in <String>[
      'Beam line',
      'Settings',
      'Frame loads',
      'Design system',
    ]) {
      expect(find.text(name), findsNothing,
          reason: '$name is a name from the old tree and not a row here');
    }
  });
}
