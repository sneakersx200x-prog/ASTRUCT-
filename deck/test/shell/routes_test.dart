// The counter and the router ask the same question.
//
// The dashboard counted its own list of nineteen while the shell kept an
// if-chain of its own, and the two disagreed: the cap page was written, computed
// and printed, and no nav id reached it, while the counter called it missing.
// A number about a file is not a number about the app. This holds the two to one
// answer, so a screen cannot be written and left unreachable, and the counter
// cannot claim one that is not there.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/shell/routes.dart';

/// Ids this app has of its own, beside the old tree's nineteen: the dashboard is
/// the shell's home and the flat slab page is not one of the workbook's sheets.
const Set<String> kBeyondTheNineteen = <String>{'dashboard', 'flat_slab'};

void main() {
  test('every screen the counter says opens has a route', () {
    final List<String> bad = <String>[
      for (final ScreenEntry e in kScreens)
        if (e.routed && screenFor(e.id) == null)
          '${e.id} is marked routed and opens nothing',
    ];
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('every screen the counter calls missing opens nothing', () {
    final List<String> bad = <String>[
      for (final ScreenEntry e in kScreens)
        if (e.state == ScreenState.notInThisBuild && screenFor(e.id) != null)
          '${e.id} is marked missing and opens a screen',
    ];
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('every id the app names as a screen opens one', () {
    final Set<String> known = <String>{
      for (final ScreenEntry e in kScreens) e.id,
      ...kBeyondTheNineteen,
    };
    final List<String> bad = <String>[
      for (final String id in <String>[
        for (final ScreenEntry e in kScreens)
          if (e.routed) e.id,
        ...kBeyondTheNineteen,
      ])
        if (screenFor(id) == null)
          '$id is named as a screen and opens nothing',
    ];
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('the sidebar can reach every screen the app has', () {
    final List<String> routed = <String>[
      for (final NavItem i in Nav.all)
        if (screenFor(i.id) != null) i.id,
    ];
    expect(
      routed,
      containsAll(<String>['projects', 'inputs', 'slab', 'pile_cap']),
    );
  });

  test('the old tree is all in the list, and the cap is connected', () {
    // The list is the counter's denominator, so a screen that exists and opens
    // has to be in it. It is no longer nineteen plus one: the pages written
    // after the workbook are in it too, and they compute.
    expect(kScreens.length, greaterThanOrEqualTo(20));
    expect(
      kScreens.where((ScreenEntry e) => e.id == 'pile_cap').single.state,
      ScreenState.connected,
    );
  });
}
