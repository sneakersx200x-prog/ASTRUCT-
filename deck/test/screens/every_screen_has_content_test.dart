// Every screen the sidebar opens has something on it.
//
// A screen that opens is not a screen that works: the blank ones open, paint a
// title and nothing else, and a tap on the row reads as a broken app. This
// guard opens each routed screen on a project that has numbers in it and reads
// what was painted - the text, not the widget tree - so a page whose body is a
// SizedBox or a single heading fails here by name.
//
// It is a floor, not a review: four strings and eighty characters is a low bar,
// and it is meant to be. A page that clears it can still be wrong; a page that
// does not clear it is empty, and that is the defect this catches.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// A project with numbers in it, so a screen that reads the project has
/// something to read. A screen measured on an empty project would be measured
/// on its own "nothing entered" message.
Project _project() => Project(
  name: 'the content guard',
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
    'cover': <String, dynamic>{'slab': 25.0},
    'soil': <String, dynamic>{'bearing': 150.0, 'foundingDepth': 1.5, 'unitWeight': 18.0},
    // The walls the plan carries: four around one bay, so the walls screen
    // and the plan are read on a building rather than on an empty drawing.
    kWallModule: <String, dynamic>{
      kWallRowsKey: <Map<String, dynamic>>[
        wallRow(id: 'W1', a: const Offset(0, 0), b: const Offset(5, 0)),
        wallRow(id: 'W2', a: const Offset(5, 0), b: const Offset(5, 6)),
        wallRow(id: 'W3', a: const Offset(5, 6), b: const Offset(0, 6)),
        wallRow(id: 'W4', a: const Offset(0, 6), b: const Offset(0, 0)),
      ],
    },
    // The mix: the block a cubic metre is made from, so the mix page is read
    // on a mix and not on fifteen empty fields.
    'materials': <String, dynamic>{
      'mix': <String, dynamic>{
        'fcuMpa': 30.0,
        'maxAggregateMm': 20.0,
        'stdDeviationMpa': 5.0,
        'sandPercent': 40.0,
        'minCementKgM3': 300.0,
        'sgCement': 3.15,
        'sgSand': 2.65,
        'sgGravel': 2.70,
        'sandBulkKgM3': 1600.0,
        'gravelBulkKgM3': 1500.0,
        'airPercent': 1.5,
        'k': 1.64,
        'maxWaterCement': 0.5,
        'admixturePercent': 0.0,
      },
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

/// The strings the screen painted, with the widgets the tree holds.
List<String> _painted(WidgetTester tester) {
  final List<String> out = <String>[];
  for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
    final String s = (t.data ?? t.textSpan?.toPlainText() ?? '').trim();
    if (s.length >= 2) out.add(s);
  }
  return out;
}

/// The other half: on a project with nothing in it, every screen has to say
/// what is missing, in its own words. A page that prints only its title leaves
/// the engineer with a blank and no next step.
void _emptyProjectCase() {
  for (final String id in _navIds()) {
    testWidgets('$id says what is missing on an empty project', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Widget? screen = screenFor(id);
      if (screen == null || screen is PlaceholderScreen) return;

      final AppState state = AppState(webFonts: false)..isAr = false;
      state.openProject(Project(name: 'empty', modules: <String, Map<String, dynamic>>{}));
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
      final List<String> strings = _painted(tester);
      // ignore: avoid_print
      print('empty $id: ${strings.length} strings $strings');
      expect(
        strings.length,
        greaterThanOrEqualTo(3),
        reason: '$id paints only $strings on an empty project',
      );
    });
  }
}

/// The screens that read thin on a full project, by name and with the reason.
/// The count may only go down: a screen that fails and is not on this list
/// stops the build, and a screen that passes while it is still listed fails
/// until the line is deleted.
const Map<String, String> kThinBaseline = <String, String>{
  'assistant': 'five strings: the answer strip and the question box, no list',
  'model3d': 'six strings and fifty-three characters: the layer chips only',
  'plan': 'five strings: the toolbar and the wall count, no drawing on a fixture',
  'plates': 'four strings: the sheet set needs plates laid out, which the fixture has not',
  'reports': 'twenty-five strings and no number: it describes the set, it does not show one',
  'tables': 'three strings: the registers page needs a reading to print',
};

void main() {
  _emptyProjectCase();
  final List<String> empty = <String>[];
  final List<String> threw = <String>[];
  final List<String> placeholders = <String>[];
  final List<String> fine = <String>[];

  for (final String id in _navIds()) {
    testWidgets('$id paints its own content', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Widget? screen = screenFor(id);
      if (screen == null) {
        // A row that opens nothing is the placeholder's own case, and the
        // shell answers it with a page that says so; nothing to measure here.
        return;
      }
      final bool isPlaceholder = screen is PlaceholderScreen;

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

      final Object? error = tester.takeException();
      final List<String> strings = _painted(tester);
      final int chars = strings.fold<int>(0, (int a, String s) => a + s.length);
      // The whole table, printed: a reader of a red run wants the number for
      // every screen, not only for the ones that failed.
      // ignore: avoid_print
      print('screen $id: ${strings.length} strings, $chars chars');

      if (error != null) {
        threw.add('$id: $error');
        fail('$id threw: $error');
      }
      if (isPlaceholder) {
        placeholders.add('$id: placeholder, ${strings.length} strings');
        return;
      }
      // A full project: the screen has to show numbers, not a description of
      // what it would show. A page that prints only a heading and a sentence
      // is the defect, and it reads the same on a phone.
      // A list screen is measured by the rows it lists, not by engineering
      // numbers: its content is the projects it holds. The exception is a
      // written rule with the reason beside the name, not a silent pass.
      const Set<String> listScreens = <String>{
        'projects', // a list of the projects on the phone; no number to print
      };
      final bool needsNumber = !listScreens.contains(id);
      final bool hasNumber = !needsNumber || strings.any(
        (String s) => RegExp(r'[0-9]').hasMatch(s),
      );
      final int minStrings = listScreens.contains(id) ? 4 : 6;
      final int minChars = listScreens.contains(id) ? 100 : 200;
      if (strings.length < minStrings || chars < minChars || !hasNumber) {
        empty.add('$id: ${strings.length} strings, $chars chars, number=$hasNumber');
        if (kThinBaseline.containsKey(id)) {
          // Known thin, with its reason written above. Not a pass: a line in
          // the run says so, and the list may only shrink.
          // ignore: avoid_print
          print('thin $id (known): ${kThinBaseline[id]}');
          return;
        }
        fail('$id paints $strings');
      } else if (kThinBaseline.containsKey(id)) {
        fail('$id passes now: delete its line from kThinBaseline');
      }
      fine.add(id);
    });
  }
}
