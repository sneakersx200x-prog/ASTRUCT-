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

    // Floors and bays: both absent from the project.
    expect(find.text('Not computed'), findsNWidgets(2));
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

    expect(find.text('3'), findsOneWidget);
    expect(find.text('3 \u00d7 2'), findsOneWidget);
    expect(find.text('Not computed'), findsNothing);
  });

  // The card lists the rows the sidebar carries, and counts them.
  //
  // It listed `kScreens` - the old tree's twenty-one names - and printed
  // "13 / 21 connected - 8 Not in this build" on the first screen a reader
  // opens, while the sidebar beside it held rows that all open a page. The words
  // "Not in this build" were true of a name this app has no row for ('settings',
  // 'design_system') and false of a page that exists ('footings', printed
  // missing because the old list spells it 'footing'). The card asks the nav
  // now, so a row that opens nothing is a row that is not in the nav at all.
  testWidgets('the card lists the rows the sidebar carries, and counts none',
      (WidgetTester tester) async {
    final AppState app = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    await tester.pumpWidget(_host(app));
    await tester.pump();

    // No fraction and no badge: the rows are the answer, and a number beside a
    // list is a second answer that can drift from it. 'Connected' went with the
    // counter - every row opens its screen, so saying so on each row is a word
    // the reader stops reading.
    expect(find.text('Not in this build'), findsNothing);
    expect(find.text('Connected'), findsNothing);
    for (final NavItem i in Nav.all) {
      // 'Projects' also names the open-project card's own button, so the row
      // is one of at least one rather than the only one.
      expect(find.text(i.label(false)), findsWidgets,
          reason: '${i.id} is a row of the sidebar and not on the card');
    }
  });
}
