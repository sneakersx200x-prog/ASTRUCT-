import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

/// The pile reactions, against arithmetic done by hand.
///
/// A column that does not stand on the pile group's centre carries its axial
/// load at an arm, and an arm under a load is a moment about the centroid: it
/// is a sum of moments about a point, not a convention this code is free to
/// leave out. Before this test the engine distributed by the entered moments
/// alone, so a cap with a column 1100 mm off centre and no entered moment
/// reported nine equal reactions.
void main() {
  // A 5.2 m square cap, nine piles at 0.15 / 0.5 / 0.85 of the side.
  const cap = PileCapInput(
    exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCount: 9,
    fcu: 30,
    fy: 400,
    maxAggregateMm: 20,
    puKn: 3000,
    pileCapacityKn: 900,
  );

  test('a column on the centre gives nine equal piles', () {
    final d = PileCapDesign.tryFrom(cap)!;
    expect(d.ex, 0);
    expect(d.ey, 0);
    for (final q in d.pileQ) {
      expect(q, closeTo(3000 / 9, 0.001));
    }
  });

  test('a column off centre carries a moment the entered moments did not name',
      () {
    // 1100 mm off centre in x, nothing in y, no entered moment.
    final d = PileCapDesign.tryFrom(
      cap.copyWith(columnCentreXMm: 2600 + 1100),
    )!;
    expect(d.ex, closeTo(1100, 0.001));
    expect(d.ey, closeTo(0, 0.001));
    expect(d.mxTotalKnm, closeTo(0, 1e-9));
    expect(d.myTotalKnm, closeTo(3000 * 1100 / 1000, 1e-9));

    // By hand: Q = Pu/n + Pu*ex*(x - xbar)/sum(dx^2), with the piles at
    // 780 / 2600 / 4420 on a 5200 side, so (x - xbar) is -1820 / 0 / +1820 and
    // sum(dx^2) = 3*(1820^2 + 0 + 1820^2).
    final sumDx2 = 3 * (1820.0 * 1820.0 + 0 + 1820.0 * 1820.0);
    final arm = 3000 * 1100 * 1820 / sumDx2;
    expect(arm, greaterThan(0), reason: 'the eccentric term is not zero');
    expect(d.pileLoadMaxKn, closeTo(3000 / 9 + arm, 0.01));
    expect(d.pileLoadMinKn, closeTo(3000 / 9 - arm, 0.01));
    // The far pile is the one on the side the column leaned towards.
    final farX = d.pileX[d.pileQ.indexOf(d.pileLoadMaxKn)];
    expect(farX, greaterThan(d.centroidX));
  });

  test('the entered moment and the eccentric one are summed, not chosen', () {
    final d = PileCapDesign.tryFrom(
      cap.copyWith(columnCentreXMm: 2600 + 1100, myKnm: 200),
    )!;
    expect(d.myTotalKnm, closeTo(200 + 3000 * 1100 / 1000, 1e-9));

    final sumDx2 = 3 * (1820.0 * 1820.0 + 0 + 1820.0 * 1820.0);
    final both = (200 + 3000 * 1100 / 1000) * 1000 * 1820 / sumDx2;
    final enteredOnly = 200 * 1000 * 1820 / sumDx2;
    final eccentricOnly = 3000 * 1100 * 1820 / sumDx2;
    expect(both, closeTo(enteredOnly + eccentricOnly, 1e-6));
    expect(d.pileLoadMaxKn, closeTo(3000 / 9 + both, 0.01));
  });

  test('a new cap starts with its column on the group centre', () {
    final d = PileCapDesign.tryFrom(cap)!;
    expect(d.colX, closeTo(d.centroidX, 1e-9));
    expect(d.colY, closeTo(d.centroidY, 1e-9));
  });
}
