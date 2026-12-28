// The dashboard's counter, held to the shell.
//
// The card used to count a list written beside it: nineteen rows named after the
// old tree, four of them true. A page could be connected and marked not
// connected (the footings page), and a page connected and missing from the list
// altogether (the dashboard, the flat slab, the plan). This test compares the
// three things that have to agree - the nav, the routes the shell opens, and the
// old tree's list - and fails when one of them drifts.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/routed_pages.dart';
import 'package:astruct/screens/dashboard_screen.dart';

void main() {
  test('every route the shell opens is a nav item', () {
    for (final String id in kRoutedPages.keys) {
      expect(
        Nav.all.any((NavItem i) => i.id == id),
        isTrue,
        reason: '$id is routed by the shell and is not in the nav, so nothing '
            'can navigate to it',
      );
    }
  });

  test('the counter is the routes over the nav, not a number beside them', () {
    // The two numbers as they stand today. A page added without its nav item
    // changes the first; a nav item added without a page changes the second;
    // either way this test says which, instead of the card quietly printing a
    // fraction over a list nobody re-read.
    // The tie beams screen arrived with its nav item and its route in the same
    // change, so both numbers moved together: seventeen items, nine with a
    // page. A number moved alone is the fault this test is here for.
    // The numbers are derived, not written down. They used to be a snapshot -
    // seventeen items, nine with a page - and every page added meant editing
    // this line by hand, which is the same debt the card itself was carrying
    // before it read the map. What is held now is the relationship: the counter
    // is the routes over the nav, and the map is what the shell opens.
    expect(routedPageCount, kRoutedPages.length);
    expect(routedPageCount, lessThanOrEqualTo(Nav.all.length));
    for (final String id in kRoutedPages.keys) {
      expect(
        Nav.all.any((NavItem i) => i.id == id),
        isTrue,
        reason: '$id has a page and no nav item, so the counter would count it '
            'and nothing could navigate to it',
      );
    }
  });

  test('a page the old list calls connected is a page the shell opens', () {
    for (final OldScreen s in kOldScreens) {
      if (s.deckPage == null || s.deckPage == 'splash') continue;
      expect(
        kRoutedPages.containsKey(s.deckPage),
        isTrue,
        reason: '${s.file} names ${s.deckPage} and the shell does not open it',
      );
      expect(
        Nav.all.any((NavItem i) => i.id == s.deckPage),
        isTrue,
        reason: '${s.file} names ${s.deckPage}, which is not a nav id',
      );
    }
  });

  test('the old list is the twenty-seven files read off the old tree', () {
    // Not docs/screens.md's nineteen: that file is older than the tree it
    // describes and its line counts are stale too.
    expect(kOldScreens.length, 27);
    for (final OldScreen s in kOldScreens) {
      expect(s.lines, greaterThan(0), reason: s.file);
      expect(s.file.endsWith('_screen.dart'), isTrue, reason: s.file);
    }
    // Seven of the twenty-seven have a page here and reach it today.
    expect(oldScreensConnected, 7);
  });
}
