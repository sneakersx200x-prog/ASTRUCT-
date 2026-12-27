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

  test('the bar is cranked whatever the landing is', () {
    for (final landing in [300.0, 660.0, 1187.0, 2000.0]) {
      final r = s1aShapeFor(
        landingMm: landing,
        ldMm: 660,
        coverMm: cover,
        bendProjectionMm: bend,
      );
      expect(r.shape, 'one crank',
          reason: 'landing $landing: Ld governs, not the landing');
    }
  });

  test('the bar reaches Ld each side of the kink', () {
    // The landing leg runs from the landing's far edge to the kink, and the
    // flight leg runs Ld past it: the bar covers the landing and Ld of flight.
    final r = s1aShapeFor(
      landingMm: 1187,
      ldMm: 660,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    expect(r.cutMm, closeTo(1187 - cover + 660 - bend, 1e-9));
    expect(r.cutMm, greaterThanOrEqualTo(2 * 660),
        reason: 'Ld on the landing side and Ld on the flight side');
  });

  test('a longer landing is a longer bar, one for one', () {
    final short = s1aShapeFor(
      landingMm: 900,
      ldMm: 660,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    final long = s1aShapeFor(
      landingMm: 1400,
      ldMm: 660,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    expect(long.cutMm - short.cutMm, closeTo(500, 1e-9));
  });

  test('a longer Ld is a longer bar, one for one', () {
    final a = s1aShapeFor(
      landingMm: 1187,
      ldMm: 500,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    final b = s1aShapeFor(
      landingMm: 1187,
      ldMm: 800,
      coverMm: cover,
      bendProjectionMm: bend,
    );
    expect(b.cutMm - a.cutMm, closeTo(300, 1e-9));
  });
}
