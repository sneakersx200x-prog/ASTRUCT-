// The clause's fingerprint, not an equilibrium check.
//
// Eq [6-7a..c] on printed p.6-8 give the sagging moment at mid-span and the
// hogging moment over the support the SAME magnitude: M = +- alpha w a^2 / d,
// with d = 8 for a span simply supported, 10 for continuous at one end and 12
// for continuous at both. Added up the way any moment distribution has to add up
//
//   M+ + (M-left + M-right) / 2   against the static moment   w_x L^2 / 8
//
// those equations give a ratio that does not depend on the load, the spans, or
// the coefficients: 8/d x (1 + n/2) = 1.000, 1.200, 1.3333. The page is not an
// equilibrium distribution and never claims to be one - its mid-span moment for
// a panel continuous at both ends is twice the equilibrium value, which is why
// the ratio is above 1 and why the bottom steel is on the safe side of the
// check. The ratio is held here as the clause's fingerprint: a changed
// coefficient, a changed divisor or a swapped continuity case moves one of
// these three numbers and the change shows.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';

/// M+ + (M-left + M-right) / 2 over the static moment of the direction.
double _ratio(double pos, double neg, int ends, double staticM) =>
    (pos + ends * neg / 2) / staticM;

void main() {
  test('the ratio is 1.000, 1.200, 1.3333 - one number per continuity case', () {
    // 5.00 x 6.00 m, wu 11.5 kN/m2, 140 mm, fcu 25, fy 420, cover 20 mm.
    const double wu = 11.5;
    for (final List<int> c in <List<int>>[
      <int>[0, 0],
      <int>[1, 0],
      <int>[1, 1],
      <int>[2, 2],
    ]) {
      final TwoWayDesign d = designTwoWaySolid(
        shortSpan: 5.0,
        longSpan: 6.0,
        wuKnm2: wu,
        wDeadKnm2: 8.5,
        wLiveKnm2: 2.0,
        fcu: 25,
        fy: 420,
        coverMm: 20,
        barMm: 10,
        shortContinuity: c[0],
        longContinuity: c[1],
        thicknessOverrideMm: 140,
        adjacentSpanMm: 5000,
      )!;
      final double statShort = d.alpha * wu * 25.0 / 8;
      final double statLong = d.beta * wu * 36.0 / 8;
      expect(_ratio(d.mPosShort, d.mNegShort, c[0], statShort),
          closeTo(<double>[1.0, 1.2, 4 / 3][c[0]], 1e-9),
          reason: 'short direction, ${c[0]} end(s) continuous');
      expect(_ratio(d.mPosLong, d.mNegLong, c[1], statLong),
          closeTo(<double>[1.0, 1.2, 4 / 3][c[1]], 1e-9),
          reason: 'long direction, ${c[1]} end(s) continuous');
    }
  });

  test('the ratio does not move with the load, the spans or the coefficients', () {
    // A different panel: 4.00 x 6.00 m at r = 1.5, wu 18, 180 mm. Its alpha and
    // beta are 0.60 and 0.16, its moments are another size entirely - and the
    // three ratios are the same three numbers, because they are the clause's.
    const double wu = 18.0;
    for (final List<int> c in <List<int>>[
      <int>[0, 0],
      <int>[1, 0],
      <int>[1, 1],
      <int>[2, 2],
    ]) {
      final TwoWayDesign d = designTwoWaySolid(
        shortSpan: 4.0,
        longSpan: 6.0,
        wuKnm2: wu,
        wDeadKnm2: 13.0,
        wLiveKnm2: 5.0,
        fcu: 30,
        fy: 420,
        coverMm: 25,
        barMm: 12,
        shortContinuity: c[0],
        longContinuity: c[1],
        thicknessOverrideMm: 180,
        adjacentSpanMm: 4000,
      )!;
      final double statShort = d.alpha * wu * 16.0 / 8;
      final double statLong = d.beta * wu * 36.0 / 8;
      expect(_ratio(d.mPosShort, d.mNegShort, c[0], statShort),
          closeTo(<double>[1.0, 1.2, 4 / 3][c[0]], 1e-9));
      expect(_ratio(d.mPosLong, d.mNegLong, c[1], statLong),
          closeTo(<double>[1.0, 1.2, 4 / 3][c[1]], 1e-9));
    }
  });

  test('where item 8 reduces the hogging moment the ratio moves by 0.75 there',
      () {
    // A light dead load and a live load over twice it, cast monolithically: the
    // conditions of item 8 hold, the hogging moment takes its 0.75, and the
    // ratio becomes 8/d x (1 + 0.75 n / 2) instead of 8/d x (1 + n / 2). The
    // fingerprint has two families, and which one a panel is in is decided by
    // the reduction, not by the page.
    const double wu = 5.0;
    for (final List<int> c in <List<int>>[
      <int>[1, 0],
      <int>[2, 2],
    ]) {
      final TwoWayDesign d = designTwoWaySolid(
        shortSpan: 5.0,
        longSpan: 6.0,
        wuKnm2: wu,
        wDeadKnm2: 1.5,
        wLiveKnm2: 3.5,
        fcu: 25,
        fy: 420,
        coverMm: 20,
        barMm: 10,
        shortContinuity: c[0],
        longContinuity: c[1],
        thicknessOverrideMm: 140,
        adjacentSpanMm: 5000,
        monolithic: true,
      )!;
      expect(d.negativeReduction!.factor, 0.75);
      const List<double> divisor = <double>[8, 10, 12];
      final double statShort = d.alpha * wu * 25.0 / 8;
      final double statLong = d.beta * wu * 36.0 / 8;
      expect(
          _ratio(d.mPosShort, d.mNegShort, c[0], statShort),
          closeTo(8 / divisor[c[0]] * (1 + 0.75 * c[0] / 2), 1e-9));
      expect(
          _ratio(d.mPosLong, d.mNegLong, c[1], statLong),
          closeTo(8 / divisor[c[1]] * (1 + 0.75 * c[1] / 2), 1e-9));
    }
  });

  test('a live load past table 6-1\'s limit is refused with its number', () {
    // The table's caption on p.6-8 limits it to a uniform live load of 5 kN/m2.
    // A panel at 6 is outside the page, and this build holds no alternative
    // method: it is refused with the number rather than designed on
    // coefficients used outside their scope. 5 itself is inside.
    TwoWayDesign? at(double live) => designTwoWaySolid(
          shortSpan: 5.0,
          longSpan: 6.0,
          wuKnm2: 1.4 * 2.0 + 1.6 * live,
          wDeadKnm2: 2.0,
          wLiveKnm2: live,
          fcu: 25,
          fy: 420,
          coverMm: 20,
          barMm: 10,
          shortContinuity: 2,
          longContinuity: 2,
          thicknessOverrideMm: 140,
          adjacentSpanMm: 5000,
        );
    expect(at(5.0), isNotNull, reason: 'the limit is 5 or less');
    expect(at(6.0), isNull);
    expect(tableScopeRefusal(wLiveKnm2: 6.0),
        contains('limited to a live load of 5 kN/m2'));
    expect(tableScopeRefusal(wLiveKnm2: 6.0), contains('6.0 kN/m2'));
    // A refusal that says why and not what to do leaves the engineer holding
    // it: both ways out are in the sentence.
    expect(tableScopeRefusal(wLiveKnm2: 6.0),
        contains('reduce the live load if this one is not the real one'));
    expect(tableScopeRefusal(wLiveKnm2: 6.0),
        contains('another method - this build does not have one'));
    expect(tableScopeRefusal(wLiveKnm2: 5.0), isNull);
  });
}
