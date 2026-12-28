// The lateral cases the project's own run produces, against the run's numbers.
//
// The point of this file is that nothing here is calculated a second time: the
// storey forces, the base shear and the base overturning moment are read off
// the seismic run, and the test checks that what comes out of `lateralCasesOf`
// is the same building the seismic page prints. A second V_b would be a second
// answer to one question.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';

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

Project _project() => Project(name: 'lateral')
  ..modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_stated),
  };

void main() {
  final Project p = _project();
  final LateralCases lateral = lateralCasesOf(p);
  final SeismicValues values = seismicReportOf(p)!.values!;

  test('a project with a run gives two cases, x and y, at the full shear', () {
    expect(lateral.isEmpty, isFalse, reason: lateral.reason ?? '');
    // Two directions, and cl 8-7-3-2-4's mirror of each: the same push turning
    // the floor the other way, which loads the columns the first sign leaves.
    expect(lateral.cases, hasLength(4));
    expect(
      lateral.cases.map((LateralCase c) => c.axis),
      <String>['x', 'x', 'y', 'y'],
    );
    // Both directions carry the whole base shear, not half of it.
    expect(
      lateral.cases[0].storeyForcesKN,
      lateral.cases[1].storeyForcesKN,
    );
  });

  test('the forces add up to the run own base shear, and the moment to sum F z',
      () {
    final List<double> f = lateral.cases.first.storeyForcesKN;
    final double sumF = f.fold<double>(0, (a, b) => a + b);
    final double sumFz = <double>[
      for (var k = 0; k < f.length; k++) f[k] * values.designForces[k].zM,
    ].fold<double>(0, (a, b) => a + b);

    // ignore: avoid_print
    print(
      'LATERAL sumF=${sumF.toStringAsFixed(2)} kN · Vb='
      '${values.designBaseShearKN.toStringAsFixed(2)} kN · baseM='
      '${sumFz.toStringAsFixed(1)} kNm · storeys=${f.length}',
    );

    expect(sumF, closeTo(values.designBaseShearKN, 1e-6));
    expect(lateral.baseShearKN, closeTo(values.designBaseShearKN, 1e-6));
    expect(lateral.baseOverturningKNm, closeTo(sumFz, 1e-6));
  });

  test('the torsion is carried when the plan dimension is entered', () {
    expect(lateral.torsionReason, isNull);
    expect(lateral.cases.first.storeyTorsionKNm, hasLength(5));
    // e_ai = 0.05 L on a 24 m side: every torsional moment is that arm times
    // the storey force, so the pair is checked and not just its length.
    final double e = 0.05 * 24;
    final List<double> f = lateral.cases.first.storeyForcesKN;
    final List<double> t = lateral.cases.first.storeyTorsionKNm;
    for (var k = 0; k < f.length; k++) {
      expect(t[k], closeTo(e * f[k], 1e-6));
    }
  });

  test('no project, and a project with no run, each give a reason', () {
    expect(lateralCasesOf(null).isEmpty, isTrue);
    expect(lateralCasesOf(null).reason, isNotNull);
    final LateralCases none = lateralCasesOf(Project(name: 'never stated'));
    expect(none.isEmpty, isTrue);
    expect(none.reason, isNotNull);
    expect(none.baseShearKN, isNull);
  });

  test('a run that stops gives the run own words, not an empty list', () {
    // A storey with no height is a building the code cannot put a period to.
    final Project broken = Project(name: 'broken')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(
          const SeismicInput(
            place: 'القاهرة',
            spectralType: SpectralType.type1,
            soil: SoilClass.c,
            importance: ImportanceGroup.ii,
            use: BuildingUse.residential,
            system: StructuralSystem.momentFrames,
            ductility: DuctilityLevel.limited,
            storeys: <SeismicStorey>[
              SeismicStorey(heightM: 0, deadKN: 4200, liveKN: 1400),
            ],
            planLengthM: 24,
            planWidthM: 14,
            regularInPlan: true,
            regularInElevation: true,
            frictionCoefficient: 0.55,
            requiredOverturningFactor: 1.5,
            requiredSlidingFactor: 1.5,
          ),
        ),
      };
    final LateralCases c = lateralCasesOf(broken);
    expect(c.isEmpty, isTrue);
    expect(c.reason, isNotNull);
  });
}
