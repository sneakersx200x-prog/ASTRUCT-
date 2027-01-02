// The custom-grade field follows the project, like the chips beside it.
//
// It was seeded once in initState and never again, while build read the project
// live for the chip highlight: a project that changed while the page was open
// left the field on the old number and the chip on the new one, and the page
// said two different things about one value.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('a grade changed on the project reaches the field', (
    WidgetTester tester,
  ) async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    final Project p = Project(
      name: 'P',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{'fcuMpa': 30.0},
      },
    );
    state.openProject(p);

    Widget page() => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(
          body: ProjectChoice(
            label: 'Grade',
            module: 'model',
            keyName: 'fcuMpa',
            choices: const <double>[25, 30, 35],
            project: p,
          ),
        ),
      ),
    );

    await tester.pumpWidget(page());
    await tester.pump();

    // A grade off the list: the field is shown with that number.
    p.setValue('model', 'fcuMpa', 42.0);
    await tester.pumpWidget(page());
    await tester.pump();

    expect(find.text('42'), findsOneWidget,
        reason: 'the field still shows the grade the project had before');
  });
}
