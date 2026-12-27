import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/seismic_engine.dart';

// Annex (8-ج) p.158, the alternative design spectrum of clause 8-4-2-6 p.126.
//
// The annex is three branches for T > T_B. Read against eq (8-12) to (8-14) of
// 8-4-2-5 they are the same three expressions, and that equality is the point
// of this file: the module computes both, prints both, and keeps the design
// spectrum as the default. A future edit to either side fails here instead of
// silently changing which curve the base shear came from.

SeismicInput _building({int storeys = 6, SoilClass soil = SoilClass.c}) =>
    SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: soil,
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
  final factors = SeismicActions.soilFactors(SpectralType.type1, SoilClass.c);
  const ag = 0.15;
  const gammaI = 1.0;
  const r = 4.25;

  test('the annex and the design spectrum are one curve beyond T_B', () {
    for (final t in [
      factors.tb + 0.001,
      (factors.tb + factors.tc) / 2,
      factors.tc,
      factors.tc + 0.001,
      (factors.tc + factors.td) / 2,
      factors.td,
      factors.td + 0.5,
      3.9,
    ]) {
      final design = SeismicActions.designSd(
        t: t,
        ag: ag,
        gammaI: gammaI,
        f: factors,
        r: r,
      );
      final annex = SeismicActions.annexDesignSd(
        t: t,
        ag: ag,
        gammaI: gammaI,
        f: factors,
        r: r,
      );
      expect(
        annex.sd,
        closeTo(design.sd, 1e-12),
        reason: 'T = $t: annex ${annex.sd} against design ${design.sd}',
      );
      expect(annex.floorApplied, design.floorApplied, reason: 'T = $t');
    }
  });

  test('the annex has three branches, and the floor is on the two long ones',
      () {
    SdPoint at(double t) => SeismicActions.annexDesignSd(
      t: t,
      ag: ag,
      gammaI: gammaI,
      f: factors,
      r: r,
    );
    expect(at(factors.tc).branch, '8-C-1');
    expect(at(factors.tc + 0.01).branch, '8-C-2');
    expect(at(factors.td + 0.01).branch, '8-C-3');

    // A small a_g puts the floor above the equation's own value on the long
    // branches, and the point says so rather than hiding it.
    final floored = SeismicActions.annexDesignSd(
      t: 3.9,
      ag: 0.02,
      gammaI: gammaI,
      f: factors,
      r: r,
    );
    expect(floored.floorApplied, isTrue);
    expect(floored.sd, closeTo(0.20 * 0.02 * gammaI, 1e-12));
  });

  test('a run with T > T_B prints the annex beside the design value, and a '
      'short building does not', () {
    final tall = SeismicActions.run(_building());
    final tallValues = tall.values!;
    expect(
      tallValues.periodS > tallValues.factors.tb,
      isTrue,
      reason: 'the six-storey case is the one the annex applies to',
    );
    expect(tall.steps.any((s) => s.key == 'annex8c'), isTrue);
    final note = tall.notes.firstWhere((n) => n.contains('الملحق (8-ج)'));
    expect(note, contains('كود ٢٠١'));
    expect(note, contains('ص.158'));
    expect(note, contains('8-4-2-5'));

    // A period from the analysis, typed as 0.02 s on a soil whose T_B is
    // 0.05 s: below T_B the clause does not reach, and the run says nothing
    // about the annex.
    final short = SeismicActions.run(
      SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        soil: SoilClass.a,
        importance: ImportanceGroup.iii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.limited,
        storeys: const [
          SeismicStorey(heightM: 3, deadKN: 1000, liveKN: 0, elasticDriftM: 0.0018),
        ],
        planLengthM: 20,
        planWidthM: 20,
        regularInPlan: true,
        regularInElevation: true,
        periodSource: PeriodSource.analysis,
        analysisPeriodS: 0.02,
        participatingMassRatio: 0.92,
        frictionCoefficient: 0.5,
        requiredOverturningFactor: 1.5,
        requiredSlidingFactor: 1.5,
      ),
    );
    final shortValues = short.values!;
    expect(shortValues.periodS > shortValues.factors.tb, isFalse);
    expect(short.steps.any((s) => s.key == 'annex8c'), isFalse);
    expect(short.notes.any((n) => n.contains('الملحق (8-ج)')), isFalse);
  });
}
