// One slab, one thickness.
//
// `BuildingModel` used to hold `slabThicknessM` beside `LoadModel`'s own field
// of the same name: the design, the quantities and the drawing read the first,
// the dead load read the second, and a caller that set one had a slab designed
// at one thickness and weighed at another. Found on 30 Dec while sweeping slab
// thicknesses for the owner: raising the thickness raised the deflection,
// because only the load moved.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

LoadModel _loads(double t) => LoadModel(
  slabThicknessM: t,
  concreteKnm3: 25,
  sdlKnm2: 2,
  liveKnm2: 2,
  deadFactor: 1.4,
  liveFactor: 1.6,
  wallKnm2: 0,
  wallHeightM: 0,
);

Project _project() {
  final Project p = Project(name: 'one source');
  p.modules['slab'] = <String, dynamic>{
    'fcu': 25.0,
    'fy': 400.0,
    'zeta1': 2.0,
    'zeta2': 1.2,
    'sustainedLiveFraction': 0.3,
  };
  p.modules['cover'] = <String, dynamic>{'slab': 20.0};
  return p;
}

BuildingModel _model({double? loadsThickness, double? modelThickness}) =>
    BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
      loads: _loads(loadsThickness ?? 0.14),
      slabThicknessM: modelThickness,
      inputs: ProjectInputs(
        project: _project(),
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );

void main() {
  test('a thickness given beside the loads is the loads\' own', () {
    final BuildingModel m = _model(loadsThickness: 0.14, modelThickness: 0.20);
    expect(m.slabThicknessM, closeTo(0.20, 1e-9));
    expect(m.loads.slabThicknessM, closeTo(0.20, 1e-9),
        reason: 'the loads weigh the same slab the design is given');
    expect(m.loads.slabSelfKnm2, closeTo(0.20 * 25, 1e-9));
  });

  test('no thickness beside the loads leaves the loads\' own', () {
    final BuildingModel m = _model(loadsThickness: 0.18);
    expect(m.slabThicknessM, closeTo(0.18, 1e-9));
    expect(m.loads.slabSelfKnm2, closeTo(0.18 * 25, 1e-9));
  });

  test('the design and the dead load move together', () {
    final BuildingModel thin = _model(loadsThickness: 0.14);
    final BuildingModel thick = _model(loadsThickness: 0.20);
    final int tThin = slabPanelsForModel(thin).panels.first.design.thickness.round();
    final int tThick = slabPanelsForModel(thick).panels.first.design.thickness.round();
    expect(tThin, 140);
    expect(tThick, 200);
    expect(thick.loads.slabSelfKnm2, greaterThan(thin.loads.slabSelfKnm2),
        reason: 'the heavier slab is the one the design is given');
  });

  test('the model declares no thickness of its own', () {
    // The guard for the pattern, not only for this field: a second storage
    // under a name the loads already own is how the two numbers come back.
    final String src =
        File('lib/engine/design/model/building_model.dart').readAsStringSync();
    expect(src.contains('final double slabThicknessM;'), isFalse,
        reason: 'the thickness lives in the loads; a field here is a second one');
  });
}
