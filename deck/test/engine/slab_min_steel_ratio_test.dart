// cl 6-2-1-2-6, p. 6-6: the main-direction steel of a solid slab is not less
// than 0.6/f_y of the actual gross section, and not less than the printed floor
// for the steel type. The larger governs.
//
// The page prints 0.6/f_y as a closed formula, so there is nothing to
// interpolate over f_y: the only "linear" on the page is across f_cu, between
// 0.15 % at f_cu 30 and 0.18 % at f_cu 40, and it belongs to the high-strength
// floor.
//
// The mild floor has to be written down. At 240 the two floors meet exactly,
// 0.6 / 240 = 0.0025, so a 0.25 % floor left to 0.6/f_y looks right at 240 and
// is missing everywhere above it: 0.6 / 280 = 0.002142, which is under the
// printed 0.25 %.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

void main() {
  test('mild steel takes the printed 0.25 % at f_cu 30', () {
    // max(0.6/240, 0.25 %) = max(0.002500, 0.002500) = 0.002500
    expect(slabMinSteelRatio(fcu: 30, fy: 240), closeTo(0.0025, 1e-9));
  });

  test('mild steel keeps 0.25 % at f_cu 40, where the type floor is 0.18 %', () {
    // max(0.6/240, 0.18 %) = max(0.002500, 0.001800) = 0.002500
    expect(slabMinSteelRatio(fcu: 40, fy: 240), closeTo(0.0025, 1e-9));
  });

  test('a grade above mild takes 0.6/f_y where it beats the type floor', () {
    // max(0.6/360, 0.15 %) = max(0.0016667, 0.0015000) = 0.0016667
    expect(slabMinSteelRatio(fcu: 30, fy: 360), closeTo(0.6 / 360, 1e-9));
  });

  test('high-strength steel at f_cu 30 takes 0.15 %', () {
    // max(0.6/400, 0.15 %) = max(0.0015000, 0.0015000) = 0.0015000
    expect(slabMinSteelRatio(fcu: 30, fy: 400), closeTo(0.0015, 1e-9));
  });

  test('high-strength steel between 30 and 40 interpolates on f_cu', () {
    // 0.0015 + 0.00003 x (35 - 30) = 0.0015 + 0.00015 = 0.001650
    // max(0.6/400, 0.001650) = max(0.001500, 0.001650) = 0.001650
    expect(slabMinSteelRatio(fcu: 35, fy: 400), closeTo(0.00165, 1e-9));
  });

  test('high-strength steel at f_cu 40 takes 0.18 %, not 0.15 %', () {
    // 0.0015 + 0.00003 x (40 - 30) = 0.0015 + 0.0003 = 0.001800
    // max(0.6/400, 0.001800) = 0.001800
    expect(slabMinSteelRatio(fcu: 40, fy: 400), closeTo(0.0018, 1e-9));
  });

  test('the type floor never falls as f_cu rises, and is held past 40', () {
    // 0.0015 at 30, 0.00165 at 35, 0.0018 at 40, 0.0018 at 50: the clamp holds
    // the floor past 40 instead of letting it climb to 0.0021.
    final at30 = slabMinSteelRatio(fcu: 30, fy: 500);
    final at35 = slabMinSteelRatio(fcu: 35, fy: 500);
    final at40 = slabMinSteelRatio(fcu: 40, fy: 500);
    final at50 = slabMinSteelRatio(fcu: 50, fy: 500);
    expect(at30, lessThanOrEqualTo(at35));
    expect(at35, lessThanOrEqualTo(at40));
    expect(at50, closeTo(at40, 1e-12));
  });
}
