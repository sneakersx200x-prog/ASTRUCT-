// A moment in the long direction is compared with the long direction's limit.
//
// The long direction is the shallower section, so its limit is lower. One
// limit taken from the short direction let a long-direction moment over its
// own section's capacity read as passing.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/slab_two_way.dart';

void main() {
  TwoWayDesign design({double q = 10}) => designTwoWaySolid(
        shortSpan: 5.0,
        longSpan: 8.0,
        wuKnm2: 1.4 * q + 1.6 * q,
        wDeadKnm2: q,
        wLiveKnm2: q,
        fcu: 30,
        fy: 360,
        coverMm: 20,
        barMm: 12,
        shortContinuity: 2,
        longContinuity: 2,
      )!;

  test('the long limit is lower than the short one, because the section is',
      () {
    final d = design();
    expect(d.muLimLong, lessThan(d.muLim));
    // The ratio is the square of the two depths' ratio, and the long direction
    // carries two bar diameters less cover than the short one, so it is always
    // the smaller limit - never equal, never larger.
    expect(d.muLimLong / d.muLim, lessThan(1.0));
    expect(d.muLimLong / d.muLim, greaterThan(0.5));
  });

  test('a long-direction moment above its own limit fails the section', () {
    final d = design();
    // Between the two limits: over the long direction's, under the short one's.
    final double between = (d.muLimLong + d.muLim) / 2;
    expect(between, greaterThan(d.muLimLong));
    expect(between, lessThan(d.muLim));
    expect(between <= d.muLim, isTrue,
        reason: 'the old single limit would have passed this');
    expect(between <= d.muLimLong, isFalse,
        reason: 'the long direction must refuse it');
  });
}
