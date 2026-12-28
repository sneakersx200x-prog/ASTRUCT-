// A stated ke is a comparison, not the design.
//
// The workbook's route is a hand-entered H0/H (Inputs!C106) - one number for the
// whole building, and table 6-1-1's lightest cell is the case pair (1,1). The
// design therefore takes the end cases, and the stated number stays beside it:
// printed, marked when it is under the table, and never used to size a column.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

const ColumnsConfig _stated = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.two,
  bottomEndCase: ColumnEndCase.two,
  keManual: 1.20,
);

const ColumnsConfig _statedNoEnds = ColumnsConfig(
  fcu: 30,
  fy: 420,
  keManual: 1.20,
);

const ColumnsConfig _nothingStated = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.two,
  bottomEndCase: ColumnEndCase.two,
);

void main() {
  test('the design takes the end cases, not the stated number', () {
    final EffectiveLength e = _stated.effectiveLength;
    expect(e.ratio, 1.50, reason: 'table 6-2 for the pair (2,2)');
    expect(e.source, isNot(kEffectiveLengthManual));
  });

  test('the stated number is kept beside the design, with its source', () {
    final EffectiveLength? k = _stated.keComparison;
    expect(k, isNotNull);
    expect(k!.ratio, 1.20);
    expect(k.source, kEffectiveLengthManual);
  });

  test('the stated number does not enter the route that carries alphas', () {
    final EffectiveLength e = _stated.effectiveLengthWith(
      alphaTop: 0.80,
      alphaBottom: 10,
    );
    expect(e.ratio, closeTo(2.24, 1e-9),
        reason: 'the computed route, not the stated 1.20');
    expect(e.source, kEffectiveLengthGeneralUnbraced);
  });

  test('a stated number with no end cases does not design a column', () {
    final EffectiveLength e = _statedNoEnds.effectiveLength;
    expect(e.ok, isFalse, reason: 'no ends stated, so no H_e');
    expect(e.refusalKey, isNotNull);
  });

  test('with nothing stated the alphas decide', () {
    final EffectiveLength e = _nothingStated.effectiveLengthWith(
      alphaTop: 0.80,
      alphaBottom: 10,
    );
    expect(e.ratio, closeTo(2.24, 1e-9));
    expect(e.source, kEffectiveLengthGeneralUnbraced);
  });
}
