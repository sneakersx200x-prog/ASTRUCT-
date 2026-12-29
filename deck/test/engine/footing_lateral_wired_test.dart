// The four numbers the user asked for, on one footing, in one line: the shear,
// the moment, the sliding check and the overturning check, with the name of the
// case that governed them.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_seismic.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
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
  final Project p = Project(name: 'wired')
    ..modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_stated),
    };
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  final BuildingModel model = BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );

  test('a footing carries its own column\'s shear and moment, and the checks '
      'compute', () {
    final FootingsDesign design = footingsForModel(
      model,
      config: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      seismic: footingSeismicOf(p),
      lateralCases: lateralCasesOf(p).cases,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    expect(design.inputs, isNotEmpty, reason: design.skipped.join(', '));

    final FootingResult worst = design.results.reduce(
      (FootingResult a, FootingResult b) =>
          (a.equilibrium?.horizontalKN ?? 0) >=
              (b.equilibrium?.horizontalKN ?? 0)
          ? a
          : b,
    );
    final FootingEquilibrium e = worst.equilibrium!;
    // ignore: avoid_print
    print(
      'FOOTING ${worst.code}: H=${e.horizontalKN?.toStringAsFixed(2)} kN · '
      'M=${e.momentKNm?.toStringAsFixed(1)} kNm · '
      'case=${e.lateralCaseName} · B=${worst.sizeBM} · '
      'N ${e.axialKN?.toStringAsFixed(1)} + pad '
      '${e.padWeightKN?.toStringAsFixed(1)} + soil '
      '${e.soilWeightKN?.toStringAsFixed(1)} = '
      '${e.resistingKN?.toStringAsFixed(1)} · '
      'e=${e.eccentricityM?.toStringAsFixed(3)} m · '
      'e/B=${e.eccentricityOverB(worst.sizeBM)?.toStringAsFixed(3)} '
      '(kern B/6=0.167, resultant '
      '${(e.eccentricityOverB(worst.sizeBM) ?? 0) <= 1 / 6 ? 'inside' : 'outside'}) · '
      'sliding=${e.sliding.verdict.name} '
      '${e.sliding.value?.toStringAsFixed(2)}/'
      '${e.sliding.limit?.toStringAsFixed(2)} · '
      'overturning=${e.overturning.verdict.name} '
      '${e.overturning.value?.toStringAsFixed(1)}/'
      '${e.overturning.limit?.toStringAsFixed(1)}',
    );

    // The eccentricity is printed beside the verdict because a PASS on the
    // factor alone does not say where the resultant sits. This footing sits
    // outside the kern (e/B above 1/6), so the base is in partial contact even
    // though both factors pass: the number is pinned here so a later change to
    // the weights or the moment cannot move it silently.
    // The footing named here is the one the pin below describes. Two footings
    // sat within 0.2 % of each other on shear, so the largest-shear pick moved
    // from C4 to C1 when the weights moved; naming it keeps that move loud.
    expect(worst.code, 'C1-G1');
    expect(e.eccentricityM, isNotNull);
    // 1.718 after the port, 1.751 on deck-main: the service axial on every
    // footing rose about 10 % (C1 714.3 -> 799.3 kN) because the port carries
    // the deeper beams and the base dead load, while the moment stayed put
    // (1941.6 -> 2010.1 kNm), so e fell. C4 went 1.168 -> 1.079.
    expect(e.eccentricityM!.toStringAsFixed(3), '1.718');
    expect(e.eccentricityOverB(worst.sizeBM)!.toStringAsFixed(3), '0.484');

    // The kern, under the lateral case: the resultant is outside it, and the
    // row is a question for the engineer, not a pass. The print gives no rule
    // for the lifted base, and the app does not invent one.
    expect(e.outsideKern, isTrue);
    expect(e.eccentricityRatio!.toStringAsFixed(3), '0.484');
    expect(e.kern.verdict, CheckVerdict.review,
        reason: 'a tick here says the base is wholly in compression, and it is '
            'not');
    expect(e.kern.noteEn, isNotEmpty);
    expect(e.kern.noteAr, isNotEmpty);

    expect(e.computed, isTrue, reason: 'both checks must compute');
    expect(e.horizontalKN, isNotNull);
    expect(e.momentKNm, isNotNull);
    expect(e.lateralCaseName, isNotNull);
    // A moment of zero would be the pinned base reaction being used as the
    // answer: the force arrives above the base, so the footing turns over.
    expect(e.momentKNm!.abs(), greaterThan(0));
  });

  test('no lateral case, no check: not computed, never zero', () {
    final FootingsDesign design = footingsForModel(
      model,
      config: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      seismic: footingSeismicOf(p),
      // The case list is required and this test is the empty one: no case, no
      // horizontal force, and the check says so instead of reading zero.
      lateralCases: const [],
    );
    for (final FootingResult r in design.results) {
      expect(r.equilibrium?.horizontalKN, isNull, reason: r.code);
      expect(r.equilibrium?.momentKNm, isNull, reason: r.code);
      expect(r.equilibrium?.computed, isFalse, reason: r.code);
    }
  });
}
