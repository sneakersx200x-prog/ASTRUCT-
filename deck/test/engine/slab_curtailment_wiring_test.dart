// The curtailment row as the checks tab actually builds it.
//
// The rule is tested in slab_curtailment_adjacent_panel_test; this one tests the
// CALL: `checks_for_model` used to pass the panel's own long span where item 3 of
// 6-2-1-2-3 asks for the span of the panel beside it. A test of the rule alone
// stays green if that line is put back, and the row then compares two directions
// of one bay again - so the case is driven through checksForModel, on a building
// whose two bays are 5 m and 7 m across the shared edge.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';

const LoadModel _loads = LoadModel(
  slabThicknessM: 0.14,
  concreteKnm3: 25,
  sdlKnm2: 3,
  liveKnm2: 2,
  wallKnm2: 0,
  wallHeightM: 0,
);

({Project project, BuildingModel model}) _building(List<double> xSpans) {
  final Project project = Project(name: 'curtailment wiring')
    ..setValue('slab', 'fcu', 30)
    ..setValue('slab', 'fy', 400)
    ..setValue('cover', 'slab', 20);
  final BuildingModel model = BuildingModel.forTests(
    xSpans: xSpans,
    ySpans: const <double>[6],
    floors: 3,
    loads: _loads,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
  return (project: project, model: model);
}

/// The curtailment row of panel S1, through the same path the checks tab uses.
Check _curtailmentRow(List<double> xSpans) {
  final ({Project project, BuildingModel model}) b = _building(xSpans);
  final ProjectReading reading =
      ProjectReading.read(project: b.project, model: b.model);
  final List<ElementCheck> rows = checksForModel(reading);
  return rows
      .firstWhere((ElementCheck e) =>
          e.check.id == 'curtailment' && e.elementId == 'S1')
      .check;
}

void main() {
  test('a 5 m bay beside a 7 m bay reaches the tab as 40 % and not permitted',
      () {
    final Check c = _curtailmentRow(const <double>[5, 7]);
    expect(c.verdict, CheckVerdict.notApplicable);
    expect(c.noteEn, contains('none may be'));
    expect(c.noteEn, contains('40.0 %'),
        reason: 'the two spans that meet at the shared edge are 5 and 7; a row '
            'that says 20 % is comparing the panel with its own long span');
  });

  test('a 5 m bay beside a 6 m bay reaches the tab as 20 % and permitted', () {
    final Check c = _curtailmentRow(const <double>[5, 6]);
    expect(c.noteEn, contains('would permit'));
    expect(c.noteEn, contains('20.0 %'));
  });
}
