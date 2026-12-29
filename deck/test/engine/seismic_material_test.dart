// The construction type is an input, and the two numbers it moves are measured
// before and after rather than asserted to be "better".
//
// On 29 December the run took eta_v of table (8-4) p.123 from the drift nu of
// table (8-10) - 0.40 where the page prints 0.70 for reinforced concrete - and
// C_t of annex (8-B) p.156 from a fixed map that gave a lattice tower 0.085,
// the steel moment-frame row. Both errors were in the unconservative direction.
// The material is now a field of SeismicInput and both numbers are read from
// it. This file holds the five printed rows, the C_t mapping, and the two
// buildings measured twice.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';

/// Three storeys, moment frames, limited ductility, type (1) on soil C: the
/// same reference building the fixture uses.
SeismicInput _building({
  StructuralSystem system = StructuralSystem.momentFrames,
  StructuralMaterial material = StructuralMaterial.reinforcedConcrete,
}) =>
    SeismicInput(
      place: 'القاهرة',
      spectralType: SpectralType.type1,
      soil: SoilClass.c,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: system,
      ductility: DuctilityLevel.limited,
      material: material,
      storeys: const <SeismicStorey>[
        SeismicStorey(
            heightM: 3.1, deadKN: 2200, liveKN: 500, elasticDriftM: 0.004),
        SeismicStorey(
            heightM: 3.1, deadKN: 2100, liveKN: 500, elasticDriftM: 0.007),
        SeismicStorey(
            heightM: 3.1, deadKN: 1600, liveKN: 300, elasticDriftM: 0.009),
      ],
      planLengthM: 15,
      planWidthM: 12,
      regularInPlan: true,
      regularInElevation: true,
      frictionCoefficient: 0.5,
      requiredOverturningFactor: 1.5,
      requiredSlidingFactor: 1.5,
    );

