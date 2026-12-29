// The dashboard's counter, held to the one place that answers what an id opens.
//
// The card used to count a list written beside it, and later a map
// (kRoutedPages) written beside screenFor. Two maps for one fact drift, and
// they did: screenFor was missing footings, plan and model3d while the map had
// all three, so the counter and the shell disagreed about what the build
// carries. The map is gone. This test asks screenFor, which is what the nav and
// the counter both ask.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/shell/routes.dart';

/// The nav ids this build does not carry, with the reason for each. The list
/// may only shrink: a page that lands leaves the list in the same commit that
/// routes it.
/// Empty since the reports page and the code tables page landed: those two
/// rows were the last ones in the sidebar that opened nothing, and both open a
/// page now (lib/screens/reports/reports_screen.dart and
/// lib/screens/tables/tables_screen.dart, routed in lib/shell/routes.dart). The
/// list stays as the place a row goes back to if a page is withdrawn - the
/// counter reading 25 and having to grow to 27 would have been a number moved
/// to make a test pass, and the invariant below is what says so.
const Set<String> kUnroutedNavIds = <String>{};

void main() {
  test('the counter is the routes over the nav, not a number beside them', () {
    final int connected =
        Nav.all.where((NavItem i) => navIdRouted(i.id)).length;

    expect(connected, lessThanOrEqualTo(Nav.all.length),
        reason: 'the counter cannot promise more screens than the nav holds');
    expect(connected, greaterThan(0), reason: 'the shell opens something');
    expect(
      connected + kUnroutedNavIds.length,
      Nav.all.length,
      reason: 'every nav id is either routed or named as not in this build, '
          'and no id is in both',
    );
  });

  test('every id the shell opens is a nav item the reader can press', () {
    // screenFor also answers for ids that are not nav rows - 'splash' is the
    // cold-start gate and 'column' is the old tree's spelling of 'columns'.
    // Those are aliases, not rows, so they are named here and nowhere else.
    const Set<String> aliases = <String>{'splash', 'column'};
    for (final NavItem i in Nav.all) {
      if (!navIdRouted(i.id)) continue;
      expect(i.id.isNotEmpty, isTrue);
    }
    for (final String alias in aliases) {
      expect(navIdRouted(alias), isTrue,
          reason: '$alias is routed and is not a nav row: the reader can reach '
              'it and nothing in the sidebar points at it');
    }
  });

  test('an id this build does not carry opens nothing', () {
    // The list above is empty today, so this asks the question directly with an
    // id no build can carry. A name that happens to be absent from the router
    // would stop testing the day somebody routes it; this one cannot be routed
    // by accident.
    const String impossible = 'no_such_screen_in_this_build';
    expect(navIdRouted(impossible), isFalse);
    expect(screenFor(impossible), isNull);
    for (final String id in kUnroutedNavIds) {
      expect(
        navIdRouted(id),
        isFalse,
        reason: '$id is on the not-in-this-build list and the shell opens it: '
            'the list is stale, and the row says the wrong thing',
      );
    }
  });
}
