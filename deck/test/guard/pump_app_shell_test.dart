// The app opens in a test the same way it opens for the user.
//
// Three tests written in one evening pumped `AppShell` inside a bare
// `MaterialApp` and drew an Arabic page with no direction: the page they
// measured was not the page the user sees, and the direction guard caught each
// one after it landed. The wrapper is `pumpAppShell` in test/support/pump_app.dart
// and it is one line.
//
// This is the guard for the shape that keeps coming back: a file that builds
// the shell by hand. The list below is what was already doing it when the
// helper arrived; it only comes down, and a new file that builds the shell by
// hand fails here by name.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The files that still build the shell themselves, written the day the helper
/// went in. Delete a line when a file moves to the helper; never add one.
const Set<String> _alreadyBuiltItThemselves = <String>{
  'test/perf/cold_open_test.dart',
  'test/perf/computing_guard_test.dart',
  'test/perf/columns_median_test.dart',
  'test/perf/tab_open_bench_test.dart',
  'test/census_bottom_shot_test.dart',
  'test/deck_render_test.dart',
  'test/slab_clause_refs_test.dart',
  'test/q_inventory_full_test.dart',
  'test/screens_360_test.dart',
  'test/slab_full_shot_test.dart',
  'test/l10n/checks_page_speaks_arabic_test.dart',
  'test/l10n/raw_key_guard_test.dart',
  'test/screens/phone_create_project_test.dart',
  'test/screens/aggregate_size_not_entered_test.dart',
  'test/screens/settings_page_test.dart',
  'test/screens/columns_refusal_says_why_test.dart',
  'test/screens/arabic_digits_in_every_field_test.dart',
  'test/screens/frame_last_row_test.dart',
  'test/screens/drawing_has_content_test.dart',
  'test/screens/no_site_gate_with_a_place_test.dart',
  'test/screens/bill_blocker_go_test.dart',
  'test/screens/no_project_door_test.dart',
  'test/screens/stair_drawing_shot_test.dart',
  'test/scroll_slices_test.dart',
  'test/shell/back_test.dart',
  'test/shell/report_from_the_top_bar_test.dart',
  'test/shell/nav_destination_test.dart',
  'test/shell/top_bar_fits_360_test.dart',
  'test/shell/boq_opens_test.dart',
  'test/census_shot_test.dart',
};

void main() {
  test('the app shell is opened through the one helper', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e
        in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('support/pump_app.dart')) continue;
      if (e.path.endsWith('guard/pump_app_shell_test.dart')) continue;
      final String text = e.readAsStringSync();
      if (!text.contains('home: const AppShell()')) continue;
      if (_alreadyBuiltItThemselves.contains(e.path)) continue;
      // A file that gives the page its direction itself is not what this
      // guards: the rule is that an Arabic page is drawn in the app's
      // direction, not that the helper is used. The direction guard checks the
      // rule; this checks that nobody forgot it because the wrapper was not
      // there to remember it.
      if (text.contains('Directionality(')) continue;
      offenders.add(e.path);
    }
    expect(offenders, isEmpty,
        reason: 'these tests build the shell by hand instead of calling '
            'pumpAppShell from test/support/pump_app.dart, so the page they '
            'measure is not the page the user sees: $offenders');
  });

  test('the list of files that build it themselves only comes down', () {
    final List<String> gone = <String>[];
    for (final String path in _alreadyBuiltItThemselves) {
      final File f = File(path);
      if (!f.existsSync() || !f.readAsStringSync().contains('home: const AppShell()')) {
        gone.add(path);
      }
    }
    expect(gone, isEmpty,
        reason: 'these files moved to the helper or stopped opening the shell; '
            'delete their lines from the list so the ceiling comes down: $gone');
  });
}
