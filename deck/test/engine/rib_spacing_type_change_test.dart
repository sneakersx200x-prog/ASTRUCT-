// The spacing follows the type, in both directions.
//
// A project holds one number for the rib spacing, and the type says what it
// means: the clear space e for a hollow-block floor, the centre spacing S for a
// waffle. Changing the type without converting the number changes the floor
// behind the engineer's back - 500 clear became 500 centres, a 380 mm-clear
// waffle nobody asked for - and nothing on the page said so.
//
// Both directions are here because a one-way conversion drifts: 500 to 620 is
// right, and 620 back to 500 has to be right too, or every switch walks the
// number further from where it started.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';

void main() {
  const double ribWidth = 120;

  test('a hollow-block clear space becomes centres going to a waffle', () {
    expect(
      ribSpacingAfterTypeChange(
        fromType: 1,
        toType: 2,
        storedMm: 500,
        ribWidthMm: ribWidth,
      ),
      620,
    );
  });

  test('a waffle centre spacing becomes clear space coming back', () {
    expect(
      ribSpacingAfterTypeChange(
        fromType: 2,
        toType: 1,
        storedMm: 620,
        ribWidthMm: ribWidth,
      ),
      500,
    );
  });

  test('the two directions are inverses, so switching does not drift', () {
    double at(int from, int to, double stored) => ribSpacingAfterTypeChange(
          fromType: from,
          toType: to,
          storedMm: stored,
          ribWidthMm: ribWidth,
        );
    expect(at(2, 1, at(1, 2, 500)), closeTo(500, 1e-9));
    expect(at(1, 2, at(2, 1, 620)), closeTo(620, 1e-9));
  });

  test('a change to or from solid leaves the stored number alone', () {
    expect(
      ribSpacingAfterTypeChange(
        fromType: 0,
        toType: 1,
        storedMm: 500,
        ribWidthMm: ribWidth,
      ),
      500,
    );
    expect(
      ribSpacingAfterTypeChange(
        fromType: 2,
        toType: 0,
        storedMm: 620,
        ribWidthMm: ribWidth,
      ),
      620,
    );
  });

  test('the same type keeps its number', () {
    expect(
      ribSpacingAfterTypeChange(
        fromType: 1,
        toType: 1,
        storedMm: 500,
        ribWidthMm: ribWidth,
      ),
      500,
    );
  });
}
