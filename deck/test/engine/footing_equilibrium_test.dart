// The footing's two equilibrium checks, and the load path that feeds them.
//
// 8-8-2-4 printed p.151 of ECP 201 says the building must be in equilibrium
// under the 8-5 combinations, especially overturning and sliding. It prints no
// factor, so the factors are inputs - and an input that is not stated is NOT
// COMPUTED, never a pass. The test holds all of it: the pass, the fail, the
// missing number, and the arithmetic that makes the horizontal load add up to
// the base shear instead of to something smaller.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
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
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(
        heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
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
  GridLines grid({int xLines = 4, int yLines = 3}) => GridLines(
        framesAlongX: yLines,
        columnsPerFrameAlongX: xLines,
        framesAlongY: xLines,
        columnsPerFrameAlongY: yLines,
      );

  // The count this fixture states is the one for X: every path built here is
  // `alongX: true`, and a fixture that wrote one number for both directions
  // would be handing the test a count the app no longer has.
  Project projectWith({int? framesX}) {
    final Project p = Project(name: 'Path')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    if (framesX != null) setFramesInDirection(p, framesX, alongX: true);
    return p;
  }

  test('the shares over every line add up to the base shear', () {
    final Project p = projectWith(framesX: 3);
    final double vb = designBaseShearKNOf(p)!;
    final LateralPath? path =
        lateralPathOf(p, footingsInFrame: 4, grid: grid(), alongX: true);
    expect(path, isNotNull);
    expect(path!.gridFrames, 3, reason: 'three lines along Y');
    expect(path.perFrameKN, closeTo(vb / 3, 1e-9));
    expect(path.footingsInFrame, 4);
    expect(path.perFootingKN, closeTo(vb / 12, 1e-9));
    // Every line, the resisting ones with their share and the rest with zero.
    expect(path.shares.length, 3);
    expect(path.shares.reduce((a, b) => a + b), closeTo(vb, 1e-9));
    expect(path.sharesSumToBaseShear, isTrue);
    expect(path.framesNotResisting, 0);
  });

  test('a divisor that is not the count loses part of the base shear', () {
    // The defect this check exists for: V_b divided by the grid's lines while
    // the engineer counted fewer. Built by hand, because that is the only way
    // to make the wrong divisor reach the check.
    const double vb = 1200;
    final LateralPath wrong = LateralPath(
      baseShearKN: vb,
      perFrameKN: vb / 5,
      framesInDirection: 3,
      footingsInFrame: 2,
      gridFrames: 5,
      gridFootings: 4,
    );
    expect(wrong.sharesSumToBaseShear, isFalse);
    expect(wrong.usable, isFalse);
    // Two fifths of the earthquake is the gap, and it is named as a number.
    expect(vb - wrong.sumOfSharesKN, closeTo(480, 1e-9));
  });

  test('a count larger than the building has is refused, not divided', () {
    final Project p = projectWith(framesX: 5);
    // The grid has three lines along Y, so five resisting frames is a
    // contradiction and the path is null rather than a share.
    expect(lateralPathOf(p, footingsInFrame: 2, grid: grid(), alongX: true),
        isNull);
    // And the lines that are not counted as resisting are a printed count.
    final Project fewer = projectWith(framesX: 2);
    final LateralPath? path =
        lateralPathOf(fewer, footingsInFrame: 2, grid: grid(), alongX: true);
    expect(path, isNotNull);
    expect(path!.framesNotResisting, 1);
    expect(path.shares.last, 0,
        reason: 'a line outside the lateral system carries no lateral load');
  });

  test('a link that is not stated is null and not a share of one', () {
    expect(
      lateralPathOf(projectWith(),
          footingsInFrame: 2, grid: grid(), alongX: true),
      isNull,
      reason: 'no frame count stated',
    );
    expect(
      lateralPathOf(projectWith(framesX: 2),
          footingsInFrame: null, grid: grid(), alongX: true),
      isNull,
    );
    expect(
      lateralPathOf(projectWith(framesX: 2),
          footingsInFrame: 2, grid: null, alongX: true),
      isNull,
      reason: 'no grid: nothing to check the count against',
    );
  });

  test('sliding passes, fails, and refuses to answer without its numbers', () {
    // N = 1000 + pad 200 + soil 100 = 1300, H = 100, mu = 0.55, factor 1.5:
    // capacity 715 against 150.
    final FootingEquilibrium pass = footingEquilibrium(
      axialKN: 1000,
      horizontalKN: 100,
      overturningMomentKNm: 200,
      footingBM: 2.4,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
      padWeightKN: 200,
      soilWeightKN: 100,
    );
    expect(pass.sliding.verdict, CheckVerdict.pass);
    expect(pass.sliding.value, closeTo(715, 1e-9));
    expect(pass.sliding.limit, closeTo(150, 1e-9));

    // The same footing under a horizontal load it cannot hold: 715 against
    // 1.5 x 550 = 825.
    final FootingEquilibrium fail = footingEquilibrium(
      axialKN: 1000,
      horizontalKN: 550,
      overturningMomentKNm: 200,
      footingBM: 2.4,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
      padWeightKN: 200,
      soilWeightKN: 100,
    );
    expect(fail.sliding.verdict, CheckVerdict.fail);
    // And the footing is not enlarged until it passes: the fail is the answer.
    expect(fail.overturning.verdict, CheckVerdict.pass);

    // No horizontal load and no weights: the row is not computed and it names
    // what it is missing. It must not throw on the way there - a user who
    // leaves a field empty reads a sentence, not a crash.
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
    expect(unknown.overturning.verdict, CheckVerdict.notComputed);
    expect(unknown.sliding.value, isNull,
        reason: 'a missing input is not a zero');
    expect(unknown.computed, isFalse);
    expect(unknown.sliding.noteEn, contains('the footing self weight'));
    expect(unknown.sliding.noteEn, contains('the soil weight on the footing'));
    // The Arabic note names what is missing and is built from keys, not typed
    // into the engine.
    expect(unknown.sliding.noteAr, contains('مش مدخل'));
  });

  test('overturning is N B / 2 against the factor times the moment', () {
    // N = 800 + pad 100 + soil 100 = 1000 on B = 2.0: the resistance is
    // N B / 2 = 1000 against 1.5 x 800 = 1200: fails.
    final FootingEquilibrium eq = footingEquilibrium(
      axialKN: 800,
      horizontalKN: 50,
      overturningMomentKNm: 800,
      footingBM: 2.0,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
      padWeightKN: 100,
      soilWeightKN: 100,
    );
    expect(eq.overturning.value, closeTo(1000, 1e-9));
    expect(eq.overturning.limit, closeTo(1200, 1e-9));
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
      padWeightKN: 0,
      soilWeightKN: 0,
    );
    expect(zero.overturning.verdict, CheckVerdict.notApplicable);
    expect(zero.sliding.verdict, CheckVerdict.notApplicable);
  });

  test('the footing carries the two checks, and no lateral case means none',
      () {
    FootingsConfig config() => FootingsConfig(
qAllow: 250,
          foundingDepth: 1.5,
          fcu: 25,
          fy: 400,
          serviceRatio: 1.4,
          columnBarMm: 16,
      soilDensity: 18,
      concreteDensity: 25,
    );
    FootingInput input({double? hKN}) => FootingInput(
          code: 'T1',
          type: FootingType.interior,
          puKN: 1000,
          deadKN: null,
          columnBMm: 400,
          columnHMm: 400,
          mxKNm: 0,
          myKNm: 0,
          seismicAxialKN: 900,
          horizontalKN: hKN,
          overturningMomentKNm: 60,
          frictionCoefficient: 0.55,
          requiredSlidingFactor: 1.5,
          requiredOverturningFactor: 1.5,
        );

    // A small horizontal load: the footing holds it.
    final FootingResult held =
        FootingsDesign(config(), [input(hKN: 100)]).results.first;
    expect(held.equilibrium, isNotNull);
    expect(held.equilibrium!.sliding.verdict, CheckVerdict.pass);
    expect(held.equilibrium!.overturning.verdict, CheckVerdict.pass);

    // The same footing under a load it cannot hold: reported, not resized.
    final FootingResult over =
        FootingsDesign(config(), [input(hKN: 900)]).results.first;
    expect(over.equilibrium!.sliding.verdict, CheckVerdict.fail);
    expect(over.sizeBM, held.sizeBM,
        reason: 'the footing must not grow until the check passes');

    // No horizontal load stated: NOT COMPUTED, and the size is the same size.
    final FootingResult none =
        FootingsDesign(config(), [input()]).results.first;
    expect(none.equilibrium!.sliding.verdict, CheckVerdict.notComputed);
    expect(none.sizeBM, held.sizeBM);
  });

  test('the stability factor on 0.90D is higher than on 0.90D - E_v', () {
    // The number the app used to print, against the number 8-8-2-4 asks for.
    // If the two are the same, the vertical component was not formed and the
    // change is a rename.
    final SeismicReport report = SeismicActions.run(_stated);
    final StabilityCheck? st = report.values?.stability;
    expect(st, isNotNull);
    expect(st!.verticalForceKN, isNotNull,
        reason: 'the vertical force must be formed for a stated type');
    expect(st.verticalForceKN, greaterThan(0));
    expect(st.axialMinKN, lessThan(st.axialGravityKN),
        reason: '0.90D - E_v is below 0.90D');
    final double oldFactor = st.axialGravityKN * 14 / 2 / st.overturningKNm;
    expect(st.overturningFactor, lessThan(oldFactor),
        reason: 'the check got harder, and the two numbers differ');
    final double oldSliding = 0.55 * st.axialGravityKN / st.slidingKN;
    expect(st.slidingFactor, lessThan(oldSliding));
  });

  test('uplift is named, not a bare failure', () {
    final FootingEquilibrium up = footingEquilibrium(
      axialKN: -40,
      horizontalKN: 30,
      overturningMomentKNm: 80,
      footingBM: 2.0,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
      padWeightKN: 0,
      soilWeightKN: 0,
    );
    expect(up.sliding.verdict, CheckVerdict.fail);
    expect(up.overturning.verdict, CheckVerdict.fail);
    expect(up.sliding.noteEn, contains('uplift'));
    expect(up.sliding.noteAr, contains('بتقلع'));
  });

  test('a pass outside the kern says what it did not check', () {
    // C4-G1's state: the factor passes at e/B = 0.324, and the base is in
    // partial contact. A green mark on its own reads as "the soil is fine",
    // so the row carries the sentence that says what the factor asked and what
    // it left to the pressure, which this engine refuses to compute here.
    final FootingEquilibrium outside = footingEquilibrium(
      axialKN: 1266.2,
      horizontalKN: 183.73,
      overturningMomentKNm: 1939.4,
      footingBM: 3.6,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
      padWeightKN: 243.0,
      soilWeightKN: 151.6,
    );
    expect(outside.overturning.verdict, CheckVerdict.pass);
    expect(outside.eccentricityOverB(3.6)!.toStringAsFixed(3), '0.324');
    expect(outside.overturning.noteEn, contains('outside the kern'));
    expect(outside.sliding.noteEn, contains('outside the kern'));
    expect(outside.overturning.noteEn, contains('6-7-2-1'));
    // The Arabic side exists too: a sentence in one language is a page that
    // cannot print in the other.
    //
    // Measured by the Arabic being there and being its own sentence, not by a
    // word inside it. The row carries two strings and no key, so a word is the
    // only handle it offers - and a word is a handle that breaks every time the
    // translation is improved. This assertion held 'kern' inside an Arabic
    // sentence and went red when the Arabic became «قلب القاعدة»: the sentence
    // got better and the test called it a defect.
    expect(outside.overturning.noteAr, isNotEmpty);
    expect(outside.overturning.noteAr, isNot(equals(outside.overturning.noteEn)),
        reason: 'the Arabic note is its own sentence, not the English one');
    expect(outside.sliding.noteAr, isNotEmpty);

    // Inside the kern there is nothing to explain, and the row says nothing.
    final FootingEquilibrium inside = footingEquilibrium(
      axialKN: 1266.2,
      horizontalKN: 183.73,
      overturningMomentKNm: 200,
      footingBM: 3.6,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
      padWeightKN: 243.0,
      soilWeightKN: 151.6,
    );
    expect(inside.eccentricityOverB(3.6)! < 1 / 6, isTrue);
    expect(inside.overturning.noteEn, isEmpty);
  });
}
