// Torsion is a state, not a number.
//
// The engine could always design torsion and nothing ever fed it: every caller
// passed null, the design ran on zero, and a beam carrying a slab's torque read
// exactly like a beam carrying none. The three states are now read from the
// project, and an absent entry stays absent - null, not zero.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/torsion/torsion_engine.dart';
import 'package:astruct/engine/design/torsion/torsion_input.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _model(Project p) => BuildingModel.forTests(
  xSpans: const <double>[4, 4, 4],
  ySpans: const <double>[4, 4],
  floors: 1,
  storeyHeightM: 3.0,
  columnSideM: 0.4,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
  loads: LoadModel.of(
    const LoadsInputs(
      gConc: 25,
      tSlab: 140,
      finishes: 1.995,
      plaster: 0.4,
      partitions: 1.0,
      extra: 0.0,
      roofFinishes: 2.0,
      live: 2.0,
      roofLive: 2.0,
    ),
    slabThicknessM: 0.14,
    wallKnm2: 11.024 / 2.96,
    wallHeightM: 2.96,
  ),
  inputs: ProjectInputs(
    project: p,
    beamWidthMm: 250,
    columnLeastDimensionMm: 500,
  ),
);

Project _project() {
  final Project p = Project(name: 'فتل');
  p.modules['slab'] = <String, dynamic>{'fcu': 30.0, 'fy': 400.0};
  return p;
}

void main() {
  test('no entry is null, not zero', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final BeamLine line = m.beamLines.first;
    final BeamLineDesign? d = designBeamLineWithLoads(
      m,
      line,
      fcu: 30,
      fy: 400,
    );
    expect(d, isNotNull);
    expect(
      d!.inputs.torsionKNm,
      isNull,
      reason: 'a torque nobody entered is an absence, and an absence is null',
    );
  });

  test('a stated zero is a zero, and a stated torque reaches the design', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final BeamLine line = m.beamLines.first;

    writeBeamTorsion(
      p,
      line.name,
      const BeamTorsionInput(tKNm: 0, type: TorsionType.compatibility),
    );
    final BeamLineDesign? zero = designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
    expect(zero!.inputs.torsionKNm, 0);

    writeBeamTorsion(
      p,
      line.name,
      const BeamTorsionInput(tKNm: 25, type: TorsionType.equilibrium),
    );
    final BeamLineDesign? loaded =
        designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
    expect(loaded!.inputs.torsionKNm, 25);
    expect(loaded.inputs.torsionType, TorsionType.equilibrium);
  });
}
