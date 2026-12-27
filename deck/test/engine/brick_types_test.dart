// The brick densities, and where each one comes from.
//
// ECP 201/2012 table (1-3), printed p.19, read on the page image 2026-12-27:
//
//   طوب طفلي مثقب (تبعاً لنسبة الفراغات)  12-15
//   طوب أسمنتي مصمت                       20
//   طوب أسمنتي مفرغ                        14-18
//   طوب جيري رملي مصمت                     18.5
//   طوب جيري رملي مفرغ                     14
//   طوب جيري رملي خفيف الوزن               7-8
//
// There is no row for solid clay brick. The 18 the app uses for it is the trade
// figure for solid clay brickwork and says so in its comment; it is not a
// clause number and this test does not pretend it is.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/materials/material_tables.dart';

void main() {
  test('the cement brick is the table row, exactly', () {
    expect(BrickType.solidCement20x10x6.densityKnM3, 20);
  });

  test('the perforated clay brick is the top of the table range', () {
    // The table's range is 12-15 because the density follows the void ratio,
    // which the app does not ask for. The top is taken, so the wall is never
    // lighter than the table allows.
    expect(BrickType.perforatedClay25x12x6.densityKnM3, 15);
    expect(BrickType.perforatedClay25x12x6.densityKnM3,
        greaterThanOrEqualTo(12));
  });

  test('the lime-sand solid brick is the table row, exactly', () {
    expect(BrickType.limeSandSolid25x12x6.densityKnM3, 18.5);
  });

  test('the solid clay brick is heavier than the perforated one', () {
    // Solid brickwork carries no voids, so it cannot be lighter than the
    // perforated row of the same material.
    expect(BrickType.red25x12x6.densityKnM3,
        greaterThan(BrickType.perforatedClay25x12x6.densityKnM3));
  });

  test('every brick a project can pick is in the list a screen reads', () {
    for (final BrickType b in <BrickType>[
      BrickType.red25x12x6,
      BrickType.perforatedClay25x12x6,
      BrickType.limeSandSolid25x12x6,
      BrickType.solidCement20x10x6,
    ]) {
      expect(BrickType.byId(b.id), isNotNull, reason: b.id);
    }
  });
}
