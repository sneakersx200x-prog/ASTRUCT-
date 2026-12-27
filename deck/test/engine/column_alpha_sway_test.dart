// 6-31's sway limit, and which side of the four-storey note each building sits
// on. The two branches were swapped: a short building took the flat 0.6 and a
// tall one the rising 0.2 + 0.1 n, so at ten storeys the app allowed 1.2 where
// the clause allows 0.6 - and alpha is what decides braced from unbraced.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';

AlphaSway _alpha(int storeys) => alphaSway(
      hoMm: 3000.0 * storeys,
      totalLoadKn: 20000,
      sumEcIgNmm2: 4.0e14,
      storeys: storeys,
    );

void main() {
  test('fewer than four storeys: 0.2 + 0.1 n', () {
    expect(_alpha(2).limit, closeTo(0.4, 1e-9));
    expect(_alpha(3).limit, closeTo(0.5, 1e-9));
  });

  test('four or more storeys: the flat 0.6', () {
    expect(_alpha(4).limit, 0.6);
    expect(_alpha(10).limit, 0.6);
  });

  test('ten storeys no longer allows 1.2', () {
    expect(_alpha(10).limit, isNot(closeTo(1.2, 1e-9)));
    expect(_alpha(10).limit, lessThan(1.0));
  });
}
