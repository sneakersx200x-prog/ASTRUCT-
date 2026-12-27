// The S1A shape rule, on its own numbers.
//
// The rule is a function of the landing and Ld: a landing that holds Ld keeps
// the bar straight, a landing shorter than Ld makes it turn at the kink. It is
// tested here with numbers rather than through a stair, for two reasons: the
// rule is what needs covering, not one building; and a test with no stair in it
// keeps working when the stair changes.
//
// The case that matters is the one a legal sample cannot produce: on the sample
// stair the landing is 1187 mm against Ld 660, so every sample takes the
// straight branch and the cranked branch would never run in a test.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';

void main() {
  const cover = 20.0;
  const bend = 0.41;

  test('a landing that holds Ld keeps the bar straight', () {
    final r = s1aShapeFor(
      landingMm: 1187,
      ldMm: 660,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    expect(r.shape, 'straight');
    // The bar lies inside the landing: no bend, no Ld past the kink.
    expect(r.cutMm, closeTo(1187 - cover, 1e-9));
  });

  test('a landing shorter than Ld turns the bar at the kink', () {
    final r = s1aShapeFor(
      landingMm: 500,
      ldMm: 660,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    expect(r.shape, 'one crank');
    // The landing leg, the flight leg that makes up the rest of Ld, and the
    // bend taken off once.
    expect(r.cutMm, closeTo(500 - cover + (660 - 500) - bend, 1e-9));
    expect(r.cutMm, greaterThan(500 - cover));
  });

  test('exactly Ld is a straight bar: the rule turns on "holds", not "more"', () {
    final r = s1aShapeFor(
      landingMm: 660,
      ldMm: 660,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    expect(r.shape, 'straight');
    expect(r.cutMm, closeTo(640, 1e-9));
  });

  test('a cranked bar is never shorter than a straight one at the same landing',
      () {
    for (final landing in [200.0, 400.0, 659.0]) {
      final cranked = s1aShapeFor(
        landingMm: landing,
        ldMm: 660,
        coverMm: cover,
        bendProjectionMm: bend,
      );
      final straight = s1aShapeFor(
        landingMm: 660,
        ldMm: 660,
        coverMm: cover,
        bendProjectionMm: bend,
      );
      expect(cranked.shape, 'one crank');
      expect(cranked.cutMm, lessThan(straight.cutMm),
          reason: 'a shorter landing needs less steel, not more');
      expect(cranked.cutMm, greaterThan(landing - cover));
    }
  });
}
