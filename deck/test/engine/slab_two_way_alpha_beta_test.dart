// Table (6-1) on printed p.6-8, transcribed, and the two ways it agrees with
// itself: the printed rows and Eq [6-8].
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/slab_two_way_alpha_beta.dart';

void main() {
  test('the table prints eleven ratios, one alpha and one beta each', () {
    expect(kTwoWayAlphaBetaRatios.length, 11);
    expect(kTwoWayAlpha.length, 11);
    expect(kTwoWayBeta.length, 11);
    // The ends and the middle, as the page prints them.
    expect(kTwoWayAlphaBetaRatios.first, 1.0);
    expect(kTwoWayAlphaBetaRatios.last, 2.0);
    expect(kTwoWayAlpha.first, 0.35);
    expect(kTwoWayAlpha.last, 0.85);
    expect(kTwoWayBeta.first, 0.35);
    expect(kTwoWayBeta.last, 0.08);
    // Monotone in the direction the page is: alpha rises, beta falls.
    for (int i = 1; i < 11; i++) {
      expect(kTwoWayAlpha[i], greaterThan(kTwoWayAlpha[i - 1]));
      expect(kTwoWayBeta[i], lessThan(kTwoWayBeta[i - 1]));
    }
  });

  test('the printed rows and Eq [6-8] agree where both are stated', () {
    for (int i = 0; i < kTwoWayAlphaBetaRatios.length; i++) {
      final double r = kTwoWayAlphaBetaRatios[i];
      // Eq [6-8]: alpha = 0.5r - 0.15, beta = 0.35 / r^2. The printed rows are
      // rounded to two places and do not follow the equation exactly - at r =
      // 1.2 the page prints beta 0.25 where the equation gives 0.243 - so the
      // comparison is to a hundredth and the TABLE is what the design uses.
      expect(kTwoWayAlpha[i], closeTo(0.5 * r - 0.15, 0.006),
          reason: 'alpha at r = $r');
      expect(kTwoWayBeta[i], closeTo(0.35 / (r * r), 0.01),
          reason: 'beta at r = $r');
    }
  });

  test('a ratio between two printed rows is interpolated, and says so', () {
    final ({double value, String source}) a = twoWayAlphaFor(1.25);
    expect(a.value, closeTo(0.475, 1e-9));
    expect(a.source, contains('between'));
    expect(twoWayAlphaFor(1.2).source, contains('table 6-1'));
    // Beyond the printed range the page's own equation answers.
    expect(twoWayAlphaFor(2.4).source, contains('Eq [6-8]'));
  });

  test('the divisor is the continuity, 8, 10 or 12', () {
    expect(twoWayDivisor(0), 8);
    expect(twoWayDivisor(1), 10);
    expect(twoWayDivisor(2), 12);
  });
}
