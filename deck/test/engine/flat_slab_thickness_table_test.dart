// Table 6-3 on printed 6-18, all thirty cells.
//
// The map in the engine is the table; this file is the second copy of it, and a
// second copy is what a table needs: an edit to the engine that nobody read the
// page for breaks this test instead of quietly changing a divisor. The interior
// row without a drop panel was read against the print (Ln/33 at fy 420); the
// other twenty-nine cells are transcribed from the sheet and marked as such in
// the engine.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/flat_slab.dart';

void main() {
  // grade: [exterior without a beam, exterior with a beam, interior]
  const withoutDrop = <int, List<int>>{
    350: [32, 35, 35],
    420: [30, 33, 33],
    500: [28, 31, 31],
    600: [24, 26, 26],
    700: [20, 22, 22],
  };
  const withDrop = <int, List<int>>{
    350: [35, 38, 38],
    420: [33, 36, 36],
    500: [31, 34, 34],
    600: [26, 29, 29],
    700: [22, 24, 24],
  };
  const edges = [
    FlatSlabEdge.exteriorWithoutBeam,
    FlatSlabEdge.exteriorWithBeam,
    FlatSlabEdge.interior,
  ];

  test('the thirty cells, no drop panel', () {
    for (final grade in withoutDrop.keys) {
      for (var i = 0; i < edges.length; i++) {
        expect(
          flatSlabThicknessDivisor(
            fy: grade.toDouble(),
            edge: edges[i],
            hasDropPanel: false,
          ),
          withoutDrop[grade]![i],
          reason: 'fy $grade, ${edges[i].name}, no drop panel',
        );
      }
    }
  });

  test('the thirty cells, with a drop panel', () {
    for (final grade in withDrop.keys) {
      for (var i = 0; i < edges.length; i++) {
        expect(
          flatSlabThicknessDivisor(
            fy: grade.toDouble(),
            edge: edges[i],
            hasDropPanel: true,
          ),
          withDrop[grade]![i],
          reason: 'fy $grade, ${edges[i].name}, with a drop panel',
        );
      }
    }
  });

  test('a drop panel only ever lets the slab be thinner', () {
    for (final grade in withoutDrop.keys) {
      for (var i = 0; i < edges.length; i++) {
        expect(
          withDrop[grade]![i],
          greaterThanOrEqualTo(withoutDrop[grade]![i]),
          reason: 'fy $grade, ${edges[i].name}: a drop panel cannot require '
              'more depth than no drop panel',
        );
      }
    }
  });

  test('a grade the table does not print is not interpolated', () {
    for (final grade in [300.0, 375.0, 450.0, 550.0, 650.0, 800.0]) {
      expect(
        flatSlabThicknessDivisor(
          fy: grade,
          edge: FlatSlabEdge.interior,
          hasDropPanel: false,
        ),
        isNull,
        reason: 'fy $grade is not a row of the table',
      );
    }
  });
}
