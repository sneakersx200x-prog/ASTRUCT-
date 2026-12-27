// Eq 6-5's minimum mid-span moment has to reach the steel, not just the model.
//
// The moment was computed, stored on the design and never read by anything, so
// a panel whose live load is heavy against its dead load got no steel for the
// mid-span moment the equation asks for. The moment is negative under its own
// trigger, so the steel it asks for is top steel over the middle of the span.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';

TwoWayDesign _panel({required double dead, required double live}) {
  final d = designTwoWaySolid(
    shortSpan: 5.0,
    longSpan: 5.5,
    wuKnm2: 1.4 * dead + 1.6 * live,
    wDeadKnm2: dead,
    wLiveKnm2: live,
    fcu: 30,
    fy: 400,
    coverMm: 20,
    barMm: 10,
    shortContinuity: 2,
    longContinuity: 2,
    thicknessOverrideMm: 160,
  );
  expect(d, isNotNull);
  return d!;
}

void main() {
  test('p > 2g: the mid-span top steel shows up, at |mMinTop|', () {
    final d = _panel(dead: 3.0, live: 7.0);
    // (3 - 7/2) * 5^2 / 24 = -0.5208 kNm
    expect(d.mHogMidSpan, closeTo(-0.5208333, 1e-6));
    expect(d.mHogMidSpan, lessThan(0));
    expect(d.asMidTopMm2PerM, greaterThan(0),
        reason: 'a negative Eq 6-5 moment is top steel over midspan');
    expect(d.asMidTopMm2PerM, greaterThanOrEqualTo(d.asMinPerMetreMm2));
  });

  test('p <= 2g: no mid-span steel, because the equation does not apply', () {
    final d = _panel(dead: 8.0, live: 2.0);
    expect(d.mHogMidSpan, 0);
    expect(d.asMidTopMm2PerM, 0);
  });
}
