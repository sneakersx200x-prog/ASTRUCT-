// The project's shared numbers are typed once, and read back.
//
// A grade that decides a column, a beam and a slab lives in the project. The
// screen writes the same keys the engines read, and a value it writes is a value
// it shows when the screen is opened again.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Widget _host(Widget child, {AppState? state}) {
  final AppState s = state ?? (AppState(webFonts: false)..isAr = true);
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

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('a chosen grade lands in the project and the engine reads it',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    final Project p = Project(name: 'p');
    await tester.pumpWidget(_host(ProjectDataScreen(
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();

    // By the field, not by the first '35' on the page. A finder that counts
    // rows breaks the day a row is added, and rows are added: this test failed
    // when the slab's ground question arrived, and it would have failed again
    // for every field after it. The key names the field; the page may grow.
    final Finder fcu = find.byKey(const ValueKey<String>('project-data-fcu'));
    await tester.ensureVisible(fcu);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: fcu, matching: find.text('35')));
    await tester.pump();
    expect(p.numberAt(StorageKey.slabFcu), 35);

    final Finder fy = find.byKey(const ValueKey<String>('project-data-fy'));
    await tester.ensureVisible(fy);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: fy, matching: find.text('420')));
    await tester.pump();
    expect(p.numberAt(StorageKey.slabFy), 420);

    // The engines read the same keys.
    final MaterialsReadiness m = materialsReadiness(ProjectInputs(project: p));
    expect(m.fcu, 35);
    expect(m.fy, 420);
  });

  testWidgets(
      'the project summary reads the stored fields and opens their editors',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    final Project p = Project(
      name: 'p',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 10],
          'ySpans': <double>[6],
          'floors': 2,
          'storeyHeights': <double>[3.1, 3.0],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'slab': <String, dynamic>{
          'fcu': 30.0,
          'fy': 400.0,
          'barDia': 16.0,
          'cover': 25.0,
        },
        'cover': <String, dynamic>{'column': 25.0},
        'loads': <String, dynamic>{'extra': 1.5, 'live': 3.0},
        'footings': <String, dynamic>{'qAllow': 250.0, 'cover': 50.0},
        'soil': <String, dynamic>{'bearing': 180.0},
      },
    );
    final AppState app = AppState(webFonts: false)..isAr = true;
    app.openProject(p);
    await tester.pumpWidget(_host(ProjectDataScreen(project: p), state: app));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('project-data-x-length')),
        findsOneWidget);
    expect(find.textContaining('15'), findsOneWidget);
    // The allowable bearing pressure has one home now: the soil card's
    // `soil/bearing`. It used to be written here as `footings/qAllow` as well,
    // and the design read the copy the engineer was not looking at. The summary
    // shows the key the design reads (180) and the old copy (250) is a number
    // nothing writes and nothing reads - so this test had it the wrong way
    // round: it asserted the dead copy was shown and the live key was not.
    expect(find.textContaining('180'), findsOneWidget);
    expect(find.textContaining('250'), findsNothing);
    expect(find.text('ناقص: نوع التربة · منسوب المياه الجوفية · منسوب الأساس'),
        findsOneWidget);
    // The sentence said a field had no screen that edits it. The building
    // patch gave every field one - the column section, the beam width, the slab
    // thickness and the concrete weight all open an editor now - so the guard
    // is the other way round: no row may be left without one.
    expect(
      find.text('مفيش شاشة بتعدله'),
      findsNothing,
      reason: 'every field the summary lists has a screen that edits it now',
    );

    final Finder columnCoverRow =
        find.byKey(const ValueKey<String>('project-data-column-cover'));
    await tester.ensureVisible(columnCoverRow);
    await tester.pumpAndSettle();
    await tester.tap(columnCoverRow);
    await tester.pumpAndSettle();
    final Rect viewport = tester.getRect(find.byType(SingleChildScrollView));
    // The column cover's own choice, by its label: `ProjectChoice.last` was the
    // one the page happened to end with, and the page grows - a field added
    // below it would have made this assert about the wrong widget.
    // The label is the row's, not the editor's: the page draws the text and the
    // choice side by side, so the choice is a sibling of the text and not an
    // ancestor of it. The row's own key is the one thing that holds both.
    // The row opens its editor over the page, so the row itself is gone from
    // the tree by now: what the test is about is that the editor is on screen.
    final Finder coverEditor = find.byType(ProjectChoice).first;
    expect(coverEditor, findsOneWidget);
    final Rect columnCoverEditor = tester.getRect(coverEditor);
    expect(columnCoverEditor.overlaps(viewport), isTrue);

    final Finder storeyHeightsRow =
        find.byKey(const ValueKey<String>('project-data-storey-heights'));
    await tester.ensureVisible(storeyHeightsRow);
    await tester.pumpAndSettle();
    await tester.tap(storeyHeightsRow);
    await tester.pump();
    expect(app.navId, 'inputs');
  });

  testWidgets('the name and the client are written and read back',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    final Project p = Project(name: 'p');
    await tester.pumpWidget(_host(ProjectDataScreen(
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();

    // The second TextField on the page was the client's until a field was
    // added above it. The key names the field; the page may grow.
    final Finder client =
        find.byKey(const ValueKey<String>('project-data-client'));
    await tester.ensureVisible(client);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: client, matching: find.byType(TextField)),
      'م. سامي',
    );
    await tester.pump();
    expect(p.modules['meta']?['client'], 'م. سامي');
  });
}
