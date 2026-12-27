// The wall's weight, worked by hand from the table's densities.
//
// brick density x thickness + plaster on both faces x 21 kN/m3, with 21 the
// cement mortar of table (1-3) printed p.20 and the brick densities of the same
// table printed p.19.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/wall_load.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';

void main() {
  // 20 mm of plaster on two faces of cement mortar: 2 x 0.020 x 21 = 0.84.
  test('the plaster on both faces is 0.84 kN/m2 at 20 mm', () {
    expect(
      wallLoadKnm2(
        brick: BrickType.red25x12x6,
        thicknessMm: 250,
        plasterMm: 0,
      ),
      closeTo(4.50, 1e-9),
    );
    expect(
      wallLoadKnm2(
        brick: BrickType.red25x12x6,
        thicknessMm: 250,
        plasterMm: 20,
      ),
      closeTo(4.50 + 0.84, 1e-9),
    );
  });

  test('a 120 mm perforated clay wall is lighter than a 250 mm one', () {
    // 15 x 0.120 = 1.80, plus 0.84 = 2.64.
    expect(
      wallLoadKnm2(
        brick: BrickType.perforatedClay25x12x6,
        thicknessMm: 120,
        plasterMm: 20,
      ),
      closeTo(2.64, 1e-9),
    );
  });

  test('a 200 mm cement brick wall is 4.00 plus its plaster', () {
    // 20 x 0.200 = 4.00, plus 0.84 = 4.84.
    expect(
      wallLoadKnm2(
        brick: BrickType.solidCement20x10x6,
        thicknessMm: 200,
        plasterMm: 20,
      ),
      closeTo(4.84, 1e-9),
    );
  });

  test('one face of plaster is half the plaster weight', () {
    final two = wallLoadKnm2(
      brick: BrickType.red25x12x6,
      thicknessMm: 250,
      plasterMm: 20,
    )!;
    final one = wallLoadKnm2(
      brick: BrickType.red25x12x6,
      thicknessMm: 250,
      plasterMm: 20,
      plasteredFaces: 1,
    )!;
    expect(two - one, closeTo(0.42, 1e-9));
  });

  test('a wall with no thickness is not a wall', () {
    expect(
      wallLoadKnm2(brick: BrickType.red25x12x6, thicknessMm: 0, plasterMm: 20),
      isNull,
    );
    expect(
      wallLoadKnm2(
        brick: BrickType.red25x12x6,
        thicknessMm: 250,
        plasterMm: -5,
      ),
      isNull,
    );
  });
}
