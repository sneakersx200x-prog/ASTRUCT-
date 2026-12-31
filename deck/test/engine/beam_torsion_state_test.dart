// Torsion is a state, not a number.
//
// The engine could always design torsion and nothing ever fed it: every caller
// passed null, the design ran on zero, and a beam carrying a slab's torque read
// exactly like a beam carrying none. The three states are now read from the
// project, and an absent entry stays absent - null, not zero.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';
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

  // A stored torque that is not a number is not a torque: it is an open field.
  // Before this, `fromJson` accepted it, `torsionInputLine` said the whole
  // torque was carried, and `torsionStateLine` returned the empty string - the
  // beam page said nothing at all about torsion and the design carried the NaN.
  test('a torque that is not a number is not entered, not carried', () {
    expect(torsionStateOf(torsionKnm: null), TorsionState.notEntered);
    expect(torsionStateOf(torsionKnm: double.nan), TorsionState.notEntered);
    expect(torsionStateOf(torsionKnm: double.infinity), TorsionState.notEntered);
    expect(torsionStateOf(torsionKnm: 0), TorsionState.statedZero);
    expect(torsionStateOf(torsionKnm: 25), TorsionState.stated);

    final Project p = _project();
    p.modules[kTorsionModule] = <String, dynamic>{
      'B1': <String, dynamic>{'t': double.nan, 'source': 'manual'},
    };
    expect(
      readBeamTorsion(p, 'B1'),
      isNull,
      reason: 'a stored NaN is read as no entry, not as a torque',
    );
    // The page's line for a NaN can no longer be the empty string.
    expect(
      torsionStateLine(torsionKnm: double.nan),
      isNotEmpty,
      reason: 'the page said nothing about torsion, which a reader cannot see',
    );
    expect(
      torsionStateLine(torsionKnm: double.nan),
      contains('NOT ENTERED'),
    );
    // And the input line does not claim a NaN is carried.
    final String line =
        torsionInputLine(const BeamTorsionInput(tKNm: double.nan));
    expect(line, contains('no torsion entered'));
    expect(line, isNot(contains('the whole torque is carried')));
  });

  test('the design never receives a torque that is not a number', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final BeamLine line = m.beamLines.first;
    p.modules[kTorsionModule] = <String, dynamic>{
      line.name: <String, dynamic>{'t': double.nan, 'source': 'manual'},
    };
    final BeamLineDesign? d = designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
    expect(d, isNotNull);
    expect(d!.inputs.torsionKNm, isNull);
  });

  // The guard on the guard: three surfaces answered the torsion question
  // separately once, and the one on the page was the poorest. Both read the one
  // state now, and this fails if either goes back to deciding for itself.
  test('one reader of the torsion state, and both surfaces read it', () {
    final String input =
        File('lib/engine/design/torsion/torsion_input.dart').readAsStringSync();
    final String beam =
        File('lib/engine/design/beam/beam_engine.dart').readAsStringSync();
    expect(input.contains('torsionStateOf('), isTrue);
    expect(beam.contains('torsionStateOf('), isTrue);
  });
}
