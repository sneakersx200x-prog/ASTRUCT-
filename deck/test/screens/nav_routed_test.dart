// A nav row with no page says so, and does not press.
//
// The shell used to look a nav id up in a map and fall through to a placeholder
// when it was not there, so a row with no page was a row the reader could tap
// and find an empty screen behind - which reads as a broken app, not as a build
// missing that module. The row now asks screenFor, says it is not in this build
// and does not press. This test holds the list of those ids to the truth.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/shell/routes.dart';

import 'nav_counter_test.dart' show kUnroutedNavIds;

void main() {
  test('a nav entry with no page is on the known list, and the list is not '
      'stale', () {
    final Set<String> unrouted = <String>{
      for (final NavItem item in Nav.all)
        if (!navIdRouted(item.id)) item.id,
    };

    expect(
      unrouted.difference(kUnroutedNavIds),
      isEmpty,
      reason: 'these nav ids open nothing and are not on the known list, so '
          'the row would say the wrong thing. Route the page, or add the id '
          'with the reason it is not there yet:\n'
          '${unrouted.difference(kUnroutedNavIds).join('\n')}',
    );
  });

  test('the known list names no id the nav has not got', () {
    final Set<String> ids = <String>{for (final NavItem i in Nav.all) i.id};
    expect(kUnroutedNavIds.difference(ids), isEmpty,
        reason: 'the list carries an id no row prints, so it guards nothing');
  });
}
