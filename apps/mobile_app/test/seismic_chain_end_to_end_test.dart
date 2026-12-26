// The chain from a saved seismic input to a column moment, end to end.
//
// This exists because the module was described as «built and not connected» on
// the footing screen for weeks. The connection is: the seismic page saves an
// input, seismicLateralCases turns the module's storey forces into an X case and
// a Y case, and the space frame puts each of them on the columns of the level it
// belongs to. If any link is missing, a column is designed on gravity while the
// project says seismic - so the test drives the whole chain and looks at the
// moment.

import 'package:astruct/building_model.dart';
import 'package:astruct/frame3_for_model.dart';
import 'package:astruct/lateral_cases_for_project.dart';
import 'package:astruct/seismic_engine.dart';
import 'package:flutter_test/flutter_test.dart';

SeismicInput _input() => SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.iii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: [
    for (var k = 0; k < 5; k++)
      const SeismicStorey(
        heightM: 3,
        deadKN: 900,
        liveKN: 200,
        elasticDriftM: 0.0015,
      ),
  ],
  planLengthM: 20,
  planWidthM: 15,
  driftElements: DriftElementKind.ductile,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.5,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  test('a saved seismic input becomes two lateral cases with the forces', () {
    final r = seismicLateralCases(_input());
    expect(r.missing, isNull);
    expect(r.cases, hasLength(2));
    expect(r.cases.map((c) => c.axis), ['x', 'y']);
    // The forces are the module's own storey forces, not a second calculation.
    final values = SeismicActions.run(_input()).values!;
    expect(
      r.cases.first.storeyForcesKN,
      values.forces.map((f) => f.forceKN).toList(),
    );
    // Five storeys, five forces, and a base shear above zero.
    expect(r.cases.first.storeyForcesKN, hasLength(5));
    expect(values.baseShearKN, greaterThan(0));
  });

  test('no saved input is a named gap, never an empty case list', () {
    final r = seismicLateralCases(null);
    expect(r.cases, isEmpty);
    expect(r.missing, contains('no input'));
  });

  test('the lateral case reaches the column: the moment moves', () {
    final model = BuildingModel(xSpans: const [5, 5, 5], ySpans: const [5, 5], floors: 5);
    final cases = seismicLateralCases(_input()).cases;

    final gravity = frame3Envelope(model, fcuMpa: 30);
    final seismic = frame3Envelope(model, fcuMpa: 30, lateralCases: cases);

    // Both solve the gravity patterns; the seismic one solves two more.
    expect(seismic.casesSolved.length, gravity.casesSolved.length + 2);
    expect(seismic.casesSolved, contains('seismic, along X'));

    // And the moment on some column, somewhere, is larger with the case than
    // without it. A case that changes no number is a case that was not applied.
    double worst(Frame3Envelope e) => e.moments.isEmpty
        ? 0
        : e.moments.map((m) => m.momentXKNm).reduce((a, b) => a > b ? a : b);
    expect(worst(seismic), greaterThan(worst(gravity)));
    // The case that governs is named, so the number can be traced.
    expect(
      seismic.moments.any((m) => m.governingCaseX.startsWith('seismic')),
      isTrue,
    );
  });
}
