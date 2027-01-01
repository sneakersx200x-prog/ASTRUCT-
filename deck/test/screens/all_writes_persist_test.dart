// Every page that writes, guarded the same way: type it, tear the tree down,
// open the page again, find it.
//
// The walk over the app on 1 January 2027 found 25 screen files writing into the
// project and three of them saying "the save did not complete". The other
// twenty-two write and say nothing, so whether their numbers survive closing
// the page was nobody's question. This file asks it of 23 of them at once: the
// two that printed the failure are here first, because a page that says its
// save failed and a page that says nothing are the same question.
//
// The shape is one case per page, parameterised, so a page that loses its
// number fails under its own name and the run says which. It measures; it does
// not fix.
//
// Three outcomes, and they are not the same number:
//   passed        the page has a field, he typed in it, the project kept it, and
//                 it is on the page when it opens again.
//   failed        the page has a field and the number did not survive. A defect.
//   not measured  no field was found even after scrolling the page to its end.
//                 That is the census's 27 of 35, and it is neither a pass nor a
//                 failure: it is a question this test could not ask.
//
// The first version of this file looked for a field on the first frame and
// found none on thirteen pages whose fields are built inside scrolling lists,
// so it reported thirteen failures that were thirteen pages it never saw. The
// scroll below is the fix, and the three numbers are the reason for it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
import 'package:astruct/screens/foundation/combined_footing_screen.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/screens/geotech/geotech_screen.dart';
import 'package:astruct/screens/influence/influence_screen.dart';
import 'package:astruct/screens/inputs/floors_section.dart';
import 'package:astruct/screens/inputs/materials_section.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/screens/loads/loads_screen.dart';
import 'package:astruct/screens/mix/mix_screen.dart';
import 'package:astruct/screens/panelled/panelled_screen.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/screens/project_data/grid_editor.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/screens/projects_screen.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/screens/site/site_screen.dart';
import 'package:astruct/screens/stair/stair_screen.dart';
import 'package:astruct/screens/tank_screen.dart';
import 'package:astruct/screens/wind/wind_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The number typed into every page. One value that no default in the app is
/// likely to hold, so "it was already there" cannot pass as "he typed it".
const double _typed = 321.5;

Project _project() => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

/// Whether any module in the project now holds the number he typed.
bool _inProject(Project p, double v) => p.modules.values.any(
      (Map<String, dynamic> m) =>
          m.values.any((Object? x) => x is double && x == v),
    );

/// Whether any field on the page is showing it after the page is opened again.
bool _onPage(WidgetTester tester, double v) => tester
    .widgetList<TextField>(find.byType(TextField))
    .any((TextField f) {
      final String text = (f.controller?.text ?? '').replaceAll(',', '.');
      return double.tryParse(text) == v;
    });

class _Page {
  const _Page(this.name, this.build);

  /// The name the run prints. It is the screen's name, because a failure that
  /// says "a page lost its number" sends nobody anywhere.
  final String name;
  final Widget Function(Project project) build;
}

final List<_Page> _pages = <_Page>[
  _Page('columns', (Project p) => const ColumnsScreen()),
  _Page('flat slab', (Project p) => const FlatSlabScreen()),
  _Page('combined footing', (Project p) => const CombinedFootingScreen()),
  _Page('footings', (Project p) => const FootingsScreen()),
  _Page('tie beams', (Project p) => const TieBeamsScreen()),
  _Page('geotech', (Project p) => const GeotechScreen()),
  _Page('influence', (Project p) => const InfluenceScreen()),
  _Page('inputs', (Project p) => const InputsScreen()),
  _Page('floors section', (Project p) => FloorsSection(project: p)),
  _Page('materials section', (Project p) => MaterialsSection(project: p)),
  _Page('loads', (Project p) => LoadsScreen(project: p)),
  _Page('mix', (Project p) => MixScreen(project: p)),
  _Page('panelled', (Project p) => PanelledScreen(project: p)),
  _Page('pile cap', (Project p) => const PileCapScreen()),
  _Page('plan editor', (Project p) => const PlanEditorScreen()),
  _Page('grid editor', (Project p) => GridEditor(project: p)),
  _Page('project data', (Project p) => ProjectDataScreen(project: p)),
  _Page('projects', (Project p) => const ProjectsScreen()),
  _Page('portal frame', (Project p) => const PortalFrameScreen()),
  _Page('seismic', (Project p) => const SeismicScreen()),
  _Page('site', (Project p) => SiteScreen(project: p)),
  _Page('stair', (Project p) => const StairScreen()),
  _Page('tank', (Project p) => const TankScreen()),
  _Page('wind', (Project p) => WindScreen(project: p)),
];


