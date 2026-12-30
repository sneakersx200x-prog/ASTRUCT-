// The lateral actions of each column, built storey by storey, with both sums
// checked against the case that produced them.
//
// Two things have to close before a footing may use these numbers: the shears
// at the base of the columns must add to the case's own force, and the moments
// sum H_i z_i must add to the case's own base moment - the one the seismic page
// prints. A distribution that closes on the force and not on the moment is a
// distribution that put the force at the wrong heights.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  final Project p = Project(name: 'storeywise')
    ..modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_stated),
    };
  final BuildingModel model = BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
  final LateralCases lateral = lateralCasesOf(p);

  test('the shears and the moments both add back to the case', () {
    final StoreywiseLateral a = storeywiseLateralActions(
      model,
      lateral.cases.first,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    expect(a.reason, isNull, reason: a.reason ?? '');
    final ColumnLateralAction worst = a.columns.reduce(
      (ColumnLateralAction x, ColumnLateralAction y) =>
          x.shearKN.abs() >= y.shearKN.abs() ? x : y,
    );
    // ignore: avoid_print
    print(
      'STOREYWISE ${a.caseName}: columns=${a.columns.length} '
      'sumShear=${a.sumShearKN.toStringAsFixed(2)}/'
      '${a.caseForceKN.toStringAsFixed(2)} kN · '
      'sumMoment=${a.sumOverturningKNm.toStringAsFixed(1)}/'
      '${a.caseOverturningKNm.toStringAsFixed(1)} kNm · '
      'worst ${worst.columnId}: H=${worst.shearKN.toStringAsFixed(2)} kN '
      'M=${worst.overturningKNm.toStringAsFixed(1)} kNm · '
      'addsUp=${a.addsUp}',
    );
    expect(a.addsUp, isTrue);
    expect(a.sumShearKN, closeTo(a.caseForceKN, 1e-6));
    expect(a.sumOverturningKNm, closeTo(a.caseOverturningKNm, 1e-6));
  });

  test('the moment is not the pinned base reaction: it comes from H and z', () {
    final StoreywiseLateral a = storeywiseLateralActions(
      model,
      lateral.cases.first,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    for (final ColumnLateralAction c in a.columns) {
      // Every column carries a moment, because the force arrives above its base.
      // A zero here would be the pinned reaction being used as the answer.
      expect(c.overturningKNm.abs(), greaterThan(0), reason: c.columnId);
    }
  });

  test('the other direction is built the same way and closes too', () {
    final StoreywiseLateral a = storeywiseLateralActions(
      model,
      lateral.cases[1],
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    expect(a.addsUp, isTrue, reason: a.reason ?? '');
  });
}
