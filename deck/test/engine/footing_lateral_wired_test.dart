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
import 'package:astruct/engine/results/footing_seismic.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import '../support/footing_refusal.dart';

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
  // A moment-frame building is unbraced in both directions (cl 6-4-2, p.6-41);
  // with the answer absent the column engine refuses every column and the
  // footing set comes back empty, so the rows below read an empty list.
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  // The cover, which the column design refuses without: `columnsConfigOf` builds
  // `coverMm = 0` when the project has not written `cover/column`, and the
  // refusal comes before the loads. With nobody stating it every column is
  // refused, the footing set comes back empty, and the test reads the empty set
  // as an answer.
  p.setValue('cover', 'column', 25);
  p.setValue('cover', 'beam', 25);
  p.setValue('cover', 'crackSection', 'second');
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

  test('a footing carries its own column\'s shear and moment, and the checks '
      'compute', () {
    final FootingsDesign design = footingsForModel(
      model,
      seismic: footingSeismicOf(p),
      lateralCases: lateralCasesOf(p).cases,
      fcuForBeams: 30,
      fyForBeams: 400,
      config: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ).fcu,
      fy: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ).fy,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    expect(design.inputs, isNotEmpty, reason: whyNoFootings(design));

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
    //
    // Moved on 29 December from 1.168 to 1.192, and the reason is in the run:
    // the vertical seismic force E_v had been computed with the drift nu
    // (0.40) where table (8-4) prints eta_v = 0.70 for reinforced concrete, so
    // N = 0.90 D - E_v was 170 kN too large and the resultant sat 24 mm
    // closer to the centre. The pin follows the corrected force.
    //
    // Moved again, to 1.286, when deadPartKNm stopped dividing the live area
    // load by a span's share: the column's dead fell from 535.1 kN to 408.8,
    // the stabilising dead on this footing fell with it, and the resultant
    // moved out. The eccentricity is computed on the corrected dead.
    //
    // Moved to 1.841 when the frame started solving on cl. 6-1(ي)'s effective
    // second moments. The reactions themselves moved about one per cent, but
    // this row is chosen by the largest H and the two largest were a tie:
    // C4-G1 at 183.73 kN against C1-G1 at 182.21. The one per cent crossed
    // them, so the row this test reads is now C1-G1 - a corner column carrying
    // 654.5 kN of axial against C4's 1113.2 - and the same order of moment on
    // 41 per cent less axial puts the resultant at e/B 0.511, past the middle
    // of the base and not merely outside the kern.
    //
    // A row chosen by the largest H is a row chosen by a near-tie, and the two
    // neighbours carry very different axial. That fragility is the finding
    // here, not the eccentricity itself.
    expect(e.eccentricityM, isNotNull);
    expect(e.eccentricityM!.toStringAsFixed(3), '1.841');
    expect(e.eccentricityOverB(worst.sizeBM)!.toStringAsFixed(3), '0.511');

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
      seismic: footingSeismicOf(p),
      config: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ).fcu,
      fy: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ).fy,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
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
