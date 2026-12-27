// The rib and the topping take their minimum from the slab's one function.
//
// The clause is 6-2-1-2-3, and it was written four times in this folder before
// today: twice in the solid slab, once in the rib, once in the topping. Each
// copy had its own list of terms, and the copies had already drifted - the rib's
// list carried the 0.6 A_c / f_y term twice and the topping's carried three
// terms where the rib carried four.
//
// These tests pin the two smaller members to the same numbers the solid slab
// uses, written out by hand from the clause, so a copy that comes back is caught
// by the number it produces and not only by its text.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';

void main() {
  group('the rib floor is the clause, on b·t', () {
    test('fy 420 at f_cu 30: 0.15 % of the gross rib', () {
      // 0.6/420 = 0.00143 is below the deformed floor of 0.15 %, so the floor
      // governs: 0.0015 x 100 x 300 = 45 mm2.
      final rib = ribSteelFor(
        momentKNmPerM: 0,
        ribSpacingM: 0.5,
        ribWidthMm: 100,
        depthMm: 300,
        coverMm: 25,
        barMm: 12,
        fcu: 30,
        fy: 420,
      )!;
      expect(rib.asMinMm2, closeTo(0.0015 * 100 * 300, 1e-9));
      expect(rib.governedByMinimum, isTrue);
      expect(rib.asRequiredMm2, closeTo(45, 1e-9));
    });

    test('fy 280 is mild: 0.25 %, not the 0.6/f_y ratio', () {
      // 0.6/280 = 0.002142 is under the printed mild floor of 0.25 %, which is
      // the number the old copy missed: it took 0.6/f_y here.
      final rib = ribSteelFor(
        momentKNmPerM: 0,
        ribSpacingM: 0.5,
        ribWidthMm: 100,
        depthMm: 300,
        coverMm: 25,
        barMm: 12,
        fcu: 30,
        fy: 280,
      )!;
      expect(rib.asMinMm2, closeTo(0.0025 * 100 * 300, 1e-9));
      expect(0.6 * 100 * 300 / 280, lessThan(rib.asMinMm2));
    });
  });

  group('the topping floor is the clause, on a one-metre strip', () {
    test('fy 420 at f_cu 30: 0.15 % of 1000 x t', () {
      final topping = toppingSteelFor(
        clearBetweenRibsM: 0.4,
        toppingMm: 100,
        coverMm: 20,
        barMm: 8,
        wuKnm2: 0,
        fcu: 30,
        fy: 420,
        momentCase: SlabMomentCase.simplySupported,
      )!;
      expect(topping.asMinMm2PerM, closeTo(0.0015 * 1000 * 100, 1e-9));
    });

    test('a grade with no class takes the mild floor, the larger one', () {
      // 320 is between the code's mild grades and its deformed ones. The clause
      // sorts it neither way, so the function applies 0.25 % - the direction
      // that adds steel - where the old copy took the deformed floor.
      final topping = toppingSteelFor(
        clearBetweenRibsM: 0.4,
        toppingMm: 100,
        coverMm: 20,
        barMm: 8,
        wuKnm2: 0,
        fcu: 30,
        fy: 320,
        momentCase: SlabMomentCase.simplySupported,
      )!;
      expect(topping.asMinMm2PerM, closeTo(0.0025 * 1000 * 100, 1e-9));
      expect(0.0015 * 1000 * 100, lessThan(topping.asMinMm2PerM));
    });
  });
}