void main() {
  test('the five rows of table (8-4) p.123, as printed', () {
    expect(
      <double>[for (final m in StructuralMaterial.values) m.etaV],
      <double>[1.00, 0.75, 0.70, 0.75, 0.65],
    );
    expect(
      <double>[for (final m in StructuralMaterial.values) m.eta],
      <double>[1.20, 1.05, 1.00, 1.05, 0.95],
    );
    // The default is a printed row and not a zero: the app designs concrete.
    expect(const SeismicInput().material, StructuralMaterial.reinforcedConcrete);
    expect(StructuralMaterial.reinforcedConcrete.etaV, 0.70);
  });

  test('C_t of annex (8-B) p.156 follows the system and the material', () {
    double ct(StructuralSystem s, StructuralMaterial m) =>
        SeismicActions.periodCoefficient(s, m);

    // 0.085 - a steel space frame resisting moments, and nothing else.
    expect(ct(StructuralSystem.momentFrames, StructuralMaterial.steelWelded),
        0.085);
    expect(ct(StructuralSystem.momentFrames, StructuralMaterial.steelBolted),
        0.085);
    // 0.075 - a concrete space frame, or a steel frame with concentric bracing.
    expect(
        ct(StructuralSystem.momentFrames, StructuralMaterial.reinforcedConcrete),
        0.075);
    expect(
        ct(StructuralSystem.simpleFramesBracedFrames,
            StructuralMaterial.steelWelded),
        0.075);
    // 0.050 - everything else, the lattice tower among them. It used to be
    // 0.085: the longest period of the three, so the smallest base shear.
    expect(ct(StructuralSystem.latticeTowers, StructuralMaterial.steelWelded),
        0.050);
    expect(ct(StructuralSystem.latticeTowers, StructuralMaterial.steelBolted),
        0.050);
    expect(
        ct(StructuralSystem.bearingWallsRcShearWalls,
            StructuralMaterial.reinforcedConcrete),
        0.050);
    expect(
        ct(StructuralSystem.minaretsChimneysSilos,
            StructuralMaterial.reinforcedConcrete),
        0.050);
    // A concrete braced frame is not a printed row either.
    expect(
        ct(StructuralSystem.simpleFramesBracedFrames,
            StructuralMaterial.reinforcedConcrete),
        0.050);
  });

  test('the vertical force reads the material, not the drift nu', () {
    final SeismicValues v = SeismicActions.run(_building()).values!;
    final double weight = v.weightKN;
    final double printed = SeismicActions.verticalBaseShearKN(
      t: v.periodS,
      avg: SeismicActions.verticalAgRatio(SpectralType.type1) * v.agG,
      gammaI: v.gammaI,
      etaV: StructuralMaterial.reinforcedConcrete.etaV,
      weightKN: weight,
    )!;
    final double drift = SeismicActions.verticalBaseShearKN(
      t: v.periodS,
      avg: SeismicActions.verticalAgRatio(SpectralType.type1) * v.agG,
      gammaI: v.gammaI,
      etaV: 0.40,
      weightKN: weight,
    )!;
    expect(v.stability!.verticalForceKN, printed);
    expect(printed, greaterThan(drift));
    // 0.70 / 0.40 on the same spectrum, so exactly 1.75 times the force.
    expect(printed / drift, closeTo(1.75, 1e-9));
  });

  test('the reference building before and after, both numbers', () {
    final SeismicValues v = SeismicActions.run(_building()).values!;
    final StabilityCheck st = v.stability!;

    // After: the run's own numbers.
    final double eVAfter = st.verticalForceKN!;
    final double nAfter = st.axialMinKN;
    // Before: the same run with eta_v taken from the drift nu, 0.40, which is
    // what the engine passed until 29 December. The rest of the arithmetic is
    // the run's: N = 0.90 D - E_v, the resisting moment is N B / 2.
    final double eVBefore = SeismicActions.verticalBaseShearKN(
      t: v.periodS,
      avg: SeismicActions.verticalAgRatio(SpectralType.type1) * v.agG,
      gammaI: v.gammaI,
      etaV: 0.40,
      weightKN: v.weightKN,
    )!;
    final double nBefore = st.axialGravityKN - eVBefore;
    final double b = 2 * st.resistingKNm / nAfter;
    final double overBefore = (nBefore * b / 2) / st.overturningKNm;
    final double slideBefore = (0.5 * nBefore) / st.slidingKN;

    // ignore: avoid_print
    print('E_v ${eVBefore.toStringAsFixed(2)} -> ${eVAfter.toStringAsFixed(2)} kN'
        ' · N ${nBefore.toStringAsFixed(2)} -> ${nAfter.toStringAsFixed(2)} kN'
        ' · overturning ${overBefore.toStringAsFixed(3)} -> '
        '${st.overturningFactor.toStringAsFixed(3)}'
        ' · sliding ${slideBefore.toStringAsFixed(3)} -> '
        '${st.slidingFactor.toStringAsFixed(3)}'
        ' · T1 ${v.periodS.toStringAsFixed(4)} s'
        ' · Sd ${v.sdG.toStringAsFixed(5)} g'
        ' · Vb ${v.baseShearKN.toStringAsFixed(2)} kN'
        ' · design ${v.designBaseShearKN.toStringAsFixed(2)} kN'
        ' · C_t ${v.ct}');

    expect(eVAfter, greaterThan(eVBefore));
    expect(nAfter, lessThan(nBefore));
    expect(st.overturningFactor, lessThan(overBefore));
    expect(st.slidingFactor, lessThan(slideBefore));
  });

  test('a lattice tower: the period and the shear before and after', () {
    final SeismicValues v = SeismicActions.run(
      _building(system: StructuralSystem.latticeTowers),
    ).values!;
    final double heightM = 3.1 * 3;
    final double tBefore =
        SeismicActions.codePeriod(ct: 0.085, heightM: heightM);
    final SdPoint sdBefore = SeismicActions.designSd(
      t: tBefore,
      ag: v.agG,
      gammaI: v.gammaI,
      f: v.factors,
      r: v.r,
    );
    // ignore: avoid_print
    print('tower T1 ${tBefore.toStringAsFixed(4)} -> '
        '${v.periodS.toStringAsFixed(4)} s'
        ' · Sd ${sdBefore.sd.toStringAsFixed(5)} -> ${v.sdG.toStringAsFixed(5)} g'
        ' · Vb ${(sdBefore.sd * v.lambda * v.weightKN).toStringAsFixed(2)} -> '
        '${v.baseShearKN.toStringAsFixed(2)} kN'
        ' · C_t 0.085 -> ${v.ct}');
    expect(v.ct, 0.050);
    expect(v.periodS, lessThan(tBefore));
  });
}
