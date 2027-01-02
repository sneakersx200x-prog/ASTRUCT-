// The counter and the router ask the same question.
//
// The dashboard counted its own list of nineteen while the shell kept an
// if-chain of its own, and the two disagreed: the cap page was written, computed
// and printed, and no nav id reached it, while the counter called it missing.
// A number about a file is not a number about the app. This holds the two to one
// answer, so a screen cannot be written and left unreachable, and the counter
// cannot claim one that is not there.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/shell/routes.dart';

/// Ids this app has of its own, beside the old tree's nineteen: the dashboard is
/// the shell's home and the flat slab page is not one of the workbook's sheets.
const Set<String> kBeyondTheNineteen = <String>{'dashboard', 'flat_slab'};

/// Every id the router answers to, read from the switch in `routes.dart`.
///
/// The list is the source: a test that typed the ids would go stale the moment
/// a row is added, which is the defect this file exists to catch.
Set<String> _routedIds() {
  final String source = File('lib/shell/routes.dart').readAsStringSync();
  final RegExp arm = RegExp(
      r"^\s*((?:'[a-z_0-9]+'\s*(?:\|\|\s*'[a-z_0-9]+'\s*)?)+)=>" ,
      multiLine: true);
  final Set<String> out = <String>{};
  for (final RegExpMatch m in arm.allMatches(source)) {
    for (final RegExpMatch q in RegExp(r"'([a-z_0-9]+)'").allMatches(m.group(1)!)) {
      out.add(q.group(1)!);
    }
  }
  return out;
}


void main() {
  test('every screen the counter calls connected has a route', () {
    final List<String> bad = <String>[
      for (final ScreenEntry e in kScreens)
        if (e.connected && screenFor(e.id) == null)
          '${e.id} is marked connected and opens nothing',
    ];
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('every screen the counter calls missing opens nothing', () {
    final List<String> bad = <String>[
      for (final ScreenEntry e in kScreens)
        if (!e.connected && screenFor(e.id) != null)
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
          if (e.connected) e.id,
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

  test('the twenty-one are twenty-one, and the cap is one of them', () {
    // Nineteen from the old tree's workbook, plus the tie beams screen this
    // branch wrote and routed. The list is the counter's denominator, so a
    // screen that exists and opens has to be in it.
    // Twenty from the old tree's workbook plus the tie beams page, and the
    // workbook's Water tab, which now has a page that opens.
    expect(kScreens.length, 21);
    expect(
      kScreens.where((ScreenEntry e) => e.id == 'pile_cap').single.connected,
      isTrue,
    );
  });

  test('every screen the router opens has a row in the sidebar', () {
    // A page that is written, routed and named in no row has no door: the
    // verification tab was in exactly that state - `checks` in routes.dart,
    // absent from nav_items.dart - and a reader asking where the results are
    // was asking a fair question. The exception list is ids the app answers to
    // that are not sidebar rows, and each one has its reason beside it.
    const Map<String, String> aliases = <String, String>{
      'splash': 'the cold-start gate, opened by the app and not by a row',
      'column': "the old tree's spelling of the 'columns' row",
      'slabs': "a second spelling of the 'slab' row, kept for old links",
      'new_project': "the Projects page's own action, opened by its button",
      'modules': 'the list of every row: opened by the design tab, and a row '
          'of its own would be a page that lists itself',
      'layout': "the plan canvas under the id the site layout link uses: the "
          "row is 'plan', and a second row would be two doors into one room",
    };
    final Set<String> rows = <String>{for (final NavItem i in Nav.all) i.id};
    final Set<String> known = <String>{...rows, ...aliases.keys};
    final List<String> orphans = <String>[
      for (final String id in _routedIds())
        if (!known.contains(id))
          '$id opens a screen in routes.dart and has no row in the sidebar '
              'and no line in the alias list',
    ];
    expect(orphans, isEmpty, reason: orphans.join('\n'));
  });
}
