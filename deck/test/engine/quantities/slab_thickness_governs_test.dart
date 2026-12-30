// The slab has one thickness, and it is the one the man entered.
//
// The panels used to be designed at the deflection route's own thickness (125
// mm asked, 130 taken) while the concrete, the schedule and the bill read the
// model's 140: one slab with two thicknesses, and the steel was the one that
// lost - 10,202 kg against the sheet's 8,649 for the same six panels, and the
// whole of that difference was the 10 mm.
//
// The entered thickness governs when it is the thicker of the two. A slab
// thinner than the route asks for is designed at the requirement and the card
// prints both numbers: the requirement is never quietly overridden downwards,
// and the entered number is never quietly ignored upwards.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() {
  final Project p = Project(name: '15x12');
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  p.put(StorageKey.coverSlab, 20);
  return p;
}

BuildingModel _model({required double slabThicknessM}) => BuildingModel.forTests(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  columnSideM: 0.4,
  slabThicknessM: slabThicknessM,
  inputs: ProjectInputs(
    project: _project(),
    beamWidthMm: 250,
    columnLeastDimensionMm: 400,
  ),
);

void main() {
  setUp(() => currentLanguage = 'en');

  test('the entered 140 is the panel that gets designed', () {
    final panels = slabPanelsForModel(_model(slabThicknessM: 0.14));
    expect(panels.panels, isNotEmpty);
    for (final p in panels.panels) {
      expect(p.design.thickness, 140,
          reason: 'the model says 140, so the panel is 140');
      // The clause's own number is still computed and still printed beside it.
      expect(p.design.thicknessRequired, greaterThan(0));
      expect(p.design.thicknessRequired, lessThanOrEqualTo(140));
    }
  });

  test('a slab thinner than the route asks for is designed at the requirement',
      () {
    final thin = slabPanelsForModel(_model(slabThicknessM: 0.10));
    expect(thin.panels, isNotEmpty);
    for (final p in thin.panels) {
      // 100 mm entered, 125 asked: the requirement governs, and it is the
      // requirement's own rounded thickness - not the entered 100.
      expect(p.design.thickness, greaterThanOrEqualTo(p.design.thicknessRequired));
      expect(p.design.thickness, greaterThan(100));
    }
  });

  test('the same building at 140 and at the clause thickness: 140 wins', () {
    final entered = slabPanelsForModel(_model(slabThicknessM: 0.14));
    final clauseOnly = slabPanelsForModel(_model(slabThicknessM: 0.13));
    // 130 is the clause's own number for this panel, so both come out the same
    // and the entered value is not applied twice.
    expect(entered.panels.first.design.thickness, 140);
    expect(clauseOnly.panels.first.design.thickness, 130);
    expect(
      entered.panels.first.design.thicknessRequired,
      clauseOnly.panels.first.design.thicknessRequired,
    );
  });
}
