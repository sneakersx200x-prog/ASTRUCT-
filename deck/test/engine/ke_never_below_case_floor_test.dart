// The buckling ratio can never come out under the floor the table prints for
// the case pair the engineer chose.
//
// The equation of p.6-44 measures the joints; the table of 6-1-1 states the
// least each end condition may be. A joint stiffer than its case assumes would
// let the equation fall under that floor, and a column designed under the floor
// of its own case is designed on a condition the clause does not allow. So the
// design takes the larger, and the row says which one it took.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

/// The floors the table prints, written here rather than read from the code
/// this guards: 6-1-1's cells for the pairs a column can have.
const Map<ColumnEndCase, Map<ColumnEndCase, double>> _bracedFloors =
    <ColumnEndCase, Map<ColumnEndCase, double>>{
  ColumnEndCase.one: <ColumnEndCase, double>{
    ColumnEndCase.one: 0.75,
    ColumnEndCase.two: 0.80,
    ColumnEndCase.three: 0.90,
  },
  ColumnEndCase.two: <ColumnEndCase, double>{
    ColumnEndCase.one: 0.80,
    ColumnEndCase.two: 0.85,
    ColumnEndCase.three: 0.95,
  },
  ColumnEndCase.three: <ColumnEndCase, double>{
    ColumnEndCase.one: 0.90,
    ColumnEndCase.two: 0.95,
    ColumnEndCase.three: 1.00,
  },
};

const Map<ColumnEndCase, Map<ColumnEndCase, double>> _unbracedFloors =
    <ColumnEndCase, Map<ColumnEndCase, double>>{
  ColumnEndCase.one: <ColumnEndCase, double>{
    ColumnEndCase.one: 1.20,
    ColumnEndCase.two: 1.30,
    ColumnEndCase.three: 1.60,
  },
  ColumnEndCase.two: <ColumnEndCase, double>{
    ColumnEndCase.one: 1.30,
    ColumnEndCase.two: 1.50,
    ColumnEndCase.three: 1.80,
  },
  ColumnEndCase.three: <ColumnEndCase, double>{
    ColumnEndCase.one: 1.60,
    ColumnEndCase.two: 1.80,
  },
  ColumnEndCase.four: <ColumnEndCase, double>{ColumnEndCase.one: 2.20},
};

void main() {
  for (final bool braced in <bool>[true, false]) {
    final Map<ColumnEndCase, Map<ColumnEndCase, double>> floors =
        braced ? _bracedFloors : _unbracedFloors;
    test('${braced ? 'braced' : 'unbraced'}: never under the case floor', () {
      for (final MapEntry<ColumnEndCase, Map<ColumnEndCase, double>> row
          in floors.entries) {
        for (final MapEntry<ColumnEndCase, double> cell in row.value.entries) {
          // A joint far stiffer than any case assumes: alpha 0.1 at both ends.
          final EffectiveLength e = effectiveLengthRatio(
            braced: braced,
            top: row.key,
            bottom: cell.key,
            alphaTop: 0.1,
            alphaBottom: 0.1,
          );
          expect(e.ok, isTrue, reason: '${row.key.number}-${cell.key.number}');
          expect(
            e.ratio!,
            greaterThanOrEqualTo(cell.value - 1e-9),
            reason: 'ends ${row.key.number}/${cell.key.number}: '
                '${e.ratio} is under the ${cell.value} the table prints',
          );
        }
      }
    });
  }

  test('no case chosen is a refusal, not the lightest cell', () {
    const ColumnsConfig c = ColumnsConfig(fcu: 30, fy: 420);
    final EffectiveLength e = c.effectiveLength;
    expect(e.ok, isFalse);
    expect(e.ratio, isNull, reason: 'not 1.20, and not 0.75');
    expect(e.refusalKey, kEffectiveLengthUnstated);
  });
}
