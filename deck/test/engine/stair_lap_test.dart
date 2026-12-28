// The lap length: both conditions of the clause, the floor, and the decision
// about eta that a stair makes and a slab does not.
//
// The numbers come from item 4-2-5-4 on printed 4-57 to 4-59 and table (4-9) on
// printed 4-53, read for fcu 30 with ribbed bars.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_takeoff.dart';

void main() {
  StairLap? lap({
    double dia = 12,
    double provided = 565,
    double required = 229,
    double spliced = 0,
    double underBar = 160,
  }) => stairLapFor(
    diameterMm: dia,
    asProvidedMm2: provided,
    asRequiredMm2: required,
    splicedShare: spliced,
    axialTension: false,
    concreteUnderBarMm: underBar,
  );

  test('the bond lengths are the ones the table prints', () {
    expect(stairBondLengthMm(8), 400);
    expect(stairBondLengthMm(12), 600);
    // A diameter nobody read the table for is not a number.
    expect(stairBondLengthMm(16), isNull);
  });

  test('neither condition met: the lap is the bond length', () {
    final l = lap()!;
    expect(l.multiplier, 1.0);
    expect(l.lapMm, 600);
  });

  test('more than half the bars spliced raises it to 1.3', () {
    final l = lap(spliced: 0.6)!;
    expect(l.multiplier, 1.3);
    expect(l.lapMm, closeTo(780, 1e-9));
  });

  test('steel under twice the required raises it, on its own', () {
    // 400 provided against 229 required is 1.75 times, and the bars are not
    // spliced at all: the second condition alone is enough.
    final l = lap(provided: 400)!;
    expect(l.multiplier, 1.3);
    expect(l.lapMm, closeTo(780, 1e-9));
  });

  test('the floor of 40 phi or 300 holds the small bars up', () {
    // T8: bond 400, and 40 x 8 = 320 is under it, so the bond governs; at 1.0
    // the lap stays 400.
    expect(lap(dia: 8)!.lapMm, 400);
  });

  test('eta is 1.0 under 300 mm of concrete, and the basis says so', () {
    final thin = lap(underBar: 160)!;
    expect(thin.basis, contains('eta = 1.00'));
    final thick = lap(underBar: 400)!;
    expect(thick.basis, contains('eta = 1.30'));
  });

  test('a lap in axial tension is refused, not shortened', () {
    final l = stairLapFor(
      diameterMm: 12,
      asProvidedMm2: 565,
      asRequiredMm2: 229,
      splicedShare: 0,
      axialTension: true,
      concreteUnderBarMm: 160,
    );
    expect(l, isNull);
  });
}
