// The floor's own weight, against hand arithmetic.
//
// Solid: 200 mm at 25 kN/m3 is 0.2 * 25 = 5.000 kN/m2.
// Hollow block: topping 60 mm, rib 120 mm, clear space 400 mm, depth 300 mm,
// concrete 25, block 13 kN/m3:
//   below = 0.24 m, S = 520 mm
//   topping = 0.06 * 25            = 1.500
//   ribs    = (120/520) * 0.24 * 25 = 1.384615
//   blocks  = (400/520) * 0.24 * 13 = 2.400000
//   total                           = 5.284615
//
// Waffle: same numbers, but `ribSpacingMm` is the CENTRE spacing for a waffle
// and the clear space for a hollow-block floor (slab_screen.dart:1409-1412).
//   below = 0.24 m, r = 120/500 = 0.24
//   topping = 0.06 * 25                        = 1.500
//   ribs    = (2r - r^2) * 0.24 * 25 = 0.4224 * 0.24 * 25 = 2.5344
//   blocks  = (1 - r)^2 * 0.24 * 13  = 0.5776 * 0.24 * 13 = 1.802112
//   total                                                  = 5.836512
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
      double? block = 13,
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
      expect(r.knm2, closeTo(5.284615, 1e-6));
      expect(r.working, contains('1.500'));
      expect(r.working, contains('1.385'));
      expect(r.working, contains('2.400'));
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
      final heavy = run(block: 13).knm2!;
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

  group('a waffle floor', () {
    SlabSelfWeight waffle() => slabSelfWeight(
          const SlabSelfInputs(
            kind: SlabKind.waffle,
            thicknessM: 0.06,
            concreteKnm3: 25,
            toppingMm: 60,
            ribWidthMm: 120,
            // Centres, not clear space: a waffle's label says S.
            ribSpacingMm: 500,
            depthMm: 300,
            blockKnm3: 13,
          ),
        );

    test('weighs the ribs both ways, against hand arithmetic', () {
      final r = waffle();
      expect(r.knm2, closeTo(5.836512, 1e-6));
      expect(r.known, isTrue);
      expect(r.working, contains('0.422'));
    });

    test('is heavier than a hollow-block floor at the same numbers', () {
      // Ribs both ways leave less block than ribs one way, and the block is
      // the light part. A waffle weighed with the one-way formula comes out
      // light, which is the direction that is not safe.
      final hollow = slabSelfWeight(
        const SlabSelfInputs(
          kind: SlabKind.hollowBlock,
          thicknessM: 0.06,
          concreteKnm3: 25,
          toppingMm: 60,
          ribWidthMm: 120,
          ribSpacingMm: 500,
          depthMm: 300,
          blockKnm3: 13,
        ),
      );
      expect(waffle().knm2!, greaterThan(hollow.knm2!));
    });

    test('is lighter than the same depth poured solid', () {
      final solid = slabSelfWeight(
        const SlabSelfInputs(
          kind: SlabKind.solid,
          thicknessM: 0.3,
          concreteKnm3: 25,
        ),
      );
      expect(waffle().knm2!, lessThan(solid.knm2!));
    });
  });
}
