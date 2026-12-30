// modelFor3D builds the building the 3D draws, and it must carry the project's
// own loads, its inputs, its roof slope and its stair bay.
//
// The rule this file guards: a model built for the 3D may not be built without
// the project's loads. A model without loads is not a smaller building, it is
// an empty page - a null design load, zero slab panels, no column design and no
// pads, on a picture that looks finished.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/project/project.dart';

void main() {
  test('the reference building reaches the 3D with its loads', () {
    final BuildingModel? m = modelFor3D(referenceProject());
    expect(m, isNotNull);
    expect(m!.loads.factoredKnm2, isNotNull,
        reason: 'a model with no design load designs nothing');
    expect(m.loads.liveKnm2, isNotNull);
    expect(m.loads.sdlKnm2, isNotNull);
    final Project p = referenceProject();
    final double sdl = p.maybeNumber('loads', 'finishes')! +
        p.maybeNumber('loads', 'plaster')! +
        p.maybeNumber('loads', 'partitions')! +
        p.maybeNumber('loads', 'extra')!;
    expect(m.loads.sdlKnm2, closeTo(sdl, 1e-9));
    expect(m.loads.liveKnm2, closeTo(p.maybeNumber('loads', 'live')!, 1e-9));
  });

  test('and the panels are there, not zero', () {
    final BuildingModel m = modelFor3D(referenceProject())!;
    final SlabPanels panels = slabPanelsForModel(m);
    expect(panels.panels, isNotEmpty,
        reason: 'a building with loads has panels; zero is the empty page');
    expect(panels.missing, isEmpty);
  });

  test('a project with no loads entered carries none, and says which', () {
    final Project p = referenceProject();
    p.setValue('loads', 'live', null);
    final BuildingModel? m = modelFor3D(p);
    expect(m, isNotNull, reason: 'the geometry is still there');
    expect(m!.loads.factoredKnm2, isNull,
        reason: 'a load nobody entered is not filled in');
    final SlabPanels panels = slabPanelsForModel(m);
    expect(panels.panels, isEmpty);
    expect(panels.missing.join(' '), contains('live'));
  });

  test('the stair bay and the roof slope come through too', () {
    final Project p = referenceProject();
    p.setValue('model', 'roofTanSlope', 0.25);
    final BuildingModel m = modelFor3D(p)!;
    expect(m.roofTanSlope, closeTo(0.25, 1e-9));
    expect(m.stairI, isNotNull,
        reason: 'the reference plan marks its stair bay');
  });
}
