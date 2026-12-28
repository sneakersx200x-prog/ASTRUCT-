// The vault case of 7-6-7, against the table's own numbers.
//
// The vault is the case where the position is not a detail: the same vault over
// a building and on the ground read different columns, and at the bottom of the
// table the two are opposite in sign - a suction against a pressure. So the
// table is checked row by row, then the position that flips it, then the two
// ends where the table stops.
//
//   table (7-8), p.7-99, column (a) the arch:
//     rise/span  above a building      on the ground
//       0.1      -0.90 / -0.90          +0.15 / +0.15
//       0.2      -0.90 /  0.00          +0.30 / +0.30
//       0.3      -0.30 / +0.15          +0.45 / +0.45
//       0.4      +0.40 / +0.40          +0.60 / +0.60
//       0.5      +0.675 / +0.675        +0.75 / +0.75
//       0.6      +0.95 / +0.95          +0.90 / +0.90
//     column (b) runs -0.80 to -1.30 over the same rows, column (c) is -0.50
//     at every one of them.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_special.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

TableReading _ce(double ratio, WindVaultPosition position,
        [WindVaultColumn column = WindVaultColumn.a]) =>
    vaultCe(ratio: ratio, position: position, column: column)!;

WindCaseResult _vault({
  double? rise = 1.0,
  double? span = 5,
  WindVaultPosition? position = WindVaultPosition.aboveBuilding,
  double height = 8,
}) => vaultDesign(
  qKnm2: 0.6,
  exposure: WindExposure.b,
  heightM: height,
  i: WindVaultInputs(riseM: rise, spanM: span, position: position),
);

void main() {
  group('the same vault reads two different columns by where it stands', () {
    test('at rise/span = 0.1 it is a suction above and a pressure on the ground',
        () {
      final above = _ce(0.1, WindVaultPosition.aboveBuilding);
      final ground = _ce(0.1, WindVaultPosition.onGround);
      expect(above.low, -0.90);
      expect(ground.low, 0.15);
      // Opposite in sign, not merely different: this is the whole reason the
      // position has no default.
      expect(above.low * ground.low, lessThan(0));
    });

    test('by rise/span = 0.4 both are a pressure, and the ground is the larger',
        () {
      final above = _ce(0.4, WindVaultPosition.aboveBuilding);
      final ground = _ce(0.4, WindVaultPosition.onGround);
      expect(above.low, 0.40);
      expect(ground.low, 0.60);
      expect(ground.low, greaterThan(above.low));
    });

    test('at the top row the order has turned over: 0.95 against 0.90', () {
      final above = _ce(0.6, WindVaultPosition.aboveBuilding);
      final ground = _ce(0.6, WindVaultPosition.onGround);
      expect(above.low, 0.95);
      expect(ground.low, 0.90);
      expect(above.low, greaterThan(ground.low));
    });

    test('the row at 0.2 above prints a range, and both ends are kept', () {
      final r = _ce(0.2, WindVaultPosition.aboveBuilding);
      expect(r.low, -0.90);
      expect(r.high, 0.00);
      // A single number here would lose one of the two the table prints.
      expect(r.low, isNot(r.high));
    });
  });

  group('the other two columns', () {
    test('column (c) is -0.50 at every row of the table', () {
      for (final ratio in [0.1, 0.2, 0.3, 0.4, 0.5, 0.6]) {
        expect(_ce(ratio, WindVaultPosition.aboveBuilding, WindVaultColumn.c).low,
            -0.50, reason: 'ratio $ratio');
      }
    });

    test('column (b) runs from -0.80 to -1.30, growing all the way', () {
      expect(_ce(0.1, WindVaultPosition.aboveBuilding, WindVaultColumn.b).low,
          -0.80);
      expect(_ce(0.6, WindVaultPosition.aboveBuilding, WindVaultColumn.b).low,
          -1.30);
      var previous = 0.0;
      for (final ratio in [0.1, 0.2, 0.3, 0.4, 0.5, 0.6]) {
        final v = _ce(ratio, WindVaultPosition.aboveBuilding, WindVaultColumn.b).low;
        expect(v, lessThan(previous), reason: 'ratio $ratio');
        previous = v;
      }
    });
  });

  group('between the printed rows it interpolates', () {
    test('0.15 is half way from -0.90 to -0.90 above, and from 0.15 to 0.30 down',
        () {
      expect(_ce(0.15, WindVaultPosition.aboveBuilding).low, closeTo(-0.90, 1e-12));
      expect(_ce(0.15, WindVaultPosition.onGround).low, closeTo(0.225, 1e-12));
    });

    test('0.35 is half way from -0.30 to 0.40 above', () {
      // (-0.30 + 0.40) / 2 = 0.05
      expect(_ce(0.35, WindVaultPosition.aboveBuilding).low, closeTo(0.05, 1e-12));
    });
  });

  group('the table stops at both ends, and the case stops with it', () {
    test('a rise under a tenth of the span is below the first row', () {
      final r = _vault(rise: 0.05, span: 5);
      expect(r.gates.map((g) => g.code), contains('VAULT_RATIO_BELOW_TABLE'));
      expect(r.refusals.map((e) => e.code), contains('VAULT_RATIO_BELOW_TABLE'));
    });

    test('a rise over six tenths is above the last one', () {
      final r = _vault(rise: 3.5, span: 5);
      expect(r.gates.map((g) => g.code), contains('VAULT_RATIO_ABOVE_TABLE'));
      expect(r.refusals.map((e) => e.code), contains('VAULT_RATIO_ABOVE_TABLE'));
    });

    test('a span of zero is refused before any ratio is formed', () {
      final r = _vault(span: 0);
      expect(r.refusals, isNotEmpty);
      expect(r.gates, isEmpty);
    });

    test('the position has no default', () {
      final r = _vault(position: null);
      expect(r.refusals.map((e) => e.code), contains('VAULT_POSITION_NOT_SET'));
    });
  });
}
