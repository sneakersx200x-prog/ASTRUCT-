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

import 'package:astruct/engine/design/slab/ribbed_slab.dart';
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
    /// A ribbed panel from `ribbed_slab.dart`, which is where the four numbers
    /// and their conventions live: for a ribbed slab the spacing field is the
    /// clear space e between ribs, and the centre spacing is e + b.
    RibbedDimensions ribs({
      double topping = 60,
      double rib = 120,
      double space = 400,
      double depth = 300,
    }) => RibbedDimensions(
      kind: RibbedKind.ribbed,
      toppingMm: topping,
      ribWidthMm: rib,
      ribSpacingMm: space,
      depthMm: depth,
    );

    SlabSelfWeight run({
      double? topping = 60,
      double? rib = 120,
      double? space = 400,
      double? depth = 300,
      double? block = 8,
      double concrete = 25,
      bool withRibs = true,
    }) => slabSelfWeight(
      SlabSelfInputs(
        kind: SlabKind.hollowBlock,
        thicknessM: 0,
        concreteKnm3: concrete,
        ribs: withRibs && topping != null && rib != null && space != null &&
                depth != null
            ? ribs(
                topping: topping,
                rib: rib,
                space: space,
                depth: depth,
              )
            : null,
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

    test('no rib geometry and no block density are named separately', () {
      final r = run(withRibs: false, block: null);
      expect(r.knm2, isNull);
      expect(r.missing, <SlabSelfMissing>[
        SlabSelfMissing.ribGeometry,
        SlabSelfMissing.blockDensity,
      ]);
    });

    test('geometry without a block density names only the density', () {
      final r = run(block: null);
      expect(r.missing, <SlabSelfMissing>[SlabSelfMissing.blockDensity]);
    });

    test('the centre spacing is e + b, not e, so the shares add to one', () {
      // e = 400, b = 120: S = 520, and 120/520 + 400/520 = 1. Reading the
      // spacing field as S here would weigh 400 mm of floor per rib and lose
      // 120 mm of it.
      final r = run();
      expect(r.working, contains('0.231')); // 120/520
      expect(r.working, contains('0.769')); // 400/520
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
