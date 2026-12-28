// A buckling length the engineer stated is used as stated.
//
// The workbook's route is a hand-entered H0/H (Inputs!C106). The app now also
// computes one from the joint stiffness, and a computed number that overrode a
// stated one would be the app eating the engineer's decision. So the stated
// factor wins on both routes: the plain one and the one that carries alphas.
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

const ColumnsConfig _nothingStated = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.two,
  bottomEndCase: ColumnEndCase.two,
);

void main() {
  test('the stated factor is the ratio, and it says where it came from', () {
    final EffectiveLength e = _stated.effectiveLength;
    expect(e.ratio, 1.20);
    expect(e.source, kEffectiveLengthManual);
  });

  test('the stated factor still wins when alphas are handed in', () {
    // The defect: effectiveLengthWith went straight to the computed alpha, so
    // a stated ke was overridden by machinery the engineer never asked for.
    final EffectiveLength e = _stated.effectiveLengthWith(
      alphaTop: 0.80,
      alphaBottom: 10,
    );
    expect(e.ratio, 1.20, reason: 'the stated 1.20, not the computed 2.24');
    expect(e.source, kEffectiveLengthManual);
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
