// A screen that prints a dictionary key has not been translated, it has been
// left half-done: `{0}` reaches the reader as two characters, and the sentence
// around it is whatever the engine wrote.
//
// The count of missing keys was measured by reading the source as text, and
// that count lied in both directions - it missed keys written across two lines
// and it invented keys built by a ternary. This is the same question asked of
// the screen instead of the file: open every routed page on a project with
// numbers in it and read what was painted. A slot that reaches the glass is a
// slot no dictionary held, whichever way the source was written.
//
// The walk is the one `every_screen_has_content_test` already does: the same
// project, the same routes, the same `_painted` read of the text layer. What
// changes is the question asked of the strings.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/code_register.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/screens/tables/tables_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// A numbered slot: `{0}`, `{1}`. A literal brace in a formula is not one, so
/// the pattern asks for digits between the braces and nothing else.
final RegExp _slot = RegExp(r'\{\d+\}');

CodeRegister? _registers;

Project _project() => Project(
  name: 'the placeholder guard',
  modules: <String, Map<String, dynamic>>{
    'project': <String, dynamic>{'client': 'the owner'},
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'columnBraceX': 2,
      'columnBraceY': 2,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 420.0, 'span': 5.0, 'cover': 25.0},
    'cover': <String, dynamic>{'slab': 25.0, 'column': 25.0, 'beam': 25.0},
    'soil': <String, dynamic>{'bearing': 150.0, 'foundingDepth': 1.5, 'unitWeight': 18.0},
    kWallModule: <String, dynamic>{
      kWallRowsKey: <Map<String, dynamic>>[
        wallRow(id: 'W1', a: const Offset(0, 0), b: const Offset(5, 0)),
        wallRow(id: 'W2', a: const Offset(5, 0), b: const Offset(5, 6)),
        wallRow(id: 'W3', a: const Offset(5, 6), b: const Offset(0, 6)),
        wallRow(id: 'W4', a: const Offset(0, 6), b: const Offset(0, 0)),
      ],
    },
    kClimateModule: <String, dynamic>{
      kClimateInputKey: encodeClimateInput(
        const ClimateInput(placeId: 'cairo', windSite: 'cairo'),
      ),
    },
  },
);

List<String> _navIds() {
  final Set<String> ids = <String>{};
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids.toList()..sort();
}

List<String> _painted(WidgetTester tester) {
  final List<String> out = <String>[];
  for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
    final String s = (t.data ?? t.textSpan?.toPlainText() ?? '').trim();
    if (s.isNotEmpty) out.add(s);
  }
  return out;
}

void main() {
  setUpAll(() async {
    // The registers are read on the real clock, and a file that will not parse
    // is the tables page's own defect: it shows its "cannot be read" card and
    // says so by name, and it is not a reason to fail every other screen here.
    try {
      _registers = await loadCodeRegister();
    } catch (_) {
      _registers = null;
    }
  });

  for (final String id in _navIds()) {
    testWidgets('$id paints no unfilled slot', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      if (id == 'tables' && _registers == null) return;
      final Widget? screen =
          id == 'tables' ? TablesScreen(register: _registers) : screenFor(id);
      if (screen == null || screen is PlaceholderScreen) return;

      final AppState state = AppState(webFonts: false)..isAr = false;
      state.openProject(_project());
      addTearDown(state.dispose);

      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
            debugShowCheckedModeBanner: false,
            home: Scaffold(body: screen),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: id);

      final List<String> slots = _painted(tester)
          .where((String s) => _slot.hasMatch(s))
          .toList();
      expect(
        slots,
        isEmpty,
        reason: '$id paints a slot no dictionary held - the reader sees the '
            'braces and the engine\'s English around them:\n'
            '${slots.join('\n')}',
      );
    });
  }
}
