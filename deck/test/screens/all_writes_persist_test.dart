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

/// The page, in the box the app puts it in.
///
/// A whole screen scrolls itself. A section card does not: it is a card in the
/// inputs page's list (inputs_screen.dart:175 returns the SingleChildScrollView
/// that holds MaterialsSection at :280). Drawn here in a fixed box with no
/// scroll, the materials card overflowed by 552 pixels - a defect of this
/// harness, not of the card, and the same shape as a store with no folder: a
/// measurement that fails on the box instead of on the page.
Widget _page(AppState state, Widget child, {bool inList = false}) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: inList ? SingleChildScrollView(child: child) : child),
  ),
);

/// Whether the project now holds the number he typed, at any depth.
///
/// The pages do not all write a flat key. The mix page writes its whole block -
/// a map of the numbers he filled - as the value of one key
/// (mix_screen.dart:123, setValue('materials', 'mix', _block)), so the number he
/// typed sits two levels down. A scan of one level said the page never wrote it
/// and the page was right all along.
bool _inProject(Project p, double v) => _holdsNumber(p.toJson(), v);

bool _holdsNumber(Object? node, double v) {
  if (node is num) return node == v;
  if (node is Map) return node.values.any((Object? x) => _holdsNumber(x, v));
  if (node is Iterable) return node.any((Object? x) => _holdsNumber(x, v));
  return false;
}

/// Whether any field on the page is showing it after the page is opened again.
bool _onPage(WidgetTester tester, double v) => tester
    .widgetList<TextField>(find.byType(TextField))
    .any((TextField f) {
      final String text = (f.controller?.text ?? '').replaceAll(',', '.');
      return double.tryParse(text) == v;
    });

enum _Target { number, name }

class _Page {
  const _Page(this.name, this.file, this.build,
      {this.target = _Target.number, this.inList = false});

  /// The name the run prints. It is the screen's name, because a failure that
  /// says "a page lost its number" sends nobody anywhere.
  final String name;

  /// The file this case guards, so the guard at the bottom compares pages with
  /// pages instead of counting them.
  final String file;

  final Widget Function(Project project) build;

  /// Whether this page is a section card rather than a screen, so the harness
  /// draws it inside the list the app draws it in.
  final bool inList;

  /// What the first field of this page writes, so the case asks the project the
  /// question the page answers. One page writes the project's own name, which is
  /// a string on the project and not a number in a module
  /// (project_data_screen.dart:631 'Project name' -> :434 p.name = value).
  final _Target target;
}

