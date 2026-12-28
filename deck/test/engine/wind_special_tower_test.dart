import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/wind/wind_special.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

WindCaseResult _tower({
  double? e = 0.2,
  WindTowerShape? shape = WindTowerShape.squareFlat,
  double? members = 5,
  double? enclosed = 100,
  double height = 20,
  double q = 0.6,
}) => towerDesign(
  qKnm2: q,
  exposure: WindExposure.b,
  i: WindTowerInputs(
    e: e,
    shape: shape,
    memberAreaM2: members,
    enclosedAreaM2: enclosed,
    heightM: height,
  ),
);

void main() {
  group('the reference area is the members, not the outline', () {
    test('the area on the card is the member area', () {
      expect(_tower(members: 5, enclosed: 100).areaM2, 5);
    });
    test('a hundred times the enclosed area does not change the force', () {
      final small = _tower(members: 5, enclosed: 10);
      final large = _tower(members: 5, enclosed: 10000);
      expect(large.forceKn, closeTo(small.forceKn!, 1e-12));
    });
    test('doubling the member area doubles the force', () {
      final one = _tower(members: 5);
      final two = _tower(members: 10);
      expect(two.forceKn! / one.forceKn!, closeTo(2, 1e-12));
    });
    test('the force is the coefficient times k times q times the member area', () {
      final r = _tower(members: 5);
      final cf = towerCf(shape: WindTowerShape.squareFlat, e: 0.2)!;
      final k = r.forceKn! / (cf.low * 0.6 * 5);
      expect(k, greaterThan(0));
      expect(k, lessThan(3));
    });
  });

  group('the coefficient is read row by row', () {
    test('the printed rows read their own numbers', () {
      expect(towerCf(shape: WindTowerShape.squareFlat, e: 0.0)!.low, 4.00);
      expect(towerCf(shape: WindTowerShape.squareFlat, e: 0.1)!.low, 3.50);
      expect(towerCf(shape: WindTowerShape.squareFlat, e: 0.2)!.low, 3.00);
      expect(towerCf(shape: WindTowerShape.squareFlat, e: 0.3)!.low, 2.60);
    });
    test('the curve falls and then rises again', () {
      final first = towerCf(shape: WindTowerShape.squareFlat, e: 0.0)!.low;
      final last = towerCf(shape: WindTowerShape.squareFlat, e: 1.0)!.low;
      var lowest = first;
      for (final e in [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]) {
        final v = towerCf(shape: WindTowerShape.squareFlat, e: e)!.low;
        if (v < lowest) lowest = v;
      }
      expect(lowest, lessThan(first));
      expect(last, greaterThan(lowest));
      expect(last, lessThan(first));
    });
    test('a value between two printed rows has no coefficient at all', () {
      expect(towerCf(shape: WindTowerShape.squareFlat, e: 0.15), isNull);
      expect(towerCf(shape: WindTowerShape.squareFlat, e: 0.33), isNull);
    });
    test('the shape is a column of the table, not a factor on it', () {
      final square = towerCf(shape: WindTowerShape.squareFlat, e: 0.2)!.low;
      final triangle = towerCf(shape: WindTowerShape.triangleFlat, e: 0.2)!.low;
      expect(square, 3.00);
      expect(triangle, isNot(square));
      expect(triangle, greaterThan(0));
    });
  });

  group('a solidity the table does not print stops the case', () {
    test('0.15 is refused, and the refusal names the row', () {
      final r = _tower(e: 0.15);
      expect(r.forceKn, isNull);
      expect(r.refusals, isNotEmpty);
      expect(r.gates.map((g) => g.code), contains('TOWER_E_NOT_PRINTED'));
    });
    test('a missing solidity is not read as zero', () {
      final r = _tower(e: null);
      expect(r.forceKn, isNull);
      expect(r.refusals, isNotEmpty);
    });
    test('a missing member area is refused, not filled from the outline', () {
      final r = _tower(members: null);
      expect(r.forceKn, isNull);
      expect(r.refusals.map((e) => e.code), contains('TOWER_AREA_NOT_SET'));
    });
  });
}
