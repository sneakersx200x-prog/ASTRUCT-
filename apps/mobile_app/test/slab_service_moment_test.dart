import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/crack_width.dart';
import 'package:astruct/slab_two_way.dart';

// The two-way slab designed on the factored load only, so the crack check had
// nothing to run on. The service moments now come from the same coefficients on
// w_dead + w_live.
//
// The case that trips it: the service moment must be the ultimate moment scaled
// by the load ratio and by nothing else. That is exact, because the coefficients
// and the route-max are the same, and it is hand-checkable: if someone ever
// replaces the service load with a division of the ultimate one, or reuses a
// coefficient from a different route, the ratio stops matching.

TwoWayDesign? _panel({double dead = 5, double live = 3}) => designTwoWaySolid(
      shortSpan: 4,
      longSpan: 5,
      wuKnm2: 1.4 * dead + 1.6 * live,
      wDeadKnm2: dead,
      wLiveKnm2: live,
      fcu: 30,
      fy: 400,
      coverMm: 20,
      barMm: 10,
      shortContinuity: 1,
      longContinuity: 1,
    );

void main() {
  test('the service load is dead plus live, not the factored one', () {
    final d = _panel()!;
    expect(d.serviceLoadKnm2, closeTo(8.0, 1e-9));
    expect(d.wuKnm2, closeTo(1.4 * 5 + 1.6 * 3, 1e-9));
  });

  test('every service moment is its ultimate moment times ws/wu', () {
    final d = _panel()!;
    final k = d.serviceLoadKnm2 / d.wuKnm2;
    expect(d.serviceMPosShort, closeTo(d.mPosShort * k, 1e-6));
    expect(d.serviceMNegShort, closeTo(d.mNegShort * k, 1e-6));
    expect(d.serviceMPosLong, closeTo(d.mPosLong * k, 1e-6));
    expect(d.serviceMNegLong, closeTo(d.mNegLong * k, 1e-6));
  });

  test('a heavier live load moves the service moments, not the ratio', () {
    final light = _panel(dead: 5, live: 3)!;
    final heavy = _panel(dead: 5, live: 6)!;
    expect(heavy.serviceMPosShort, greaterThan(light.serviceMPosShort));
    expect(
      heavy.serviceMPosShort / heavy.mPosShort,
      lessThan(light.serviceMPosShort / light.mPosShort),
      reason: 'a heavier live load raises wu faster than ws',
    );
  });

  test('the crack line refuses by name until the section and Ec are held', () {
    final d = _panel()!;
    expect(d.crackLine(), startsWith('REVIEW'));
    expect(d.crackLine(), contains('Exposure section'));
    expect(
      d.crackLine(section: ExposureSection.first),
      contains('f_y'),
      reason: 'Ec is no longer an argument - crackCheckForRectangularSection '
          'derives it from fcu - so the first thing missing after the section '
          'is the grade',
    );
  });

  // The crack check of cl. 4-3-2-2 ran on nothing before this: `crackLine`
  // refused with "Ec has no source in the app yet", and the only caller passes
  // no arguments, so every slab printed "crack width not checked" while the
  // check underneath derived Ec from fcu and computed. A refusal no caller can
  // satisfy is a screen that says a number is missing when the number is there.
  test('the crack check runs on a panel whose section is held', () {
    final d = _panel()!;
    // f_y is not a field of the design: it is the project's, so the caller
    // supplies it. Given both, nothing is missing and the check computes.
    final line = d.crackLine(section: ExposureSection.first, fy: 400);
    expect(
      line.startsWith('REVIEW'),
      isFalse,
      reason: 'the section and the service moment are both held, so nothing '
          'here is missing: $line',
    );
    expect(line, contains('4-3-2'));
  });

  test('and it still refuses, by name, when the section is not held', () {
    final d = _panel()!;
    final line = d.crackLine();
    expect(line, startsWith('REVIEW'));
    expect(line, contains('Exposure section'));
  });
}
