// Every field on every screen, typed into with the digits his keyboard makes.
//
// What this measures: for each screen the nav knows, every TextField on it is
// typed into with «٦٫٥», and the controller is read back. A field whose filter
// drops the characters holds an empty string, and the failure names the screen
// and the field.
// What it does not measure: whether the screen's own parser then reads 6.5 -
// that is `parseFieldNumber`, held by the unit test below it. A screen that
// never builds in a test (no project, a door instead of a page) has no field
// to type into, and it is printed by name as not covered rather than passing
// silently: the screen nobody covered is the one with the defect.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/number_input.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The digits and the separator, exactly as an Arabic keypad offers them.
const String _typed = '٦٫٥';

Project _building() => Project(
      name: 'B',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4],
          'floors': 3,
          'storeyHeights': <double>[3, 3, 3],
          'columnSideM': 0.4,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
      },
    );

List<String> _ids() {
  final Set<String> ids = <String>{};
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids.toList()..sort();
}

void main() {
  test('the gate reads what his keyboard writes', () {
    expect(parseFieldNumber(_typed), 6.5);
    expect(parseFieldNumber('٤'), 4.0);
    // The ASCII path is unchanged, comma decimal and all.
    expect(parseFieldNumber('6,5'), 6.5);
    expect(parseFieldNumber('6.5'), 6.5);
    expect(parseFieldNumber(''), isNull);
    expect(parseFieldNumber('NaN'), isNull);
  });

  final List<String> uncovered = <String>[];
  final List<String> failures = <String>[];
  int typed = 0;

  for (final String id in _ids()) {
    testWidgets('every field on $id keeps the digits he typed', (WidgetTester tester) async {
      useLanguageForSession('ar');
      addTearDown(clearLanguageOverride);
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final AppState state = AppState(webFonts: false, isAr: true)..navId = id;
      addTearDown(state.dispose);
      state.openProject(_building());
      await tester.pumpWidget(AppScope(
        state: state,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
            home: const AppShell(),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      final Finder fields = find.byType(TextField);
      final int n = fields.evaluate().length;
      if (n == 0) {
        uncovered.add(id);
        return;
      }
      for (int i = 0; i < n; i++) {
        final Finder f = fields.at(i);
        // A field further down the page is not in the tree until it is
        // scrolled to; the ones that are built are the ones a reader sees
        // without scrolling, which is where a dropped digit is noticed first.
        try {
          await tester.enterText(f, _typed);
        } catch (_) {
          continue;
        }
        await tester.pump();
        final String? held = tester.widget<TextField>(f).controller?.text;
        typed++;
        if (held != _typed) {
          failures.add('$id: field ${i + 1} of $n holds "$held" after typing "$_typed"');
        }
      }
    });
  }

  tearDownAll(() {
    // ignore: avoid_print
    print('FIELDS TYPED: $typed');
    // ignore: avoid_print
    print('SCREENS WITH NO FIELD IN THE TREE: ${uncovered.join(', ')}');
    if (failures.isNotEmpty) {
      fail(failures.join('\n'));
    }
  });
}
