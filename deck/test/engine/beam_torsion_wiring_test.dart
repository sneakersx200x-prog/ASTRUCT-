// The torque a line carries has to reach the design, and the three states have
// to be told apart on the way.
//
// The engine could design torsion for a long time and no caller ever passed a
// torque: `designBeamLineWithLoads` was called with nothing, `torsionKNm` was
// null on every line, the torsion design never ran, and every beam came out
// looking sound. A number nobody entered read as a number of zero - the defect
// this file exists to keep out.
//
// So the proof is not that a function returns a torque; it is that the same
// model, the same line and the same loads give a different design the moment
// the line's stored entry holds one, and give exactly the old design when it
// does not.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/torsion/torsion_engine.dart';
import 'package:astruct/engine/design/torsion/torsion_input.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/check.dart';

BuildingModel _model(Project p) {
  const double t = 0.14;
  return BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.2,
    storeyHeights: const <double>[3.2, 3.2, 3.2, 3.2, 3.2],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: t,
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
      slabThicknessM: t,
      wallKnm2: 11.024 / 2.96,
      wallHeightM: 2.96,
    ),
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

/// The reference project, so the test writes no storage key of its own: the
/// grades come from the one place the app writes them, and a test that typed
/// `slab/fcu` by hand would pin a key the guard exists to keep out of `test/`.
Project _project() => referenceProject(name: 'torsion wiring');

void main() {
  test('a stored torque reaches the design, and an absent one changes nothing',
      () {
    final Project p = _project();
    final BuildingModel model = _model(p);
    final BeamLine line = model.beamLines.first;

    final BeamLineDesign? none = designBeamLineWithLoads(model, line);
    expect(none, isNotNull, reason: 'the fixture line has to design at all');
    // Nothing stored is nothing designed: the beam takes the path it took
    // before torsion was wired, and it does not claim a zero torque.
    expect(none!.torsion, isNull);
    final double asPosBefore = none.design.asPosMm2;
    final double spacingBefore = none.design.stirrupSpacingMm;
    final double qBefore = none.design.qMPa;

    writeBeamTorsion(
      p,
      line.name,
      const BeamTorsionInput(tKNm: 20, type: TorsionType.equilibrium),
    );

    final BeamLineDesign? withT = designBeamLineWithLoads(model, line);
    expect(withT, isNotNull);
    final TorsionDesign? torsion = withT!.torsion;
    expect(torsion, isNotNull,
        reason: 'a stored 20 kN.m has to be designed, not ignored');
    // Equilibrium carries the torque whole: the applied value is the entered
    // one, to the digit, because nothing reduces it on this path.
    expect(torsion!.torsionAppliedKNm, closeTo(20, 1e-9));
    expect(torsion.steel, isNotNull);
    expect(torsion.steel!.spacingMm, greaterThan(0));
    // Torsion adds steel; it does not rewrite the shear stress the section was
    // checked on, and it does not shrink the flexural steel.
    expect(withT.design.qMPa, closeTo(qBefore, 1e-9));
    expect(withT.design.asPosMm2, greaterThanOrEqualTo(asPosBefore - 1e-9));
    expect(spacingBefore, greaterThan(0));
  });

  test('a stated zero is a design for no torsion, and says it is stated', () {
    final Project p = _project();
    final BuildingModel model = _model(p);
    final BeamLine line = model.beamLines.first;

    writeBeamTorsion(p, line.name, const BeamTorsionInput(tKNm: 0));
    final BeamLineDesign? d = designBeamLineWithLoads(model, line);
    expect(d, isNotNull);
    // Zero torque designs no torsional steel - and that is a result, not an
    // absence: the sentence says which of the two the line is holding.
    expect(d!.torsion, isNull);
    final String sentence = torsionInputLine(readBeamTorsion(p, line.name));
    expect(sentence, contains('T = 0.00'));
    expect(sentence, contains('typed here'));
  });

  test('a torque with no type is a question, and the design does not invent it',
      () {
    final Project p = _project();
    final BuildingModel model = _model(p);
    final BeamLine line = model.beamLines.first;

    writeBeamTorsion(p, line.name, const BeamTorsionInput(tKNm: 20));
    final String sentence = torsionInputLine(readBeamTorsion(p, line.name));
    expect(sentence, contains('REVIEW'));
    expect(sentence, contains('torsion type not named'));

    // No section is designed: a section that cannot carry the torque is not a
    // candidate, and with no type the engine cannot say whether it can. The
    // line refuses by name instead of coming back as a design with a zero in
    // it - and the refusal names the torsion, not a grade the project holds.
    final BeamLineDesign? d = designBeamLineWithLoads(model, line);
    expect(d, isNull);
    expect(beamLineRefusalKey(model, line), 'beams.torsion_type');

    // The same torque with a type named designs, and the torque that was
    // entered is the torque the design carries.
    writeBeamTorsion(
      p,
      line.name,
      const BeamTorsionInput(tKNm: 20, type: TorsionType.compatibility),
    );
    final BeamLineDesign? withType = designBeamLineWithLoads(model, line);
    expect(withType, isNotNull);
    expect(withType!.torsion, isNotNull);
    expect(beamLineRefusalKey(model, line), isNull);
  });

  test('clearing the field removes the entry, it does not write a zero', () {
    final Project p = _project();
    writeBeamTorsion(
      p,
      'X1',
      const BeamTorsionInput(tKNm: 12.5, type: TorsionType.compatibility),
    );
    expect(readBeamTorsion(p, 'X1'), isNotNull);
    clearBeamTorsion(p, 'X1');
    expect(readBeamTorsion(p, 'X1'), isNull);
    expect(torsionInputLine(readBeamTorsion(p, 'X1')),
        contains('no torsion entered for this line'));
    // Clearing a line that holds nothing is not an error.
    clearBeamTorsion(p, 'Y2');
    expect(readBeamTorsion(p, 'Y2'), isNull);
  });
}
