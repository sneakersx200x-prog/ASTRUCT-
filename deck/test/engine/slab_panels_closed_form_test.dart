// The slab panels of a model: one panel per bay, on its own spans.
//
// `slabPanelsForModel` walks the grid, designs each bay with `designTwoWaySolid`
// and refuses by name when the model does not hold what the design needs. The
// geometry is closed form - three bays by two bays is six panels, each 5 m by
// 6 m - and so is the refusal list.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

const LoadModel _loads = LoadModel(
  slabThicknessM: 0.14,
  concreteKnm3: 25,
  sdlKnm2: 3,
  liveKnm2: 2,
  deadFactor: 1.4,
  liveFactor: 1.6,
  wallKnm2: 0,
  wallHeightM: 0,
);

/// Three 5 m bays by two 6 m bays, five floors. The slab cover and the two
/// grades are the project's own cells, which is where the engine reads them.
BuildingModel _model({bool cover = true, bool grades = true}) {
  final Project project = Project(name: 'panels');
  if (grades) {
    project.put(StorageKey.slabFcu, 30);
    project.put(StorageKey.slabFy, 400);
  }
  if (cover) project.put(StorageKey.coverSlab, 20);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    loads: _loads,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('three bays by two is six panels, each on its own spans', () {
    final SlabPanels p = slabPanelsForModel(_model());
    expect(p.complete, isTrue, reason: '${p.missing} ${p.refused}');
    expect(p.panels, hasLength(6));
    for (final SlabPanel panel in p.panels) {
      // Every bay is 5 m in x and 6 m in y, so the short span is 5 and the
      // long one is 6 whichever way the panel is looked at.
      expect(panel.shortSpanM, 5);
      expect(panel.longSpanM, 6);
    }
    // The ids are the model's own, one per bay, and no two share one.
    final Set<String> ids = <String>{
      for (final SlabPanel panel in p.panels) panel.id,
    };
    expect(ids, hasLength(6));
  });

  test('a bay the design cannot be run on is named, not dropped', () {
    final SlabPanels noCover = slabPanelsForModel(_model(cover: false));
    expect(noCover.panels, isEmpty);
    expect(noCover.missing, contains('the slab cover'));
    expect(noCover.complete, isFalse);

    final SlabPanels noGrades = slabPanelsForModel(_model(grades: false));
    expect(noGrades.panels, isEmpty);
    expect(noGrades.missing, contains('the concrete grade f_cu'));
    expect(noGrades.missing, contains('the steel grade f_y'));
  });

  test('a model with no loads says which load it is missing', () {
    final Project project = Project(name: 'panels');
    project.put(StorageKey.slabFcu, 30);
    project.put(StorageKey.slabFy, 400);
    project.put(StorageKey.coverSlab, 20);
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[5],
      ySpans: const <double>[6],
      floors: 2,
      loads: LoadModel.none(slabThicknessM: 0.14),
      inputs: ProjectInputs(
        project: project,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final SlabPanels p = slabPanelsForModel(m);
    expect(p.panels, isEmpty);
    expect(p.missing, contains('the live load'));
    expect(p.missing, contains('the design load'));
  });
}
