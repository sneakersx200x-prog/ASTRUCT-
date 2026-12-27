// Eqs (8-2) to (8-5), printed 122, read on the page on 26 December. The
// elastic spectrum, with table (8-4)'s damping correction and no R.

import 'package:astruct/seismic_engine.dart';
import 'package:flutter_test/flutter_test.dart';

// Soil C, type (1): S = 1.50, T_B = 0.10, T_C = 0.25, T_D = 1.20 (table 8-3).
const _c = SoilFactors(1.50, 0.10, 0.25, 1.20);
const _ag = 0.15;
const _gi = 1.00;
const _eta = 1.00; // reinforced concrete, table (8-4)

void main() {
  group('the elastic spectrum, eqs (8-2) to (8-5) p.122', () {
    test('the plateau is 2.5 a_g gamma_I S eta, by hand', () {
      // 2.5 × 0.15 × 1.00 × 1.50 × 1.00 = 0.5625 g.
      final p = SeismicActions.elasticSd(
        t: 0.20,
        ag: _ag,
        gammaI: _gi,
        f: _c,
        eta: _eta,
      )!;
      expect(p.sd, closeTo(0.5625, 1e-12));
      expect(p.branch, '8-3');
    });

    test('the short-period branch rises from a_g gamma_I S at T = 0', () {
      // At T = 0 eq (8-2) gives a_g γ_I S = 0.15 × 1.00 × 1.50 = 0.225.
      final p = SeismicActions.elasticSd(
        t: 0,
        ag: _ag,
        gammaI: _gi,
        f: _c,
        eta: _eta,
      )!;
      expect(p.sd, closeTo(0.225, 1e-12));
      expect(p.branch, '8-2');
      // At T = T_B = 0.10 the same branch must meet the plateau: 0.5625.
      final atTb = SeismicActions.elasticSd(
        t: 0.10,
        ag: _ag,
        gammaI: _gi,
        f: _c,
        eta: _eta,
      )!;
      expect(atTb.sd, closeTo(0.5625, 1e-12));
    });

    test('the middle branch decays as T_C/T', () {
      // T = 0.50: 0.5625 × 0.25/0.50 = 0.28125.
      final p = SeismicActions.elasticSd(
        t: 0.50,
        ag: _ag,
        gammaI: _gi,
        f: _c,
        eta: _eta,
      )!;
      expect(p.sd, closeTo(0.28125, 1e-12));
      expect(p.branch, '8-4');
    });

    test('the long branch decays as T_C T_D / T squared', () {
      // T = 2.0: 0.5625 × (0.25 × 1.20) / 4.0 = 0.0421875.
      final p = SeismicActions.elasticSd(
        t: 2.0,
        ag: _ag,
        gammaI: _gi,
        f: _c,
        eta: _eta,
      )!;
      expect(p.sd, closeTo(0.0421875, 1e-12));
      expect(p.branch, '8-5');
    });

    test('the damping correction scales the elastic value and nothing else', () {
      // Steel welded: eta = 1.20 (table 8-4). The plateau is 20 % higher.
      final p = SeismicActions.elasticSd(
        t: 0.20,
        ag: _ag,
        gammaI: _gi,
        f: _c,
        eta: StructuralMaterial.steelWelded.eta,
      )!;
      expect(p.sd, closeTo(0.5625 * 1.20, 1e-12));
    });

    test('past four seconds the print has no equation, and the answer is null', () {
      expect(
        SeismicActions.elasticSd(t: 4.01, ag: _ag, gammaI: _gi, f: _c, eta: _eta),
        isNull,
      );
    });

    test('an undetermined ground type is null, never a chosen class', () {
      // The class is asked. A spectrum on a guessed class is a number with a
      // letter in front of it.
      expect(
        SeismicActions.elasticSd(t: 0.20, ag: _ag, gammaI: _gi, f: null, eta: _eta),
        isNull,
      );
    });

    test('the run prints S_e beside S_d, with both equations named', () {
      final r = SeismicActions.run(
        SeismicInput(
          place: 'القاهرة',
          spectralType: SpectralType.type1,
          soil: SoilClass.c,
          importance: ImportanceGroup.iii,
          use: BuildingUse.residential,
          system: StructuralSystem.momentFrames,
          ductility: DuctilityLevel.limited,
          storeys: [
            for (var k = 0; k < 6; k++)
              const SeismicStorey(
                heightM: 3,
                deadKN: 1000,
                liveKN: 0,
                elasticDriftM: 0.0018,
              ),
          ],
          planLengthM: 20,
          planWidthM: 20,
          driftElements: DriftElementKind.ductile,
          regularInPlan: true,
          regularInElevation: true,
          frictionCoefficient: 0.5,
          requiredOverturningFactor: 1.5,
          requiredSlidingFactor: 1.5,
        ),
      );
      final se = r.steps.where((s) => s.key == 'se').toList();
      expect(se, hasLength(1));
      expect(se.first.clause, '8-4-2-2');
      expect(se.first.page, 'p.122');
      expect(se.first.text, contains('S_e'));
      // The elastic value is above the design one for any R above 1.
      final sd = r.steps.firstWhere((s) => s.key == 'sd');
      expect(sd.text, contains('S_d'));
    });
  });
}
