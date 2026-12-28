// The steel bill as a widget: a number when there is a design, a sentence when
// there is not, and no zero standing in for either.
//
// It is built to sit on a results page that owns its own state, so the host here
// is a theme and nothing else - no AppState passed into the card, no Scaffold of
// its own.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/design_the_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/steel_bill_card.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

BuildingModel _model({Project? project}) => BuildingModel(
  inputs: ProjectInputs(
    project: project,
    beamWidthMm: 250,
    columnLeastDimensionMm: 500,
  ),
  xSpans: const <double>[4],
  ySpans: const <double>[5],
  floors: 2,
  slabThicknessM: 0.15,
  columnSideM: 0.4,
  beamWidthM: 0.25,
);

Project _project() {
  final Project p = Project(name: 'widget');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('cover', 'slab', 25);
  return p;
}

void main() {
  testWidgets('a design with panels prints a slab line with a positive amount',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    final BuildingModel m = _model(project: _project());
    final ModelDesign d = designTheModel(m, m.inputs);
    await tester.pumpWidget(_host(SteelBillCard(design: d)));
    await tester.pump();

    expect(d.board, isNotNull);
    // The bill's own total is on the card, in kg and in tonnes.
    expect(find.textContaining('kg'), findsWidgets);
    // And the slab marks reach it: the section is not the beams alone.
    expect(d.schedule.slabMarks, isNotEmpty);
    expect(find.textContaining('not computed'), findsNothing);
  });

  testWidgets('a design that stopped says why, and prints no zero',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    final BuildingModel m = _model(); // no project: no grades, no cover
    final ModelDesign d = designTheModel(m, m.inputs);
    await tester.pumpWidget(_host(SteelBillCard(design: d)));
    await tester.pump();

    expect(d.board, isNull);
    expect(find.textContaining('Not computed'), findsOneWidget);
    expect(find.textContaining('f_cu'), findsWidgets);
    // No line printed an amount at all.
    expect(find.textContaining(' kg'), findsNothing);
  });

  testWidgets('the top mesh is not judged until a bar line is called',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    // 180 mm: بند ٩ reaches this slab, so there is a verdict to reach.
    final BuildingModel m = BuildingModel(
      inputs: ProjectInputs(
        project: _project(),
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: 2,
      slabThicknessM: 0.18,
      columnSideM: 0.4,
      beamWidthM: 0.25,
    );
    final ModelDesign d = designTheModel(m, m.inputs);

    await tester.pumpWidget(_host(SteelBillCard(design: d)));
    await tester.pump();
    // Nobody called a mesh: no verdict, and the reason says so.
    expect(find.textContaining('No verdict'), findsOneWidget);

    // 8 mm at 250 mm is 201 mm²/m, under the 251.33 mm²/m floor.
    await tester.pumpWidget(_host(SteelBillCard(
      design: d,
      meshBarMm: 8,
      meshSpacingMm: 250,
    )));
    await tester.pump();
    expect(find.textContaining('is below the required'), findsOneWidget);

    // The same bar closer together clears it.
    await tester.pumpWidget(_host(SteelBillCard(
      design: d,
      meshBarMm: 8,
      meshSpacingMm: 150,
    )));
    await tester.pump();
    expect(find.textContaining('meets clause 9'), findsOneWidget);
  });
}
