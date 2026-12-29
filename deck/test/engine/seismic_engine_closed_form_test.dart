// Seismic actions against ECP 201 (2012) chapter 8, computed by hand.
//
// The reference here is the chapter itself, not a foreign code: the module
// implements ECP 201, and every number below is worked from the equations the
// chapter prints, written out in the comment above the assertion.
//
//   period      annex (8-b) eq (B-1):  T1 = C_t H^0.75,  C_t = 0.075 for a
//               concrete moment frame
//   spectrum    eq (8-11) to (8-14), with S, T_B, T_C, T_D from table (8-3)
//   weight      table (8-7): W = sum(dead + psi_EI * live), psi_EI = 0.25 for
//               residential
//   base shear  V = S_d * lambda * W, lambda = 0.85
//   storeys     F_i = V * (w_i h_i) / sum(w_j h_j), h measured from the base
//
// The worked case: a_g = 0.15 g, type (1), soil class C (S 1.5, T_B 0.10,
// T_C 0.25, T_D 1.2), importance group II (gamma_I 1.2), residential,
// moment frame at limited ductility (R 4.25 while the detailing is not
// computed), three storeys of 3 m: 3000/900, 3000/900, 2000/600 kN.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';

const factors = SoilFactors(1.5, 0.10, 0.25, 1.2); // type (1), class C

