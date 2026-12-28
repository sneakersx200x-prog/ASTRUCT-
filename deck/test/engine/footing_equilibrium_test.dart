// The footing's two equilibrium checks, and the load path that feeds them.
//
// 8-8-2-4 printed p.151 of ECP 201 says the building must be in equilibrium
// under the 8-5 combinations, especially overturning and sliding. It prints no
// factor, so the factors are inputs - and an input that is not stated is NOT
// COMPUTED, never a pass. The test holds all of it: the pass, the fail, the
// missing number, and the arithmetic that makes the horizontal load add up to
// the base shear instead of to something smaller.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_seismic.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/check.dart';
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
  test('the horizontal load reaches the footing and adds back up to V_b', () {
    final Project p = Project(name: 'Path')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    setFramesInDirection(p, 4);
    final double vb = designBaseShearKNOf(p)!;

    final LateralPath? path = lateralPathOf(p, columnsInFrame: 2);
    expect(path, isNotNull);
    expect(path!.perFrameKN, closeTo(vb / 4, 1e-9));
    expect(path.perFootingKN, closeTo(vb / 8, 1e-9));
    // The conservation the whole check rests on: what arrives at the footings
    // is the base shear, exactly, and the residual is zero.
    expect(path.conservationKN, closeTo(0, 1e-9));
    expect(path.footingConservationKN, closeTo(0, 1e-9));
    expect(footingHorizontalKN(p, columnsInFrame: 2), closeTo(vb / 8, 1e-9));
  });

  test('a link that is not stated is null and not a share of one', () {
    final Project p = Project(name: 'Path, no frames')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    expect(footingHorizontalKN(p, columnsInFrame: 2), isNull);
    expect(lateralPathOf(p, columnsInFrame: 2), isNull);
    setFramesInDirection(p, 3);
    expect(footingHorizontalKN(p, columnsInFrame: null), isNull);
    expect(lateralPathOf(p, columnsInFrame: 0), isNull);
  });

  test('sliding passes, fails, and refuses to answer without its numbers', () {
    // N = 1000, H = 100, mu = 0.55, factor 1.5: capacity 550 against 150.
    final FootingEquilibrium pass = footingEquilibrium(
      axialKN: 1000,
      horizontalKN: 100,
      overturningMomentKNm: 200,
      footingBM: 2.4,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
    );
    expect(pass.sliding.verdict, CheckVerdict.pass);
    expect(pass.sliding.value, closeTo(550, 1e-9));
    expect(pass.sliding.limit, closeTo(150, 1e-9));

    // The same footing under a horizontal load it cannot hold: 550 against 600.
    final FootingEquilibrium fail = footingEquilibrium(
      axialKN: 1000,
      horizontalKN: 400,
      overturningMomentKNm: 200,
      footingBM: 2.4,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
    );
    expect(fail.sliding.verdict, CheckVerdict.fail);
    // And the footing is not enlarged until it passes: the fail is the answer.
    expect(fail.overturning.verdict, CheckVerdict.pass);

    final FootingEquilibrium unknown = footingEquilibrium(
      axialKN: 1000,
      horizontalKN: null,
      overturningMomentKNm: 200,
      footingBM: 2.4,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
    );
    expect(unknown.sliding.verdict, CheckVerdict.notComputed);
    expect(unknown.sliding.value, isNull,
        reason: 'a missing input is not a zero');
    expect(unknown.computed, isFalse);
    // The Arabic note names what is missing and is built from keys, not typed
    // into the engine.
    expect(unknown.sliding.noteAr, contains('مش مدخل'));
  });

  test('overturning is N B / 2 against the factor times the moment', () {
    // N = 800, B = 2.0: resisting 800 against 1.5 * 600 = 900: fails.
    final FootingEquilibrium eq = footingEquilibrium(
      axialKN: 800,
      horizontalKN: 50,
      overturningMomentKNm: 600,
      footingBM: 2.0,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
    );
    expect(eq.overturning.value, closeTo(800, 1e-9));
    expect(eq.overturning.limit, closeTo(900, 1e-9));
    expect(eq.overturning.verdict, CheckVerdict.fail);
    // A stated factor of zero is not a check: nothing is being asked.
    final FootingEquilibrium zero = footingEquilibrium(
      axialKN: 800,
      horizontalKN: 0,
      overturningMomentKNm: 0,
      footingBM: 2.0,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
    );
    expect(zero.overturning.verdict, CheckVerdict.notApplicable);
    expect(zero.sliding.verdict, CheckVerdict.notApplicable);
  });
}
