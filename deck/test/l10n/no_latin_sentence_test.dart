// An Arabic screen shows no English sentence, whatever its source.
//
// The beams list printed '0.0 line grid on X, along' - a string the engine built
// for a log, handed straight to a Text. The dictionary guard did not see it,
// because it never went through tr(): the guard was watching the door and the
// sentence came in through the window.
//
// This walks the rendered tree instead of the source. Every Text on a screen is
// read, and a run of three or more Latin words is a sentence, not a symbol.
// Units, symbols and element names are allowed: kN, MPa, mm, m², Φ16, S1, C5,
// X2. Everything else has to be Arabic, or it fails here with the sentence
// printed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/screens/columns/columns_screen.dart';
import 'package:astruct/screens/plan/plan_screen.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/widgets/beam_section_drawing.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

Project _project() => Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
  'model': <String, dynamic>{
    'xSpans': <double>[5, 5, 5],
    'ySpans': <double>[6, 6],
    'floors': 5,
    'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
    'columnSideM': 0.5,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
  },
  'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0, 'barDia': 16.0, 'cover': 20.0, 'thickness': 140.0},
  'cover': <String, dynamic>{'column': 25.0},
});

BuildingModel _model() => BuildingModel(
  xSpans: <double>[5, 5, 5],
  ySpans: <double>[6, 6],
  floors: 5,
  storeyHeightM: 3.1,
  storeyHeights: <double>[3.1, 3.1, 3.1, 3.1, 3.1],
  columnSideM: 0.5,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
  inputs: ProjectInputs(project: _project()),
);

/// Three Latin words in a row, and none of them a symbol.
final RegExp _latinSentence = RegExp(r'(?:[A-Za-z]{2,}\s+){2,}[A-Za-z]{2,}');

/// The words a screen is allowed to carry in Latin: units, symbols, names.
final Set<String> _allowed = <String>{
  'kN', 'kN/m', 'kN·m', 'MPa', 'mm', 'cm', 'm', 'm²', 'm³', 'kg', '%',
};

List<String> _sentences(WidgetTester tester) {
  final List<String> out = <String>[];
  for (final Element e in find.byType(Text).evaluate()) {
    final Text t = e.widget as Text;
    final String? data = t.data;
    if (data == null || data.isEmpty) continue;
    if (_latinSentence.hasMatch(data)) out.add(data);
  }
  return out;
}

Future<void> _check(WidgetTester tester, Widget screen, String name) async {
  await tester.binding.setSurfaceSize(const Size(390, 4200));
  await tester.pumpWidget(_host(screen));
  await tester.pump();
  final List<String> found = _sentences(tester);
  expect(found, isEmpty, reason: '$name shows an English sentence: $found');
}

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('the plan screen carries no English sentence', (WidgetTester tester) async {
    await _check(tester, PlanScreen(model: _model(), project: _project()), 'plan');
  });

  testWidgets('the beams screen carries no English sentence', (WidgetTester tester) async {
    await _check(tester, BeamsScreen(model: _model()), 'beams');
  });

  testWidgets('the columns screen carries no English sentence', (WidgetTester tester) async {
    await _check(tester, ColumnsScreen(model: _model()), 'columns');
  });

  testWidgets('the slab screen carries no English sentence', (WidgetTester tester) async {
    await _check(tester, SlabScreen(project: _project()), 'slab');
  });

  testWidgets('the project data screen carries no English sentence', (WidgetTester tester) async {
    await _check(tester, ProjectDataScreen(project: _project()), 'project data');
  });

  testWidgets('every screen in the navigation carries no English sentence',
      (WidgetTester tester) async {
    // All nineteen, in one loop: a screen added to the navigation is covered
    // without a new test, and a sentence that reaches one of them fails here.
    final Set<String> ids = <String>{};
    for (final NavGroup g in Nav.groups) {
      for (final NavItem i in g.items) {
        ids.add(i.id);
      }
    }
    final List<String> found = <String>[];
    for (final String id in ids.toList()..sort()) {
      final AppState state = AppState(webFonts: false, isAr: true)..navId = id;
      // The same surface the 360 test uses, and a layout exception is taken and
      // dropped: this test is about words, and the overflow it would otherwise
      // report belongs to another test.
      await tester.binding.setSurfaceSize(const Size(360, 780));
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const AppShell(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      tester.takeException();
      for (final String t in _sentences(tester)) {
        found.add('$id: $t');
      }
      state.dispose();
    }
    expect(found, isEmpty, reason: 'these screens show an English sentence');
  });

  test('the words a painter draws are Arabic too', () {
    // A painter's text is not a Text, so the tree walk above cannot see it.
    final List<String> drawn = beamSectionLabelsForTest();
    expect(drawn, isNotEmpty);
    for (final String line in drawn) {
      expect(_latinSentence.hasMatch(line), isFalse, reason: 'painter drew: $line');
    }
  });

  test('the allow list is units and symbols, not words', () {
    for (final String w in _allowed) {
      expect(w.length, lessThan(6), reason: '$w is a word, not a symbol');
    }
  });
}