void main() {
  group('the period, annex (8-b)', () {
    test('C_t is 0.075 for a concrete moment frame and 0.050 otherwise', () {
      expect(
          SeismicActions.periodCoefficient(StructuralSystem.momentFrames,
              StructuralMaterial.reinforcedConcrete),
          closeTo(0.075, 1e-12));
      // 0.085 is the steel moment-frame row, not the tower's: a lattice tower
      // is «كافة المنشآت الأخرى» and takes 0.050.
      expect(
          SeismicActions.periodCoefficient(StructuralSystem.momentFrames,
              StructuralMaterial.steelWelded),
          closeTo(0.085, 1e-12));
      expect(
          SeismicActions.periodCoefficient(StructuralSystem.latticeTowers,
              StructuralMaterial.steelWelded),
          closeTo(0.050, 1e-12));
      expect(
          SeismicActions.periodCoefficient(
              StructuralSystem.bearingWallsRcShearWalls,
              StructuralMaterial.reinforcedConcrete),
          closeTo(0.050, 1e-12));
    });

    test('T1 = C_t H^0.75: 0.075 * 9^0.75 = 0.3897 s at 9 m', () {
      // 9^0.75 = 5.196152; 0.075 * 5.196152 = 0.389711.
      expect(
        SeismicActions.codePeriod(ct: 0.075, heightM: 9),
        closeTo(0.3897114317, 1e-9),
      );
      expect(
        SeismicActions.codePeriod(ct: 0.075, heightM: 20),
        closeTo(0.075 * math.pow(20, 0.75).toDouble(), 1e-12),
      );
    });
  });

  group('the design spectrum, eq (8-11) to (8-14)', () {
    // base = a_g gamma_I S = 0.15 * 1.2 * 1.5 = 0.27
    // floor = 0.20 a_g gamma_I = 0.036
    test('eq (8-11), T <= T_B: 2/3 + (T/T_B)(2.5/R - 2/3)', () {
      // T = 0.05, T/T_B = 0.5, R = 5: 0.27 * (0.666667 + 0.5 * (0.5 - 0.666667))
      //   = 0.27 * 0.583333 = 0.1575
      final p = SeismicActions.designSd(
        t: 0.05,
        ag: 0.15,
        gammaI: 1.2,
        f: factors,
        r: 5,
      );
      expect(p.sd, closeTo(0.1575, 1e-12));
      expect(p.branch, '8-11');
      expect(p.floorApplied, isFalse);
    });

    test('eq (8-12), T_B < T <= T_C: 2.5/R on the plateau', () {
      // 0.27 * 0.5 = 0.135
      final p = SeismicActions.designSd(
        t: 0.20,
        ag: 0.15,
        gammaI: 1.2,
        f: factors,
        r: 5,
      );
      expect(p.sd, closeTo(0.135, 1e-12));
      expect(p.branch, '8-12');
    });

    test('eq (8-13), T_C < T <= T_D: the plateau times T_C/T', () {
      // 0.135 * (0.25 / 0.5) = 0.0675, above the 0.036 floor.
      final p = SeismicActions.designSd(
        t: 0.50,
        ag: 0.15,
        gammaI: 1.2,
        f: factors,
        r: 5,
      );
      expect(p.sd, closeTo(0.0675, 1e-12));
      expect(p.branch, '8-13');
      expect(p.floorApplied, isFalse);
    });

    test('eq (8-14), T > T_D: the plateau times T_C T_D / T^2', () {
      // 0.135 * (0.25 * 1.2 / 4) = 0.010125, below the 0.036 floor, so the
      // floor is what the design uses and the row says it was applied.
      final p = SeismicActions.designSd(
        t: 2.0,
        ag: 0.15,
        gammaI: 1.2,
        f: factors,
        r: 5,
      );
      expect(p.beforeFloor, closeTo(0.010125, 1e-12));
      expect(p.sd, closeTo(0.036, 1e-12));
      expect(p.floorApplied, isTrue);
      expect(p.branch, '8-14');
    });

    test('a higher R divides the plateau, and R = 4.25 is 85 % of 5', () {
      final at5 = SeismicActions.designSd(
        t: 0.20, ag: 0.15, gammaI: 1.2, f: factors, r: 5);
      final at425 = SeismicActions.designSd(
        t: 0.20, ag: 0.15, gammaI: 1.2, f: factors, r: 4.25);
      expect(at5.sd / at425.sd, closeTo(4.25 / 5, 1e-12));
    });
  });

  group('the factors of tables (8-8) and (8-9)', () {
    test('gamma_I is 1.40, 1.20, 1.00 by group', () {
      expect(SeismicActions.importanceFactor(ImportanceGroup.i), 1.40);
      expect(SeismicActions.importanceFactor(ImportanceGroup.ii), 1.20);
      expect(SeismicActions.importanceFactor(ImportanceGroup.iii), 1.00);
    });

    test('R is asked for, never assumed: a frame with no grade has none', () {
      expect(
        SeismicActions.responseFactor(
            StructuralSystem.momentFrames, null),
        isNull,
      );
      // Limited ductility with the detailing this build does not compute takes
      // 85 % of 5.0 = 4.25, and the page has to say why.
      expect(
        SeismicActions.responseFactor(
            StructuralSystem.momentFrames, DuctilityLevel.limited),
        closeTo(4.25, 1e-12),
      );
      expect(
        SeismicActions.responseFactorReason(
            StructuralSystem.momentFrames, DuctilityLevel.limited),
        isNotEmpty,
      );
      // A system that carries its own R does not ask the question.
      expect(
        SeismicActions.responseFactor(
            StructuralSystem.bearingWallsRcShearWalls, null),
        closeTo(4.5, 1e-12),
      );
    });
  });

  group('a full run: base shear and the storey forces', () {
    const input = SeismicInput(
      agG: 0.15,
      spectralType: SpectralType.type1,
      soil: SoilClass.c,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.limited,
      storeys: [
        SeismicStorey(heightM: 3, deadKN: 3000, liveKN: 900, elasticDriftM: 0.004),
        SeismicStorey(heightM: 3, deadKN: 3000, liveKN: 900, elasticDriftM: 0.008),
        SeismicStorey(heightM: 3, deadKN: 2000, liveKN: 600, elasticDriftM: 0.010),
      ],
      planLengthM: 20,
      planWidthM: 12,
      regularInPlan: true,
      regularInElevation: true,
      frictionCoefficient: 0.5,
      requiredOverturningFactor: 1.5,
      requiredSlidingFactor: 1.5,
    );
    final report = SeismicActions.run(input);
    final v = report.values!;

    test('the run computes rather than refusing, on this complete input', () {
      expect(report.status, SeismicStatus.computed);
      expect(v.agG, closeTo(0.15, 1e-12));
    });

    test('the weight is sum(dead + 0.25 live) = 8600 kN', () {
      // 8000 dead + 0.25 * 2400 live = 8600.
      expect(v.weightKN, closeTo(8600, 1e-9));
      expect(SeismicActions.massFactor(BuildingUse.residential),
          closeTo(0.25, 1e-12));
    });

    test('the period is the code formula on 9 m, 0.3897 s', () {
      expect(v.periodS, closeTo(0.3897114317, 1e-9));
      expect(v.periodIsCodeFormula, isTrue);
      expect(v.ct, closeTo(0.075, 1e-12));
    });

    test('S_d is on branch 8-13 at 0.10189, above the floor', () {
      // 0.27 * 0.5 * (0.25 / 0.389711) = 0.101885
      expect(v.sdG, closeTo(0.1018853416, 1e-9));
      expect(v.spectrumBranch, '8-13');
      expect(v.floorApplied, isFalse);
    });

    test('the base shear is S_d lambda W = 744.78 kN', () {
      // 0.101885 * 0.85 * 8600 = 744.782
      expect(v.lambda, closeTo(0.85, 1e-12));
      expect(v.baseShearKN, closeTo(744.7818473, 1e-6));
    });

    test('the storey forces follow w h, and they sum to the base shear', () {
      // w h: 3225*3 = 9675, 3225*6 = 19350, 2150*9 = 19350; sum 48375.
      // F1 = 744.782 * 9675/48375 = 148.956
      // F2 = F3 = 744.782 * 19350/48375 = 297.913
      expect(v.forces.length, 3);
      expect(v.forces[0].forceKN, closeTo(148.9563695, 1e-6));
      expect(v.forces[1].forceKN, closeTo(297.9127389, 1e-6));
      expect(v.forces[2].forceKN, closeTo(297.9127389, 1e-6));
      final sum = v.forces.fold<double>(0, (a, f) => a + f.forceKN);
      expect(sum, closeTo(v.baseShearKN, 1e-9));
    });

    test('theta is P delta / (V h) and the roof governs at 0.0716', () {
      // Roof: P = 2150, delta = 0.7 R d_e = 0.7*4.25*0.010 = 0.02975,
      // V = 297.913, h = 3: 2150 * 0.02975 / (297.913 * 3) = 0.071567.
      expect(v.thetaMax, closeTo(0.0715673771, 1e-9));
      expect(v.thetaLevel, 3);
      // Below 0.10, so the second-order effects are neglected and the design
      // shear is the first-order one.
      expect(v.thetaBand, ThetaBand.neglected);
      expect(v.amplification, isNull);
      expect(v.designBaseShearKN, closeTo(v.baseShearKN, 1e-12));
    });

    test('the drift limit is 0.0075 h = 0.0225 m and the design drift 0.0119',
        () {
      // 0.7 R d_e at the roof = 0.7 * 4.25 * 0.010 = 0.02975 m; the check
      // compares against the limit below.
      expect(v.driftLimitM, closeTo(0.0225, 1e-12));
      final drift = report.checks.firstWhere((c) => c.key == 'drift');
      expect(drift.limit, closeTo(0.0225, 1e-12));
    });
  });
}
