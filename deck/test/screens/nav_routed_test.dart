import 'package:flutter_test/flutter_test.dart';

import '../../lib/data/nav_items.dart';
import '../../lib/data/routed_pages.dart';

/// The nav entries that are known to open the placeholder, and only those.
///
/// The shell looks a nav id up in [kRoutedPages] and falls through to the
/// placeholder when it is not there, so a nav entry with no page is not a
/// compile error and not a failing test - it is a row the user can tap that
/// opens a screen with nothing on it. That is how the pile cap shipped: the page
/// existed, the nav id was not in the nav at all, and the counter said four of
/// nineteen.
///
/// The honest form of the guard is not "every nav id has a page", because eight
/// of them do not and that is the state of the port. It is: the set of unrouted
/// ids is this set and no larger. A new entry with no page fails here and has to
/// be added below with a reason, which is the one place a person looks.
///
/// This list may only shrink. When a page lands, its id leaves the list in the
/// same commit that adds it to [kRoutedPages].
const Set<String> kUnroutedNavIds = <String>{
  // Every one of these is a page the port has not carried over yet. The reason
  // is the same for all eight and it is the state of the tree, not a decision:
  // deck/lib/screens has no file for them, so there is nothing to route to.
  'layout',   // the grid and layout editor: not ported
  'loads',    // the loads screen: not ported
  'beams',    // beams: engine ported, screen not
  'columns',  // columns: engine ported, screen not
  'boq',      // quantities: the results board is being built
  'mix',      // concrete mix: not ported
  'reports',  // reports: not ported
  'tables',   // code tables: not ported
};

void main() {
  test('a nav entry with no page is on the known list, and the list is not stale', () {
    final unrouted = <String>{
      for (final item in Nav.all)
        if (!kRoutedPages.containsKey(item.id)) item.id,
    };

    final newlyUnrouted = unrouted.difference(kUnroutedNavIds);
    expect(
      newlyUnrouted,
      isEmpty,
      reason: 'these nav ids are not in kRoutedPages, so the shell opens the '
          'placeholder for them. Add the page, or add the id to kUnroutedNavIds '
          'with the reason it is not there yet:\n${newlyUnrouted.join('\n')}',
    );

    final nowRouted = kUnroutedNavIds.difference(unrouted);
    expect(
      nowRouted,
      isEmpty,
      reason: 'these ids are on the known list and now have a page, so the list '
          'is stale and says the app is less finished than it is:\n'
          '${nowRouted.join('\n')}',
    );
  });
}
