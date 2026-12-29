// The two pages the sidebar offered and nothing opened.
//
// `reports` and `tables` were rows in the nav with no case in the router, so a
// tap found the placeholder. These hold the two things that make them real: a
// page that prints what it holds, and a state for the case where it holds
// nothing - no project, no register, no slab - with the reason and the step
// beside it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/code_register.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/reports/reports_screen.dart';
import 'package:astruct/screens/tables/tables_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(body: child),
      ),
    );

AppState _state(Project? p) {
  final AppState s = AppState(webFonts: false);
  if (p != null) s.openProject(p);
  return s;
}

/// Two rows of each register, in the shape the real files have: a header, a
/// separator and the data. The parser is proved against the real registers in
/// test/data/code_register_test.dart; here it is the page that is measured.
CodeRegister _register() => parseCodeRegister(
      tablesTsv: '4-10\t203\t(١٠-٤)\t4-65\t4-3-1-3-1\tp.4-65\tOK\tcells read\n'
          '2-25\t203\t(٢٥-٢)\t2-39\t2-3-4-4-1\tp.2-39\tUNREAD\tnot read yet\n',
      clauseMarkdown: '| address | item | page | printed | text | note | evidence |\n'
          '|---|---|---|---|---|---|---|\n'
          '| 6-4-7 | أ | ص.6-55 | — | minimum | مقروء | register |\n'
          '| 6-2-1-2 | — | ص.6-4 | — | one way | من قائمة المحتويات | index |\n',
      chapterFourTsv: '٢-١-٣-٤\t4-3-1-2\t4-63\tlimits\tمقروء-بالرقم\t400\t900 crop\n',
    );

Project _project({bool withSlab = false}) => Project(
      name: 'R',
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
        if (withSlab)
          'slab': <String, dynamic>{
            'fcu': 30.0,
            'fy': 420.0,
            'cover': 25.0,
            'barDia': 12.0,
            'thickness': 140.0,
            'spanM': 4.0,
            'otherSpanM': 5.0,
            'wu': 12.0,
            'continuity': 1.0,
          },
      },
    );

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the code tables page prints the registers it was given',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = _state(null);
    addTearDown(state.dispose);

    await tester.pumpWidget(
        _host(state, TablesScreen(register: _register())));
    await tester.pump();

    expect(find.text('THE CODE TABLES'), findsOneWidget);
    expect(find.text('Table 4-10'), findsOneWidget);
    expect(find.text('Table 2-25'), findsOneWidget);
    // The unread row is on the page, and it says so: a list that held only the
    // read rows would answer the reader's question with a shorter list.
    expect(find.text('the register holds no state'), findsWidgets);
    expect(find.text('read on the page'), findsWidgets);

    // The filter takes the unread table away and leaves the read one.
    await tester.tap(find.text('not read on the page'));
    await tester.pump();
    expect(find.text('Table 2-25'), findsOneWidget);
    expect(find.text('Table 4-10'), findsNothing);
  });

  testWidgets('a register that could not be read says so and says what to do',
      (WidgetTester tester) async {
    final AppState state = _state(null);
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(
      state,
      TablesScreen(loader: () async => throw StateError('asset missing')),
    ));
    await tester.pump();

    expect(find.text('the registers could not be read'), findsOneWidget);
    expect(find.textContaining('asset missing'), findsOneWidget);
    expect(find.textContaining('Step:'), findsOneWidget);
  });

  testWidgets('reports with no project states the reason and the step',
      (WidgetTester tester) async {
    final AppState state = _state(null);
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(state, const ReportsScreen()));
    await tester.pump();

    expect(find.text('no project is open, so there is nothing to report'),
        findsOneWidget);
    expect(find.textContaining('Step: open a project'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('a project with no slab section makes no report, and says why',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = _state(_project());
    addTearDown(state.dispose);

    await tester.pumpWidget(_host(state, const ReportsScreen()));
    await tester.pump();

    expect(find.text('Slab sheet'), findsOneWidget);
    expect(find.text('not in the set'), findsWidgets);
    // The reason is the root cause and the step: the project holds no slab
    // section, and the line says which screen makes one. A reason that said
    // "the set refuses to print a cover over no sheets" was the resulting
    // state, not the cause, and left the reader with nothing to do.
    expect(find.textContaining('Step: open Slabs'), findsWidgets);
    expect(
      find.textContaining('the project holds no slab section yet').evaluate().length +
          find.textContaining('the project does not hold these yet').evaluate().length,
      1,
    );
    final FilledButton button =
        tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull,
        reason: 'a set that would be a cover over no sheets must not be '
            'offered as a button that works');
  });

  testWidgets('a project the set can print offers the button', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = _state(_project(withSlab: true));
    addTearDown(state.dispose);

    await tester.pumpWidget(_host(state, const ReportsScreen()));
    await tester.pump();

    expect(find.text('in the set'), findsWidgets);
    final FilledButton button =
        tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNotNull);
  });
}
