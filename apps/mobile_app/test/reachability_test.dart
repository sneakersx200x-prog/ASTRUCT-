// A screen that is built, tested and never pushed is invisible in the app: the
// widget tests still pass because they build the widget directly. Two finished
// screens sat unreachable that way.
//
// This walks the source and fails on any `…Screen` class nothing else
// constructs. The two exceptions are named and nothing else may join them
// without a reason written here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Screens that are deliberately not reachable from inside the app.
///
/// The two that were - SplashScreen and DesignSystemScreen - are deleted: an
/// unimported file is not a spare part, it is a file that will be edited by
/// mistake one day and will never be tested.
///
/// PanelScreen is the one that stays, and it stays for a reason its own header
/// writes down: the slab screen's button that opened it is gone, what it shows
/// is not a design, and test/no_panel_route_test.dart keeps anything in lib/
/// from naming it again. It is on this list so this guard keeps saying the true
/// thing - nothing opens it - instead of failing on a decision that was made on
/// purpose. It comes off the list the day it is wired in, not before.
const Set<String> allowedWithoutAWayIn = <String>{'PanelScreen'};

void main() {
  test('every screen has a way in', () {
    final lib = Directory('lib');
    expect(
      lib.existsSync(),
      isTrue,
      reason: 'run from apps/mobile_app: lib/ not found',
    );

    final sources = <String, String>{
      for (final f
          in lib
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart')))
        f.path: f.readAsStringSync(),
    };

    final classRe = RegExp(
      r'^class\s+([A-Za-z0-9_]+)\s+extends\s+(?:Stateful|Stateless)Widget',
      multiLine: true,
    );
    final declared = <String, String>{};
    for (final e in sources.entries) {
      for (final m in classRe.allMatches(e.value)) {
        declared[m.group(1)!] = e.key;
      }
    }

    final screens = declared.keys.where((c) => c.endsWith('Screen')).toList()
      ..sort();

    final orphans = <String>[];
    for (final name in screens) {
      if (allowedWithoutAWayIn.contains(name)) continue;
      final own = declared[name]!;
      var referenced = false;
      for (final e in sources.entries) {
        if (e.key == own) continue;
        // A way in is a construction, not a mention.
        if (RegExp('\\b$name\\s*\\(').hasMatch(e.value)) {
          referenced = true;
          break;
        }
      }
      if (!referenced) orphans.add('$name (${declared[name]})');
    }

    expect(
      orphans,
      isEmpty,
      reason:
          'these screens are built but nothing opens them: '
          '${orphans.join(', ')}',
    );
  });
}
