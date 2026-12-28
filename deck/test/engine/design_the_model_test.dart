// One design pass over a building, and the two things that can go wrong with it.
//
// The chain existed and nothing called it: `slabPanelsForModel` had no caller,
// `scheduleForModel(model, panels:)` had none in lib, and no screen imported the
// bill. These tests hold the one function that now calls all three - the slabs
// reach the schedule, the schedule reaches the bill, and a building that cannot
// be designed says which input is missing instead of printing a total.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/design_the_model.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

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
  final Project p = Project(name: 'design pass');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('cover', 'slab', 25);
  return p;
}

void main() {
  test('a model with spans is designed: slabs reach the schedule and the bill', () {
    final BuildingModel model = _model(project: _project());
    final ModelDesign d = designTheModel(model, model.inputs);

    expect(d.gaps, isEmpty, reason: d.gaps.join('; '));
    expect(d.panels.panels, isNotEmpty);
    expect(d.schedule.slabMarks, isNotEmpty,
        reason: 'the panels are designed but did not reach the schedule');

    // The bill carries slab steel as a number, not as a zero: the mark's own
    // weight is positive and the section's slab line is measured.
    expect(d.board, isNotNull);
    final double markKg = d.schedule.slabSteelKg;
    expect(markKg, greaterThan(0));
    expect(d.board!.steelKg, greaterThan(0));
    final line = d.board!.sectionById('steel')!.parts
        .where((QuantityLine l) => l.id.contains('slab'))
        .toList();
    expect(line, isNotEmpty, reason: 'no slab line in the steel section');
    expect(line.first.amount, isNotNull);
    expect(line.first.amount!, greaterThan(0));
  });

  test('a model with no project is refused in words, and the bill is null', () {
    final BuildingModel model = _model();
    final ModelDesign d = designTheModel(model, model.inputs);

    expect(d.gaps, isNotEmpty);
    expect(d.gaps.join(' '), contains('f_cu'));
    expect(d.panels.panels, isEmpty);
    expect(d.schedule.slabMarks, isEmpty,
        reason: 'a panel nobody designed must not appear as a mark');
    // Null, not a total with a silent zero inside it.
    expect(d.board, isNull);
    expect(d.complete, isFalse);
  });

  test('a live load past table 6-1\'s limit refuses the panel with the reason', () {
    // The table's caption on printed p.6-8 limits it to a uniform live load of
    // 5 kN/m2. At 6 the method is outside its page, and the panel is not
    // designed: the refusal carries the number, not a general sentence.
    final BuildingModel model = BuildingModel(
      inputs: ProjectInputs(
        project: _project(),
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: 2,
      slabThicknessM: 0.15,
      columnSideM: 0.4,
      beamWidthM: 0.25,
      loads: const LoadModel(
        slabThicknessM: 0.15,
        concreteKnm3: 25,
        sdlKnm2: 3.4,
        liveKnm2: 6.0,
        deadFactor: 1.4,
        liveFactor: 1.6,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
    );
    final ModelDesign d = designTheModel(model, model.inputs);
    expect(d.panels.panels, isEmpty);
    expect(d.panels.refused, isNotEmpty);
    expect(d.panels.refused.first,
        contains('limited to a live load of 5 kN/m2'));
    expect(d.panels.refused.first, contains('6.0 kN/m2'));
    expect(d.panels.refused.first, contains('reduce the live load'));
  });
}
