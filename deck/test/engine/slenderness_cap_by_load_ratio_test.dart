// Table 6-9-ب conditions the unbraced slenderness cap on the load ratio.
//
// The engine gave every unbraced column 23, whatever its load. The table prints
// 23 where P_u,applied/P_u is at most 0.30 and 20 where it is at most 0.50 - so
// a column at 0.45 load was allowed a slenderness the table does not allow it.
// The numbers are written here rather than read from the code they guard.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';

void main() {
  test('unbraced: 23 under a third of the capacity, 20 above it', () {
    expect(
      slendernessVerdict(lambda: 22, braced: false, eOverT: 0.02, loadRatio: 0.25)
          .maxLimit,
      23,
    );
    expect(
      slendernessVerdict(lambda: 22, braced: false, eOverT: 0.02, loadRatio: 0.45)
          .maxLimit,
      20,
    );
  });

  test('a column the table refuses is refused, not carried as slender', () {
    final SlendernessVerdict v = slendernessVerdict(
      lambda: 22,
      braced: false,
      eOverT: 0.20,
      loadRatio: 0.45,
    );
    expect(v.refused, isTrue, reason: '22 is over the 20 the table prints here');
  });

  test('braced keeps its own cap', () {
    expect(
      slendernessVerdict(lambda: 25, braced: true, eOverT: 0.02, loadRatio: 0.45)
          .maxLimit,
      30,
    );
  });
}
