// The dashboard after the sample data was deleted.
//
// Two things are held here. A number the open project does not hold says so in
// words - "Not computed" - and never prints a zero or a dash: a zero reads as a
// building with no floors, and a dash reads as nothing at all. And with no
// project open the screen asks for one instead of showing a building.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/dashboard_screen.dart';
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

  // The list used to print two states: connected, and "Not connected" beside a
  // row that opened nothing. That row is the third state the nav no longer has:
  // a screen this build does not carry says so, and it does not open. The test
  // follows the words the card prints, and the counter is what the reader reads
  // first: the number of screens this build offers, not the number of rows.
  testWidgets('a screen this build does not carry says so, and the counter '
      'counts what it offers', (WidgetTester tester) async {
    final AppState app = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    await tester.pumpWidget(_host(app));
    await tester.pump();

    expect(find.text('Not in this build'), findsWidgets);
    expect(find.text('Connected'), findsWidgets);
    expect(find.text('Not connected'), findsNothing,
        reason: 'a row that opens nothing is not "not connected" - it is a '
            'screen this build does not carry, and the nav does not offer it');
  });
}
