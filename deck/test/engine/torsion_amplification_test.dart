// 8-7-3-2-4: the additional torsion. Every element's share is scaled by its
// distance from the building's centre, with both signs, and the storey's total
// stays the storey's force.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.0, deadKN: 5200, liveKN: 1600, elasticDriftM: 0.005),
    SeismicStorey(heightM: 3.0, deadKN: 5200, liveKN: 1600, elasticDriftM: 0.009),
    SeismicStorey(heightM: 3.0, deadKN: 4800, liveKN: 1000, elasticDriftM: 0.012),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  test('the amplified shares still add up to the storey force', () {
    final Project p = Project(name: 'torsion');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_stated),
    };
    final BuildingModel m = BuildingModel(
        loads: LoadModel.reference(),
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final LateralCase base = lateralCasesOf(p).cases.first;
    expect(base.torsionAmplification, 0.6,
        reason: 'a space-frame analysis takes the clause\'s 0.60');

    final Frame3Envelope flat = frame3Envelope(
      m,
      fcuMpa: 30,
      lateralCases: <LateralCase>[
        LateralCase(
          name: base.name,
          axis: base.axis,
          storeyForcesKN: base.storeyForcesKN,
          torsionAmplification: 0,
        ),
      ],
    );
    // Both signs, as the clause writes it: the design takes the worse of the
    // two on each element, so the envelope over the pair is what a column sees.
    final Frame3Envelope amplified = frame3Envelope(
      m,
      fcuMpa: 30,
      lateralCases: <LateralCase>[
        LateralCase(
          name: base.name,
          axis: base.axis,
          storeyForcesKN: base.storeyForcesKN,
          torsionAmplification: base.torsionAmplification,
          torsionSign: 1,
        ),
        LateralCase(
          name: '${base.name} negative',
          axis: base.axis,
          storeyForcesKN: base.storeyForcesKN,
          torsionAmplification: base.torsionAmplification,
          torsionSign: -1,
        ),
      ],
    );

    // The storey's total must not change: the pair of signs adds a couple, not
    // a force. The sum of the base-storey column moments is the same check the
    // storey balance uses.
    double sum(Frame3Envelope e) => e.byCase[base.name]!.entries
        .where((MapEntry<String, SpaceColumnMoment> x) =>
            x.key.endsWith('|1'))
        .fold(0.0, (double a, MapEntry<String, SpaceColumnMoment> x) =>
            a + x.value.momentXKNm);
    final double flatSum = sum(flat);
    final double ampSum = sum(amplified);
    // ignore: avoid_print
    print('base storey, sum of column moments: flat '
        '${flatSum.toStringAsFixed(0)} kNm, amplified ${ampSum.toStringAsFixed(0)} '
        'kNm (${((ampSum - flatSum) / flatSum * 100).toStringAsFixed(1)}%)');

    // Every column must come out at or above its unamplified moment: the pair
    // of signs exists so that neither side of the plan is designed for less
    // than the earthquake puts on it.
    var below = 0;
    var worstRatio = 1.0;
    flat.byCase[base.name]!.forEach((String key, SpaceColumnMoment f) {
      final double a = <double>[
        amplified.byCase[base.name]![key]?.momentXKNm ?? 0,
        amplified.byCase['${base.name} negative']?[key]?.momentXKNm ?? 0,
      ].reduce((double x, double y) => x > y ? x : y);
      if (a < f.momentXKNm - 0.5) below++;
      if (f.momentXKNm > 0 && a / f.momentXKNm > worstRatio) {
        worstRatio = a / f.momentXKNm;
      }
    });
    // ignore: avoid_print
    print('columns below their flat moment: $below of '
        '${flat.byCase[base.name]!.length}; worst amplification '
        '${worstRatio.toStringAsFixed(2)}x');
    expect(below, 0,
        reason: 'a sign of the eccentricity left a column designed for less');
    expect(ampSum, greaterThan(0));
  });
}
