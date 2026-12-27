// بند ٩ against the mesh an engineer has actually called. The clause gives a
// floor, so a verdict is one of three things and never a guess: the clause does
// not reach the slab, the mesh meets the floor, or it is short by a number. A
// mesh nobody called is not a pass and not a zero.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_top_mesh.dart';

SlabTopMeshRequirement _req(double thickness, double main) =>
    slabTopMeshRequirement(thicknessMm: thickness, mainMm2PerM: main);

void main() {
  group('what a bar line provides', () {
    test('5 φ8 at 200 mm is 251.3 mm²/m', () {
      final double a = slabTopMeshProvidedMm2PerM(diameterMm: 8, spacingMm: 200);
      expect(a, closeTo(251.327, 0.001));
    });

    test('the same bar closer together provides more', () {
      final double wide = slabTopMeshProvidedMm2PerM(diameterMm: 8, spacingMm: 200);
      final double tight = slabTopMeshProvidedMm2PerM(diameterMm: 8, spacingMm: 150);
      expect(tight, greaterThan(wide));
      expect(tight, closeTo(251.327 * 200 / 150, 0.001));
    });

    test('a zero spacing is not a bar line and does not divide by zero', () {
      expect(slabTopMeshProvidedMm2PerM(diameterMm: 8, spacingMm: 0), 0);
    });
  });

  group('the verdict', () {
    test('a 180 mm slab at the floor meets the clause', () {
      final SlabTopMeshVerdict v = slabTopMeshVerdict(
        requirement: _req(180, 400),
        providedMm2PerM: kSlabTopMeshFloorMm2PerM,
      );
      expect(v.state, SlabTopMeshState.meets);
      expect(v.shortfallMm2PerM, 0);
    });

    test('a 180 mm slab below the floor fails by the difference', () {
      final SlabTopMeshVerdict v = slabTopMeshVerdict(
        requirement: _req(180, 400),
        providedMm2PerM: 200,
      );
      expect(v.state, SlabTopMeshState.fails);
      // 20 % of 400 = 80, the floor 251.327, so the floor governs.
      expect(v.requiredMm2PerM, closeTo(kSlabTopMeshFloorMm2PerM, 1e-9));
      expect(v.shortfallMm2PerM, closeTo(kSlabTopMeshFloorMm2PerM - 200, 1e-9));
    });

    test('where the 20 % share governs, the verdict follows it', () {
      // 20 % of 2000 = 400, above the 251.327 floor.
      final SlabTopMeshVerdict v = slabTopMeshVerdict(
        requirement: _req(200, 2000),
        providedMm2PerM: 300,
      );
      expect(v.requiredMm2PerM, closeTo(400, 1e-9));
      expect(v.state, SlabTopMeshState.fails);
      expect(v.shortfallMm2PerM, closeTo(100, 1e-9));
    });

    test('a mesh nobody called cannot be checked, and says which input is missing', () {
      final SlabTopMeshVerdict v = slabTopMeshVerdict(
        requirement: _req(180, 400),
        providedMm2PerM: null,
      );
      expect(v.state, SlabTopMeshState.cannotBeChecked);
      expect(v.missing, SlabTopMeshMissing.providedSteel);
      expect(v.providedMm2PerM, isNull);
      expect(v.shortfallMm2PerM, 0);
    });

    test('a 160 mm slab is not reached by the clause, whatever is called', () {
      final SlabTopMeshVerdict v = slabTopMeshVerdict(
        requirement: _req(160, 400),
        providedMm2PerM: 100,
      );
      expect(v.state, SlabTopMeshState.notRequired);
      expect(v.requiredMm2PerM, 0);
    });

    test('moving the spacing flips the verdict', () {
      final SlabTopMeshRequirement r = _req(180, 400);
      final SlabTopMeshVerdict wide = slabTopMeshVerdict(
        requirement: r,
        providedMm2PerM: slabTopMeshProvidedMm2PerM(diameterMm: 8, spacingMm: 250),
      );
      final SlabTopMeshVerdict tight = slabTopMeshVerdict(
        requirement: r,
        providedMm2PerM: slabTopMeshProvidedMm2PerM(diameterMm: 8, spacingMm: 150),
      );
      expect(wide.state, SlabTopMeshState.fails);
      expect(tight.state, SlabTopMeshState.meets);
    });
  });
}