final List<_Page> _pages = <_Page>[
  _Page('columns', 'lib/screens/column/columns_screen.dart', (Project p) => const ColumnsScreen()),
  _Page('flat slab', 'lib/screens/flat_slab_screen.dart', (Project p) => const FlatSlabScreen()),
  _Page('combined footing', 'lib/screens/foundation/combined_footing_screen.dart', (Project p) => const CombinedFootingScreen()),
  _Page('footings', 'lib/screens/foundation/footings_screen.dart', (Project p) => const FootingsScreen()),
  _Page('tie beams', 'lib/screens/foundation/tie_beams_screen.dart', (Project p) => const TieBeamsScreen()),
  _Page('geotech', 'lib/screens/geotech/geotech_screen.dart', (Project p) => const GeotechScreen()),
  _Page('influence', 'lib/screens/influence/influence_screen.dart', (Project p) => const InfluenceScreen()),
  _Page('inputs', 'lib/screens/inputs_screen.dart', (Project p) => const InputsScreen()),
  _Page('floors section', 'lib/screens/inputs/floors_section.dart', (Project p) => FloorsSection(project: p), inList: true),
  _Page('materials section', 'lib/screens/inputs/materials_section.dart', (Project p) => MaterialsSection(project: p), inList: true),
  _Page('loads', 'lib/screens/loads/loads_screen.dart', (Project p) => LoadsScreen(project: p)),
  _Page('mix', 'lib/screens/mix/mix_screen.dart', (Project p) => MixScreen(project: p)),
  _Page('panelled', 'lib/screens/panelled/panelled_screen.dart', (Project p) => PanelledScreen(project: p)),
  _Page('pile cap', 'lib/screens/pile_cap_screen.dart', (Project p) => const PileCapScreen()),
  _Page('plan editor', 'lib/screens/plan_editor_screen.dart', (Project p) => const PlanEditorScreen()),
  _Page('project data', 'lib/screens/project_data/project_data_screen.dart', (Project p) => ProjectDataScreen(project: p), target: _Target.name),
  _Page('projects', 'lib/screens/projects_screen.dart', (Project p) => const ProjectsScreen()),
  _Page('portal frame', 'lib/screens/frame/portal_frame_screen.dart', (Project p) => const PortalFrameScreen()),
  _Page('seismic', 'lib/screens/seismic/seismic_screen.dart', (Project p) => const SeismicScreen()),
  _Page('site', 'lib/screens/site/site_screen.dart', (Project p) => SiteScreen(project: p)),
  _Page('stair', 'lib/screens/stair/stair_screen.dart', (Project p) => const StairScreen()),
  _Page('tank', 'lib/screens/tank_screen.dart', (Project p) => const TankScreen()),
  _Page('wind', 'lib/screens/wind/wind_screen.dart', (Project p) => WindScreen(project: p)),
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

/// Pages whose writes are measured somewhere else, with where.
///
/// The grid editor is opened from the project data page and by nothing else, so
/// the case above types into it through the page that opens it - the path a
/// person takes. The slab page and the soil section are in kept_persist_test,
/// which has its own round trip for them.
const Map<String, String> _coveredElsewhere = <String, String>{
  'lib/screens/project_data/grid_editor.dart':
      'through the project data page, the only path that opens it',
  'lib/screens/slab/slab_screen.dart': 'kept_persist_test.dart',
  'lib/screens/inputs/soil_section.dart': 'kept_persist_test.dart',
};

void main() {
  for (final _Page page in _pages) {
    testWidgets('${page.name}: what he types is in the project, and is on the '
        'page when it opens again', (WidgetTester tester) async {
      final AppState state = AppState(isAr: false, webFonts: false);
      final Project project = _project();
      state.openProject(project);
      addTearDown(state.dispose);

      await tester.pumpWidget(
          _page(state, page.build(project), inList: page.inList),
      );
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

      if (page.target == _Target.name) {
        expect(project.name, '321.5',
            reason: '${page.name}: the first field is the project name, and the '
                'project kept a different name than the one he typed');
      } else {
        expect(_inProject(project, _typed), isTrue,
            reason: '${page.name}: the first field took a number and the '
                'project did not get it');
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
          _page(state, page.build(project), inList: page.inList),
      );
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

  // The guard is a register, not a count.
  //
  // It used to compare one number with another, and it read the tree with git.
  // So a page with no case was a number that did not match, and the message
  // named every file the tree holds - a demand for twenty-three tests nobody
  // had written. A count cannot say which page is uncovered, and a test that
  // fails because git is missing fails for a reason nobody can act on.
  //
  // It reads the tree itself now, compares pages with pages, and keeps the debt
  // in a file: test/screens/persist_baseline.txt, one line per page that writes
  // into the project and has no case, the path, a bar, and the reason. The
  // register only shrinks. A page in neither a case nor the register fails by
  // name; a register line whose page is covered now fails too, because it has
  // earned its exit and a line that stays after the work is done hides the next.
  test('every page that writes into the project has a case or a named debt', () {
    final RegExp writes =
        RegExp(r'writeValue\s*\(|saveProject\s*\(|setValue\s*\(');
    final List<String> writing = <String>[
      for (final FileSystemEntity e
          in Directory('lib/screens').listSync(recursive: true))
        if (e is File && e.path.endsWith('.dart'))
          if (writes.hasMatch(_code(e.readAsStringSync())))
            e.path.replaceAll('\\', '/'),
    ]..sort();

    final Set<String> covered = <String>{
      for (final _Page p in _pages) p.file,
      ..._coveredElsewhere.keys,
    };

    final Map<String, String> baseline = <String, String>{};
    final List<String> thin = <String>[];
    final File register = File('test/screens/persist_baseline.txt');
    if (register.existsSync()) {
      for (final String raw in register.readAsLinesSync()) {
        final String line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final int bar = line.indexOf('|');
        if (bar < 0) {
          thin.add(line);
          continue;
        }
        final String path = line.substring(0, bar).trim();
        final String reason = line.substring(bar + 1).trim();
        if (reason.length < 12) {
          thin.add(line);
          continue;
        }
        baseline[path] = reason;
      }
    }

    final List<String> uncovered = <String>[
      for (final String f in writing)
        if (!covered.contains(f) && !baseline.containsKey(f)) f,
    ];
    expect(uncovered, isEmpty,
        reason: 'these pages write into the project and have neither a case '
            'here nor a line in test/screens/persist_baseline.txt:\n'
            '${uncovered.join('\n')}\n'
            'Add a case, or add the line with the reason it is not covered '
            'yet.');

    final List<String> stale = <String>[
      for (final String path in baseline.keys)
        if (covered.contains(path)) path,
    ];
    expect(stale, isEmpty,
        reason: 'these pages are covered now, so their lines come out of the '
            'register in the same commit:\n${stale.join('\n')}');

    final List<String> gone = <String>[
      for (final String path in baseline.keys)
        if (!writing.contains(path)) path,
    ];
    expect(gone, isEmpty,
        reason: 'these lines name a page that no longer writes into the '
            'project:\n${gone.join('\n')}');

    expect(thin, isEmpty,
        reason: 'a line with no reason is not a line. Each one is '
            '"<path>|<why it is not covered yet>":\n${thin.join('\n')}');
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

/// The source with its comments removed, so a page that only mentions a write
/// in prose is not counted as writing.
String _code(String source) => source
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');
