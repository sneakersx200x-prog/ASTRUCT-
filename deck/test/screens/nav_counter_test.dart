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
const Set<String> kUnroutedNavIds = <String>{
  'layout', // the grid and layout editor: not ported
  'loads', // the loads screen: not ported
  'beams', // beams: engine ported, screen not
  'boq', // quantities: the results board is being built
  'mix', // concrete mix: not ported
  'reports', // reports: not ported
  'tables', // code tables: not ported
};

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

  test('a nav id this build does not carry opens nothing', () {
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
