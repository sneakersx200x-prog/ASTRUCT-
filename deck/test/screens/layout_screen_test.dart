// The layout page prints the grid the engine placed, and prints no number while
// an input the engine needs is missing.
//
// A grid placed on a thickness nobody entered is a grid about another building:
// the engine refuses that input rather than defaulting one, and this page prints
// the engine's own list of what it is waiting for instead of a plausible grid.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/layout/layout_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/site_geometry.dart';
import 'package:astruct/screens/layout/layout_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

Project _project({bool withLoadsAndGrades = true}) => Project(
  name: 'L',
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
    if (withLoadsAndGrades) ...<String, Map<String, dynamic>>{
      'loads': <String, dynamic>{'live': 3.0},
      'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    },
  },
);

Widget _host(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: const Scaffold(body: LayoutScreen()),
  ),
);

/// The suggestion the page has to be showing, computed here from the same plot
/// and the same numbers the page reads out of the project.
LayoutSuggestion? _expected() {
  final SiteGeometry? site =
      SiteGeometry.of(SiteModel.rectangle(widthM: 10, depthM: 12));
  if (site == null) return null;
  return suggestColumnLayout(
    SiteInput(
      boundary: site.buildable,
      floors: 2,
      liveLoadKnm2: 3.0,
      slabThicknessMm: 140,
      fyMpa: 400,
      fcuMpa: 30,
      columnSideM: 0.5,
    ),
  );
}

void main() {
  // The page prints its words through the dictionary: the language is pinned
  // before the first pump so the test measures the screen and not the ambient
  // language.
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the grid prints the numbers the engine placed',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_host(state));
    await tester.pump();

    final LayoutSuggestion? s = _expected();
    expect(s, isNotNull, reason: 'the fixture is incomplete');
    if (s == null) return;

    // The page's own row, not a number retyped here: the engine's answer is
    // what has to be on it.
    expect(find.text('${s.columnCount}'), findsWidgets,
        reason: 'the column count is not on the page');
    expect(
      find.text(s.baysU.map((double b) => b.toStringAsFixed(2)).join(' × ')),
      findsWidgets,
      reason: 'the bays across x are not the engine\'s own',
    );
    expect(find.text(s.longestBayM.toStringAsFixed(2)), findsWidgets,
        reason: 'the longest bay is not on the page');
    // The governing panel's requirement, which is the thickest of the panels.
    expect(find.text(s.worstThicknessRequiredMm.toStringAsFixed(0)), findsWidgets,
        reason: 'the thickness the engine asked for is not on the page');
    // The reasons are below the grid and the panels, so the list has to be
    // scrolled to them: a row that was never built is not a row that is absent.
    await tester.scrollUntilVisible(
      find.text(tr('WHY')),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(tr('WHY')), findsOneWidget,
        reason: 'the reasons are not printed: the grid is shown without its rule');
  });

  testWidgets('a number nobody entered prints no grid at all',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project(withLoadsAndGrades: false));
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.textContaining(tr('not computed')), findsWidgets);
    // The engine names what it is waiting for, and the page prints its list.
    expect(find.textContaining(tr('Live load is missing.')), findsOneWidget);
    expect(find.textContaining(tr('Concrete grade fcu is missing.')), findsOneWidget);
    // The thickness the model holds is not one of them: the page is not printing
    // a blanket refusal over every row.
    expect(find.textContaining(tr('Slab thickness is missing.')), findsNothing);
    // No grid, so no bay row and no column count.
    expect(find.text(tr('Bays across x')), findsNothing);
    expect(find.text(tr('Longest bay')), findsNothing);
  });
}
