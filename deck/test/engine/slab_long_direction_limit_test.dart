// Two directions, two limits.
//
// The long direction's bars sit below the short direction's, so its effective
// depth is one bar diameter smaller. The two directions used to be judged
// against one limit computed at the short direction's depth, which raised the
// long direction's limit by 13.7 to 16.6 per cent - the ratio of the depths
// squared: a section that cannot carry its
// own hogging moment read as passing, and the number that said so looked like
// a code value.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';

TwoWayDesign _panel({
  required double thicknessMm,
  required double coverMm,
  required double barMm,
  double shortSpan = 5.0,
  double longSpan = 5.5,
}) {
  final d = designTwoWaySolid(
    shortSpan: shortSpan,
    longSpan: longSpan,
    wuKnm2: 12.853,
    wDeadKnm2: 6.895,
    wLiveKnm2: 2.0,
    fcu: 30,
    fy: 400,
    coverMm: coverMm,
    barMm: barMm,
    shortContinuity: 2,
    longContinuity: 2,
    thicknessOverrideMm: thicknessMm,
  );
  expect(d, isNotNull);
  return d!;
}

void main() {
  test('140 / 20 / 10: the long direction limit is 16.6 per cent lower', () {
    final d = _panel(thicknessMm: 140, coverMm: 20, barMm: 10);
    expect(d.dShortMm, closeTo(115, 1e-9));
    expect(d.dLongMm, closeTo(105, 1e-9));
    final ratio = d.muLimLong / d.muLim;
    expect(ratio, closeTo(105 * 105 / (115 * 115), 1e-9));
    // 1 - (105/115)^2 = 0.1664. The test asked for 0.200 while asserting the
    // ratio itself two lines above, so the two could never both be true.
    expect(1 - ratio, closeTo(0.1664, 0.001));
    expect(d.muLimLong, lessThan(d.muLim));
  });

  test('200 / 25 / 12: the long direction limit is 13.7 per cent lower', () {
    final d = _panel(thicknessMm: 200, coverMm: 25, barMm: 12);
    expect(d.dShortMm, closeTo(169, 1e-9));
    expect(d.dLongMm, closeTo(157, 1e-9));
    final ratio = d.muLimLong / d.muLim;
    expect(ratio, closeTo(157 * 157 / (169 * 169), 1e-9));
    // 1 - (157/169)^2 = 0.1369.
    expect(1 - ratio, closeTo(0.1369, 0.001));
  });

  test('a moment in the gap passes the short limit and fails the long one',
      () {
    final d = _panel(thicknessMm: 140, coverMm: 20, barMm: 10);
    // The unsafe pass this fix exists for: a long-direction moment between the
    // two limits. Against the single old limit it read as passing.
    final gapMoment = (d.muLim + d.muLimLong) / 2;
    expect(flexureWithin(gapMoment, d.muLim), isTrue,
        reason: 'the short direction limit would accept this moment');
    expect(flexureWithin(gapMoment, d.muLimLong), isFalse,
        reason: 'the long direction limit must refuse it - this is the defect '
            'the single limit hid');
  });
}
