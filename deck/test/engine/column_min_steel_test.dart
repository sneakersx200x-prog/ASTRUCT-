import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';

/// The minimum is what a column gets when its calculation asks for less, so a
/// test that only reads a loaded column never sees it. These two cases sit on
/// either side of the minimum on purpose.
void main() {
  // k1 0.35, k2 0.67, f_cu 30, f_y 400, mu 0.008, muActive 0.006.
  double design({
    required double pdKN,
    required double areaMm2,
    double mu = 0.008,
  }) => columnMinSteelMm2(
    mu: mu,
    pdKN: pdKN,
    k1: 0.35,
    k2: 0.67,
    fcu: 30,
    fy: 400,
    muActive: 0.006,
    areaMm2: areaMm2,
  );

  test('a lightly loaded column takes the minimum, not its calculation', () {
    // 0.008 x 500 x 1000 / (0.35x30 + 0.008(0.67x400 - 0.35x30))
    //   = 4000 / (10.5 + 0.008 x 257.5) = 4000 / 12.56 = 318.47 mm2
    // against the active floor 0.006 x 640000 = 3840 mm2, so 3840 governs.
    final as = design(pdKN: 500, areaMm2: 800 * 800);
    expect(as, closeTo(3840.0, 0.5));
    // The calculation alone would have asked 318 mm2: the minimum is what
    // reaches the drawing.
    expect(as, greaterThan(318));
  });

  test('a loaded column is not pulled down to the minimum', () {
    // 0.008 x 8000 x 1000 / 12.56 = 5095.5 mm2 against 3840, so the
    // calculation governs and the minimum does not touch it.
    final as = design(pdKN: 8000, areaMm2: 800 * 800);
    expect(as, closeTo(5095.5, 1.0));
    expect(as, greaterThan(3840));
  });

  test('the percentage itself moves the number', () {
    final eight = design(pdKN: 8000, areaMm2: 800 * 800, mu: 0.008);
    final ten = design(pdKN: 8000, areaMm2: 800 * 800, mu: 0.010);
    expect(ten, greaterThan(eight));
  });
}
