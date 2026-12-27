// The floor's own weight, against hand arithmetic.
//
// Solid: 200 mm at 25 kN/m3 is 0.2 * 25 = 5.000 kN/m2.
// Hollow block: topping 60 mm, rib 120 mm, clear space 400 mm, depth 300 mm,
// concrete 25, block 8 kN/m3:
//   below = 0.24 m, S = 520 mm
//   topping = 0.06 * 25            = 1.500
//   ribs    = (120/520) * 0.24 * 25 = 1.384615
//   blocks  = (400/520) * 0.24 * 8  = 1.476923
//   total                           = 4.361538
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_self_weight.dart';

void main() {
  group('a solid slab', () {
    test('weighs its thickness', () {
      final r = slabSelfWeight(
        const SlabSelfInputs(
          kind: SlabKind.solid,
          thicknessM: 0.2,
          concreteKnm3: 25,
        ),
      );
      expect(r.knm2, closeTo(5.0, 1e-9));
      expect(r.known, isTrue);
      expect(r.working, contains('200 mm'));
    });

    test('with no thickness there is no weight, not a zero', () {
      final r = slabSelfWeight(
        const SlabSelfInputs(
          kind: SlabKind.solid,
          thicknessM: 0,
          concreteKnm3: 25,
        ),
      );
      expect(r.knm2, isNull);
      expect(r.missing, <SlabSelfMissing>[SlabSelfMissing.thickness]);
    });
  });

  group('a hollow-block floor', () {
    SlabSelfWeight run({
      double? topping = 60,
      double? rib = 120,
      double? space = 400,
      double? depth = 300,
      double? block = 8,
      double concrete = 25,
    }) => slabSelfWeight(
      SlabSelfInputs(
        kind: SlabKind.hollowBlock,
        thicknessM: 0,
        concreteKnm3: concrete,
        toppingMm: topping,
        ribWidthMm: rib,
        ribSpacingMm: space,
        depthMm: depth,
        blockKnm3: block,
      ),
    );

    test('the three parts add to the total', () {
      final r = run();
      expect(r.knm2, closeTo(4.361538, 1e-6));
      expect(r.working, contains('1.500'));
      expect(r.working, contains('1.385'));
      expect(r.working, contains('1.477'));
    });

    test('and it is lighter than the same depth poured solid', () {
      final hollow = run();
      final solid = slabSelfWeight(
        const SlabSelfInputs(
          kind: SlabKind.solid,
          thicknessM: 0.3,
          concreteKnm3: 25,
        ),
      );
      expect(hollow.knm2!, lessThan(solid.knm2!));
      expect(solid.knm2!, closeTo(7.5, 1e-9));
    });

    test('a lighter block makes a lighter floor', () {
      final light = run(block: 4).knm2!;
      final heavy = run(block: 8).knm2!;
      expect(light, lessThan(heavy));
    });

    test('every missing input is named, and the list is not one word', () {
      final r = run(topping: null, rib: null, space: null, depth: null, block: null);
      expect(r.knm2, isNull);
      expect(r.missing.length, 5);
      expect(r.missing, contains(SlabSelfMissing.blockDensity));
    });

    test('a topping as deep as the floor is not a floor', () {
      final r = run(topping: 300);
      expect(r.knm2, isNull);
      expect(r.missing, <SlabSelfMissing>[SlabSelfMissing.toppingNotThinnerThanDepth]);
    });

    test('a block density of zero is refused, not weighed', () {
      final r = run(block: 0);
      expect(r.knm2, isNull);
      expect(r.missing, <SlabSelfMissing>[SlabSelfMissing.blockDensityAboveZero]);
    });
  });
}