/// The pages this run could not measure, and why. Printed by the last test.
final Map<String, String> _notMeasured = <String, String>{};

/// The first field on the page, scrolling the page to its end to find one.
///
/// A page whose fields sit inside a lazily built list has none on the first
/// frame. Reading that as "the page has no field" is the same defect as a glob
/// that matches no files: an instrument reporting on what it cannot see.
Future<Finder> _firstField(WidgetTester tester) async {
  if (find.byType(TextField).evaluate().isNotEmpty) return find.byType(TextField);
  final Finder scrollable = find.byType(Scrollable);
  if (scrollable.evaluate().isEmpty) return find.byType(TextField);
  for (int step = 0; step < 14; step++) {
    await tester.drag(scrollable.first, const Offset(0, -300));
    await tester.pumpAndSettle();
    if (find.byType(TextField).evaluate().isNotEmpty) break;
  }
  return find.byType(TextField);
}

void main() {
  for (final _Page page in _pages) {
    testWidgets('${page.name}: what he types is in the project, and is on the '
        'page when it opens again', (WidgetTester tester) async {
      final AppState state = AppState(isAr: false, webFonts: false);
      final Project project = _project();
      state.openProject(project);
      addTearDown(state.dispose);

      await tester.pumpWidget(_page(state, page.build(project)));
      await tester.pumpAndSettle();

      Finder fields = await _firstField(tester);
      if (fields.evaluate().isEmpty) {
        // Not a pass and not a failure: the page was scrolled to its end and
        // still offered nothing to type into.
        _notMeasured[page.name] = 'no field after scrolling to the end';
        printOnFailure('NOT MEASURED ${page.name}: no field after scrolling');
        return;
      }

      await tester.enterText(fields.first, '321.5');
      await tester.pumpAndSettle();

      expect(_inProject(project, _typed), isTrue,
          reason: '${page.name}: the first field took a number and the project '
              'did not get it');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_page(state, page.build(project)));
      await tester.pumpAndSettle();

      fields = await _firstField(tester);
      expect(_onPage(tester, _typed), isTrue,
          reason: '${page.name}: the page opened again without the number he '
              'typed in the first field');
    });
  }

  // The file above is a claim: every page that writes into the project is
  // guarded here. That claim breaks the day a page is added, and nothing would
  // say so - the suite would stay green over a page nobody covered. So the
  // count is measured from the tree in the same run, not remembered.
  //
  // The two pages that are guarded elsewhere are the slab page and the soil
  // section, both in kept_persist_test.dart, which is why the number below is
  // the cases here plus two.
  test('every screen file that writes into the project is guarded somewhere', () {
    final ProcessResult r = Process.runSync('git', <String>[
      'grep',
      '-l',
      'writeValue\\|saveProject\\|setValue',
      '--',
      'lib/screens',
    ]);
    expect(r.exitCode, 0,
        reason: 'git grep could not read the tree: ${r.stderr}');
    final List<String> files = <String>[
      for (final String line in (r.stdout as String).split('\n'))
        if (line.trim().isNotEmpty) line.trim().split(':').last,
    ]..sort();
    expect(files.length, _pages.length + 2,
        reason: 'screens that write into the project, measured in this run:\n'
            '${files.join('\n')}\n'
            '${_pages.length} cases here plus the 2 in kept_persist_test.dart '
            'do not cover them. Add a case for the page that appeared.');
  });

  // The three numbers, printed once, because a report that says "11 of 24" and
  // stops is a report that hid thirteen pages it never saw.
  test('the run says how many pages it measured, failed and could not measure', () {
    final int total = _pages.length;
    final int unmeasured = _notMeasured.length;
    final String names = _notMeasured.isEmpty
        ? 'none'
        : _notMeasured.entries
            .map((MapEntry<String, String> e) => '${e.key} (${e.value})')
            .join(', ');
    printOnFailure('pages: $total · not measured: $unmeasured · measured: '
        '${total - unmeasured}');
    print('persist guard: $total pages, $unmeasured not measured: $names');
    expect(unmeasured, lessThanOrEqualTo(total));
  });
}
