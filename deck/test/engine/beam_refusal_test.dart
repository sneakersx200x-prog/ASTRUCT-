// A check that was never computed is not a check that passed.
//
// Two ways the beam engine used to print a pass on a number nobody computed:
// with no fcu the depth step divided by zero and threw out of the screen, and a
// shear row with no Eq 4-27 ceiling fell through to the "carried" sentence.
import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:flutter_test/flutter_test.dart';

ContinuousBeamResult _line() => ContinuousBeam(const <BeamSpan>[
      BeamSpan(lengthM: 5, wKnm: 38.6),
      BeamSpan(lengthM: 5, wKnm: 38.6),
      BeamSpan(lengthM: 5, wKnm: 38.6),
    ]).solve();

/// A design that exists only to ask what its own sentence says.
BeamDesign _withShearCeiling(double qUmax) {
  const BeamDesignInputs inp = BeamDesignInputs(fcu: 30, fy: 400);
  return BeamDesign(
    depthMm: 500,
    asPosMm2: 515.9,
    asNegMm2: 656.0,
    asMinMm2: 352.0,
    muLimKNm: 156.2,
    muLimHogKNm: 156.2,
    muKNm: 96.5,
    qMPa: 0.929,
    qcuMPa: 0.75,
    qUmaxMPa: qUmax,
    stirrupSpacingMm: 200,
    stirrupMaxSpacingMm: 200,
    dBottomMm: 467,
    dTopMm: 459,
    fireLine: 'fire: 2 h',
    assumptions: const <String>[],
    governing: 'shear',
    widthMm: inp.widthMm,
    stirrupLegs: 2,
    stirrupBarMm: 10,
    headroomM: 2.1,
    saggingKNm: 96.5,
    hoggingKNm: 118.0,
    columnWidthM: 0.5,
    shearKN: 120.0,
    lateralLine: 'lateral: ok',
    bearingLine: 'bearing: ok',
  );
}

void main() {
  test('no fcu is a refusal with a name, not an exception', () {
    final BeamDesign d = designBeamLine(
      _line(),
      const BeamDesignInputs(fcu: 0, fy: 400),
    );
    expect(d.governing, contains('REVIEW'));
    expect(d.governing, contains('fcu is not set'));
    expect(d.depthMm, 0, reason: 'a depth with no grade is a depth for no concrete');
    expect(d.shearOk, isFalse, reason: 'nothing was checked, so nothing passed');
  });

  test('a shear row with no ceiling says partial, and is not carried', () {
    final BeamDesign d = _withShearCeiling(0);
    expect(d.shearLine, contains('partial'));
    expect(d.shearLine, contains('not cleared'));
    expect(d.shearLine, isNot(contains('concrete alone carries it')));
    expect(d.shearOk, isFalse);
  });

  test('a torsion that never ran is partial, not a section that is too small', () {
    // 50 kNm at this line: no candidate can have its torsion computed, so the
    // search stops on a calculation that never ran. The row says so instead of
    // telling the reader his beam is too small.
    final BeamDesign d = designBeamLine(
      _line(),
      const BeamDesignInputs(fcu: 30, fy: 400, torsionKNm: 50),
    );
    expect(d.assumptions.length, 2);
    expect(
      d.assumptions.last,
      contains('partial, not failed'),
      reason: 'the reason the search stopped is a torsion check that never ran',
    );
  });

  test('a computed ceiling still reads as before', () {
    final BeamDesign d = _withShearCeiling(3.13);
    expect(d.shearLine, contains('q_umax 3.13 MPa'));
    expect(d.shearOk, isTrue);
  });
}
