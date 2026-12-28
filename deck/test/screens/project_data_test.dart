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
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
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

    await tester.tap(find.text('35').first);
    await tester.pump();
    expect(p.maybeNumber('slab', 'fcu'), 35);

    await tester.tap(find.text('420').first);
    await tester.pump();
    expect(p.maybeNumber('slab', 'fy'), 420);

    // The engines read the same keys.
    final MaterialsReadiness m = materialsReadiness(ProjectInputs(project: p));
    expect(m.fcu, 35);
    expect(m.fy, 420);
  });

  testWidgets('the column end case is chosen here, and a project without one '
      'says so', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2600));
    final Project p = Project(name: 'p');
    await tester.pumpWidget(_host(ProjectDataScreen(
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();

    // No default: nothing is written until he chooses, and the strip names the
    // value the design will be missing.
    expect(p.modules['model']?['columnEndCase'], isNull);
    expect(find.textContaining('حالة أطراف العمود'), findsWidgets,
        reason: 'the strip does not name the end case a project has not chosen');

    final Finder chip =
        find.text('حالة ٢: متصلة مونوليثياً بكمر أو بلاطات بعرض العمود');
    expect(chip, findsOneWidget, reason: 'the four cases are not on the page');
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();

    expect(p.modules['model']?['columnEndCase'], 'two',
        reason: 'the case he chose never reached the project');
  });

  testWidgets('the name and the client are written and read back', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    final Project p = Project(name: 'p');
    await tester.pumpWidget(_host(ProjectDataScreen(
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(1), 'م. سامي');
    await tester.pump();
    expect(p.modules['meta']?['client'], 'م. سامي');
  });
}
