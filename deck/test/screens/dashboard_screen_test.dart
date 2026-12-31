// The dashboard after the sample data was deleted.
//
// Two things are held here. A number the open project does not hold says so in
// words - "Not computed" - and never prints a zero or a dash: a zero reads as a
// building with no floors, and a dash reads as nothing at all. And with no
// project open the screen asks for one instead of showing a building.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState state) => AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: DashboardScreen()),
      ),
    );

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('astruct-dashboard-test');
  });

  tearDown(() async {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  setUpAll(() => useLanguageForSession('en'));

  testWidgets('no project open: the dashboard asks for one and prints no number',
      (WidgetTester tester) async {
    final AppState app = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    await tester.pumpWidget(_host(app));
    await tester.pump();

    expect(find.text('No project open'), findsOneWidget);
    expect(find.text('Open a project to see its numbers'), findsOneWidget);
    expect(find.text('Not computed'), findsNothing);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('a project with nothing entered says Not computed, not zero',
      (WidgetTester tester) async {
    final AppState app = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    app.openProject(Project(name: 'Villa', modules: <String, Map<String, dynamic>>{}));
    await tester.pumpWidget(_host(app));
    await tester.pump();

    // The required-inputs card is the first thing on the page - he asked for it
    // on 30 December - so the project's own numbers are under it and a page
    // that has only been pumped once has not built them. The page is scrolled to
    // them the way a reader scrolls, instead of the assertion being relaxed to
    // whatever happens to be on the first screenful.
    await tester.scrollUntilVisible(find.text('Floors'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();

    // Floors and bays: both absent from the project.
    // The page names every number it has not got: the two spans, the plan, the
    // floors and the three member counts. None of them prints a zero.
    expect(find.text('Not computed'), findsWidgets);
    expect(find.text('0 \u00d7 0'), findsNothing);
    expect(find.text('\u2014'), findsNothing);
  });

  testWidgets('the numbers the project holds are the numbers printed',
      (WidgetTester tester) async {
    final AppState app = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    app.openProject(Project(
      name: 'Villa',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'floors': 3,
          'xSpans': <double>[4, 4, 4],
          'ySpans': <double>[5, 5],
        },
      },
    ));
    await tester.pumpWidget(_host(app));
    await tester.pump();

    // The same scroll as above, for the same reason.
    await tester.scrollUntilVisible(find.text('Floors'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();

    // The numbers are the project's own, asked of the project: a literal 3 and
    // a literal 4.0 in the test would pass on a page that printed the fixture's
    // numbers after the engine had changed them.
    final Project p = app.project!;
    final int floors = p.maybeNumber('model', 'floors')!.toInt();
    final double spanX = p.numbers('model', 'xSpans', const <double>[]).first;
    final double spanY = p.numbers('model', 'ySpans', const <double>[]).first;
    expect(find.text('$floors'), findsWidgets, reason: 'the floors');
    expect(find.text(spanX.toStringAsFixed(1)), findsWidgets,
        reason: 'SPAN X, in large numbers');
    expect(find.text(spanY.toStringAsFixed(1)), findsWidgets,
        reason: 'SPAN Y, in large numbers');
  });

  // The grid on this page is the home, and its number is the app's.
  //
  // This assertion used to say `find.text('Screens')` finds nothing: the page
  // was the project's numbers, and the modules were a page of their own. On 31
  // December he said there is no home page - the tabs carry five doors and the
  // sidebar carries the rest, and neither is on the phone in front of him - so
  // the grid became the home's front door, and the sentence that said it is
  // absent now says the opposite.
  //
  // The number is not typed here. It is `Nav.all`, the list the shell itself
  // draws and routes, so a row added to the nav is a tile on this page with no
  // second edit, and a row deleted from it leaves with its tile. The grid used
  // to be measured against `kScreens` - the old tree's twenty-one names - and
  // printed "13 / 21 connected - 8 Not in this build" while the sidebar beside
  // it held rows that all open a page; that is why the count is asked of the
  // nav and of nothing else.
  testWidgets('the dashboard carries the project, and a door to every page',
      (WidgetTester tester) async {
    final AppState app = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    await tester.pumpWidget(_host(app));
    await tester.pump();
    // The grid sits under the project card: bring it into the viewport so the
    // list has built every tile before they are counted.
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pump();

    expect(find.text('Screens'), findsOneWidget,
        reason: 'the home page has no grid: the door to the other pages is gone');

    // One tile per row the app registers. `Nav.all` is that list; the page
    // draws it, so the two cannot disagree about how many pages there are.
    final Set<String> drawn = <String>{};
    for (final NavItem item in Nav.all) {
      if (find.text(item.label(false)).evaluate().isNotEmpty) drawn.add(item.id);
    }
    expect(drawn.length, Nav.all.length,
        reason: 'the grid draws ${drawn.length} of the ${Nav.all.length} rows '
            'the app registers: ${Nav.all.map((NavItem i) => i.id).toSet().difference(drawn)}');

    // The words the old counter printed are still gone: a row that opens
    // nothing is a row that is not in the nav at all.
    expect(find.text('Not in this build'), findsNothing);
    expect(find.text('Connected'), findsNothing);
  });
}
