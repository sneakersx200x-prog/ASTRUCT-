// A column tie's spacing is a positive number, and the count says so.
//
// `StirrupDetail.forColumn` divides by the spacing to get the ties in the
// critical region. Zero there is not a tight tie: it is a division by zero, and
// the infinity that comes back throws inside `ceil()` - somewhere in the report,
// with nothing naming the value that was wrong.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/stirrup_detail.dart';

StirrupDetail _detail({required double endMm, required double midMm}) =>
    StirrupDetail.forColumn(
      bMm: 400,
      hMm: 400,
      coverMm: 40,
      diaMm: 8,
      barDiaMm: 16,
      spacingMidMm: midMm,
      spacingEndMm: endMm,
      confineLengthMm: 500,
      storeyHeightMm: 3000,
      storeys: 3,
      innerTieCount: 0,
    );

void main() {
  test('a real spacing gives a count', () {
    final StirrupDetail d = _detail(endMm: 100, midMm: 200);
    expect(d.count, greaterThan(0));
  });

  test('a zero end spacing is refused by name, not divided by', () {
    expect(() => _detail(endMm: 0, midMm: 200), throwsArgumentError);
  });

  test('a zero middle spacing is refused by name too', () {
    expect(() => _detail(endMm: 100, midMm: 0), throwsArgumentError);
  });
}
