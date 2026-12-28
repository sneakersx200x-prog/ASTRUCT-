// The rectangular column's cap is table 6-8's, and the load ratio does not
// change it.
//
// Table 6-9-b prints 28 / 20 / 23 conditioned on the load ratio, but it is the
// table for CIRCULAR columns (p.6-44): reading those numbers onto a rectangular
// column would be applying another column's exception. The relaxation that does
// apply is table 6-9-a's 35 / 25, and only under its own two conditions.
// The numbers are written here rather than read from the code they guard.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';

void main() {
  test('unbraced: 23 whatever the load ratio', () {
    for (final double ratio in <double>[0.25, 0.45, 0.49]) {
      expect(
        slendernessVerdict(
          lambda: 22,
          braced: false,
          eOverT: 0.02,
          loadRatio: ratio,
        ).maxLimit,
        23,
        reason: 'ratio $ratio: table 6-8 has no condition on the load',
      );
    }
  });

  test('table 6-9-a lifts the cap only under both of its conditions', () {
    final SlendernessVerdict lifted = slendernessVerdict(
      lambda: 24,
      braced: false,
      eOverT: 0.02,
      loadRatio: 0.45,
    );
    expect(lifted.allowedLimit, 25, reason: 'the exception of 6-9-a');
    final SlendernessVerdict notLifted = slendernessVerdict(
      lambda: 24,
      braced: false,
      eOverT: 0.02,
      loadRatio: 0.55,
    );
    expect(notLifted.refused, isTrue,
        reason: 'the ratio is over 0.50, so 6-9-a does not reach it');
  });

  test('braced keeps its own cap', () {
    expect(
      slendernessVerdict(lambda: 25, braced: true, eOverT: 0.02, loadRatio: 0.45)
          .maxLimit,
      30,
    );
  });
}
