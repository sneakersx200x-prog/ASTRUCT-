import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/seismic_engine.dart';
import 'package:astruct/wall_seismic_demand.dart';

// The wall's seismic shear, and the two things it is not.
//
// The wall engine has carried a Q_u input since the shear clause was read and
// nothing filled it, so every wall on the sheet showed a minimum with no shear
// beside it. The screen now fills it from the seismic module - and a wall that
// shows a number must be able to say where the number came from, which storey
// it belongs to, and what it does not include.

SeismicInput _cairo({int storeys = 6}) => SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.iii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: [
    for (var k = 0; k < storeys; k++)
      const SeismicStorey(
        heightM: 3,
        deadKN: 1000,
        liveKN: 0,
        elasticDriftM: 0.0018,
      ),
  ],
  planLengthM: 20,
  planWidthM: 20,
  regularInPlan: true,
  regularInElevation: true,
  periodSource: PeriodSource.codeFormula,
  frictionCoefficient: 0.5,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  test('no saved seismic input is a named gap, not a zero shear', () {
    final d = wallSeismicDemand(input: null);
    expect(d.shearKN, isNull);
    expect(d.note, isNull);
    expect(d.gap, isNotNull);
    expect(d.gap, contains('مش محسوب'));
  });

  test('the shear is the ground storey of the seismic run, and the note says '
      'it is not this wall\'s share', () {
    final input = _cairo();
    final report = SeismicActions.run(input);
    expect(report.refused, isFalse);
    final values = report.values!;

    final d = wallSeismicDemand(input: input);

    // The number the wall is designed for is the one the seismic report prints
    // for the design base shear: the storey at the foundation carries every
    // storey above it, and that is the largest shear in the building.
    expect(d.shearKN, isNotNull);
    expect(d.shearKN, closeTo(values.designBaseShearKN, 1e-9));
    expect(d.gap, isNull);

    // And it really is the largest of the storeys, not just the first row of a
    // list that happens to start there.
    final largest = values.designForces
        .map((f) => f.shearKN)
        .reduce((a, b) => a > b ? a : b);
    expect(d.shearKN, closeTo(largest, 1e-9));
    expect(d.shearKN! > 0, isTrue);

    // The conservatism is stated where the number is printed: the whole storey
    // and no distribution between the walls. A man reading four walls each
    // designed for the full base shear must not read that as the design.
    expect(d.note, isNotNull);
    expect(d.note, contains('مفيش توزيع بين'));
  });

  test('a run the module refuses returns a gap, never a number', () {
    // 25 storeys of 3 m is 75 m, past the module's own scope stop, so the run
    // refuses before it produces a base shear.
    final report = SeismicActions.run(_cairo(storeys: 25));
    expect(report.refused, isTrue);

    final d = wallSeismicDemand(input: _cairo(storeys: 25));
    expect(d.shearKN, isNull);
    expect(d.note, isNull);
    expect(d.gap, isNotNull);
  });
}
