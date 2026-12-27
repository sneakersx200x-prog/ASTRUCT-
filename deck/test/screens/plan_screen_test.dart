// The plan screen writes the grid, and reads back what it wrote.
//
// This is where a project starts, so a field that does not land in the project
// is a building the user drew and the app forgot. The grid is two lists -
// model/xSpans and model/ySpans - and the model is built from exactly those two
// keys, so the test drives the field and then reads the model the project
// produces.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/plan/plan_screen.dart';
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

Project _project() => Project(name: 'plan', modules: <String, Map<String, dynamic>>{
  'model': <String, dynamic>{
    'xSpans': <double>[5, 5, 5],
    'ySpans': <double>[6, 6],
    'floors': 5,
    'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
    'columnSideM': 0.5,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
  },
});

BuildingModel _model(Project p) => BuildingModel(
  xSpans: p.numbers('model', 'xSpans', const <double>[]),
  ySpans: p.numbers('model', 'ySpans', const <double>[]),
  floors: p.maybeNumber('model', 'floors')!.round(),
  storeyHeightM: 3.1,
  storeyHeights: p.numbers('model', 'storeyHeights', const <double>[]),
  columnSideM: 0.5,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
);

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('a typed span list lands in the project, and reads back', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    final Project p = _project();
    int saves = 0;
    await tester.pumpWidget(_host(PlanScreen(
      model: _model(p),
      project: p,
      save: (Project q) async {
        saves++;
        return SaveResult.saved(DateTime.now());
      },
    )));
    await tester.pump();

    await tester.enterText(find.byType(TextField).first, '4 · 6 · 4');
    await tester.pump();

    expect(p.numbers('model', 'xSpans', const <double>[]), <double>[4, 6, 4]);
    expect(saves, greaterThan(0));

    // The same project, opened again: the field shows what was typed.
    await tester.pumpWidget(_host(PlanScreen(model: _model(p), project: p)));
    await tester.pump();
    expect(find.text('4 · 6 · 4'), findsOneWidget);
  });

  testWidgets('a span that is not a number is not saved', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    final Project p = _project();
    await tester.pumpWidget(_host(PlanScreen(model: _model(p), project: p)));
    await tester.pump();

    await tester.enterText(find.byType(TextField).first, '5 · خمسة');
    await tester.pump();

    expect(p.numbers('model', 'xSpans', const <double>[]), <double>[5, 5, 5]);
  });

  testWidgets('the columns are the grid intersections, and none is missing', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    final Project p = _project();
    await tester.pumpWidget(_host(PlanScreen(model: _model(p), project: p)));
    await tester.pump();

    // Three spans across and two deep: four lines by three, so twelve columns.
    expect(find.textContaining('12'), findsWidgets);
  });

  testWidgets('a column taken off is saved, and comes back taken off', (WidgetTester tester) async {
    // The screen carries the grid, the drawing, the panels, the beam lines and
    // then the column table: the surface has to hold all of it for the tap to
    // reach a row the list would otherwise not build.
    await tester.binding.setSurfaceSize(const Size(390, 4200));
    final Project p = _project();
    await tester.pumpWidget(_host(PlanScreen(model: _model(p), project: p)));
    await tester.pump();

    await tester.tap(find.text('شيله').first);
    await tester.pump();

    final List<String> off = p.strings('model', 'columnsOff', const <String>[]);
    expect(off, hasLength(1), reason: 'the toggle is written to the project');

    // Opened again: the row says it is off, and the toggle offers to put it back.
    await tester.pumpWidget(_host(PlanScreen(model: _model(p), project: p)));
    await tester.pump();
    expect(find.text('رجّعه'), findsOneWidget);
    expect(find.text('مشيل من الموديل'), findsOneWidget);
  });
}
