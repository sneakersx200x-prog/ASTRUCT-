// Which gravity equation of Table 3-1 governs, and that the design is on it.
//
// The building was designed on (3-1) 1.40 D + 1.60 L alone, because
// `designLoadKnm2` was `loads.factoredKnm2`, which is that equation by name.
// (3-2) 1.50 (D + L) governs whenever the live load is 75 % of the dead or
// less, and on the reference building it does: 13.342 against 12.853.
//
// These tests hold the two numbers, the condition that picks between them, and
// the fact that the member design reads the governing one and not the sheet's.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

LoadModel _loads({double? live, double? slabM}) => LoadModel.of(
  LoadsInputs(
    gConc: 25,
    tSlab: 140,
    finishes: 1.995,
    plaster: 0.4,
    partitions: 1,
    extra: 0,
    roofFinishes: 2,
    live: live ?? 2,
    roofLive: 2,
  ),
  slabThicknessM: slabM ?? 0.14,
  wallKnm2: 11.024 / 2.96,
  wallHeightM: 2.96,
);

BuildingModel _model({double live = 2.0, double slabM = 0.14}) {
  final Project p = Project(name: 'combination');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('cover', 'slab', 20);
  return BuildingModel(
    loads: _loads(live: live, slabM: slabM),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('on the reference loads (3-2) governs and (3-1) is not the design load',
      () {
    final LoadModel l = _loads();
    final GravityCombinations c = l.gravityCombinations!;
    expect(c.all.length, 2, reason: 'both gravity equations are produced');
    expect(c.governing.id, '3-2');
    // 1.50 x (6.895 + 2.000) = 13.342
    expect(c.governing.knm2, closeTo(13.3425, 1e-6));
    // The sheet's own number is still (3-1), and it is still printed.
    expect(l.factoredKnm2, closeTo(12.853, 1e-9));
    // The design load is the governing one.
    expect(l.governingKnm2, closeTo(13.3425, 1e-6));
    // (3-2) factors the dead weight at 1.50, and the member's own dead weight
    // is factored by the same equation.
    expect(c.governing.deadFactor, 1.50);
  });

  test('a live load above 75 % of the dead leaves (3-1) governing alone', () {
    // 8.000 live against 6.895 dead is 116 %, so (3-2) does not apply at all.
    final LoadModel l = _loads(live: 8.0);
    final GravityCombinations c = l.gravityCombinations!;
    expect(c.all.length, 1, reason: '(3-2) is not produced above 75 %');
    expect(c.governing.id, '3-1');
    // 1.40 x 6.895 + 1.60 x 8.000 = 22.453
    expect(c.governing.knm2, closeTo(22.453, 1e-6));
  });

  test('the boundary: a live load of exactly 75 % of the dead still gets (3-2)',
      () {
    // The equation says "75 % or less", so equality is inside it.
    final double dead = _loads().totalDeadKnm2!;
    final LoadModel l = _loads(live: 0.75 * dead);
    expect(l.gravityCombinations!.all.length, 2);
    expect(l.gravityCombinations!.governing.id, '3-2');
  });

  test('the building designs on the governing equation, not the sheet number',
      () {
    final BuildingModel m = _model();
    expect(m.designLoadKnm2, closeTo(13.3425, 1e-6),
        reason: 'this is the guard: designLoadKnm2 was (3-1) = 12.853');
    expect(m.deadFactor, 1.50,
        reason: 'the beam adds its own dead weight under the same equation');
  });

  test('the slab panel is designed on the governing load', () {
    final BuildingModel m = _model();
    final SlabPanels panels = slabPanelsForModel(m);
    expect(panels.panels, isNotEmpty, reason: panels.missing.join(', '));
    expect(panels.panels.first.design.wuKnm2, closeTo(13.3425, 1e-6));
  });

  test('a live load above the 75 % line takes the whole member back to (3-1)',
      () {
    final BuildingModel m = _model(live: 8.0);
    expect(m.designLoadKnm2, closeTo(22.453, 1e-6));
    expect(m.deadFactor, 1.40);
    expect(slabPanelsForModel(m).panels.first.design.wuKnm2,
        closeTo(22.453, 1e-6));
  });
}
