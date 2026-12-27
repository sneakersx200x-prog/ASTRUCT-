// Eq (8-1) p.116, read on the page on 26 December: V_S,30 = H_s / Σ(h_i/V_i),
// and the rule printed under it - where the profile ends in an extensive rock
// layer, only five metres of that layer count.

import 'package:astruct/seismic_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('V_S,30, eq (8-1) p.116', () {
    test('two layers by hand: 3 m at 150 and 6 m at 300 is 225 m/s', () {
      // Sum h/V = 3/150 + 6/300 = 0.02 + 0.02 = 0.04 s; H_s = 9 m;
      // V_S,30 = 9 / 0.04 = 225.
      final v = vs30(const [
        SoilLayer(thicknessM: 3, shearVelocityMps: 150),
        SoilLayer(thicknessM: 6, shearVelocityMps: 300),
      ]);
      expect(v, closeTo(225.0, 1e-9));
    });

    test('a rock layer at the end counts five metres, not its full depth', () {
      // 3 m at 150, 6 m at 300, then 20 m of rock at 800.
      // Only 5 m of the rock: sum h/V = 0.02 + 0.02 + 5/800 = 0.04625 s;
      // H_s = 14 m; V_S,30 = 14 / 0.04625 = 302.7027...
      final capped = vs30(const [
        SoilLayer(thicknessM: 3, shearVelocityMps: 150),
        SoilLayer(thicknessM: 6, shearVelocityMps: 300),
        SoilLayer(thicknessM: 20, shearVelocityMps: 800, isRock: true),
      ]);
      expect(capped, closeTo(302.7027027, 1e-6));

      // The same profile with the rock uncapped would be a different number,
      // and a much stiffer one: 29 / (0.04 + 20/800) = 29 / 0.065 = 446.15.
      // (My first hand figure here was 483.3, from reading 20/800 as 0.02; the
      // code was right and the arithmetic was mine.) The cap is what keeps the
      // weak soil above the rock from being averaged away.
      final uncapped = vs30(const [
        SoilLayer(thicknessM: 3, shearVelocityMps: 150),
        SoilLayer(thicknessM: 6, shearVelocityMps: 300),
        SoilLayer(thicknessM: 20, shearVelocityMps: 800),
      ]);
      expect(uncapped, closeTo(446.15384615, 1e-6));
      expect(capped, lessThan(uncapped!));
    });

    test('a rock layer that is not the last one is not capped', () {
      // The rule is about the profile ENDING in rock. Rock in the middle is a
      // layer like any other, and the print says nothing about capping it.
      final v = vs30(const [
        SoilLayer(thicknessM: 5, shearVelocityMps: 800, isRock: true),
        SoilLayer(thicknessM: 5, shearVelocityMps: 200),
      ]);
      // Sum h/V = 5/800 + 5/200 = 0.00625 + 0.025 = 0.03125; 10 / 0.03125 = 320.
      expect(v, closeTo(320.0, 1e-9));
    });

    test('no profile, no number - and never a zero', () {
      expect(vs30(const []), isNull);
    });

    test('a zero velocity or a zero layer is null, not a division', () {
      expect(vs30(const [SoilLayer(thicknessM: 3, shearVelocityMps: 0)]), isNull);
      expect(
        vs30(const [SoilLayer(thicknessM: 0, shearVelocityMps: 200)]),
        isNull,
      );
    });

    test('the run prints V_S,30 when the profile is entered, and only then', () {
      final withProfile = SeismicInput(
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
        soilLayers: const [
          SoilLayer(thicknessM: 3, shearVelocityMps: 150),
          SoilLayer(thicknessM: 6, shearVelocityMps: 300),
        ],
      );
      final r = SeismicActions.run(withProfile);
      final step = r.steps.where((s) => s.key == 'vs30');
      expect(step, hasLength(1));
      expect(step.first.text, contains('225.0'));
      expect(step.first.clause, '8-4-1-1');
      expect(step.first.page, 'p.116');
    });
  });
}
