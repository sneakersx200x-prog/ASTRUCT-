import 'package:flutter_test/flutter_test.dart';

import '../../lib/engine/input/tools/column_bars.dart';

void main() {
  test('a 600 x 600 column may not be four bars at the corners', () {
    // cl. 6-4-7 item و, printed p.6-55: a side over 300 mm takes intermediate
    // bars, whatever the steel area asks for. Four bars in a 600 mm side is the
    // detail the clause forbids, and it is the detail a design that reads only
    // the area produces.
    final layout = columnLongitudinalLayout(bMm: 600, hMm: 600);
    expect(layout.cornerOnly, isFalse,
        reason: 'a 600 mm side was detailed with corner bars alone');
    expect(layout.bars, greaterThan(4));
    expect(layout.spacingMm, lessThanOrEqualTo(kColumnBarMaxSpacingMm));
  });

  test('a 300 x 300 column is four corner bars and no more', () {
    final layout = columnLongitudinalLayout(bMm: 300, hMm: 300);
    expect(layout.cornerOnly, isTrue);
    expect(layout.bars, 4);
  });

  test('301 mm is already past the corner-only line', () {
    expect(cornerBarsOnlyAllowed(300), isTrue);
    expect(cornerBarsOnlyAllowed(301), isFalse);
    expect(barsAlongFace(301), greaterThan(2));
  });

  test('the count the clause forces is checked against its own ceiling', () {
    // The same page prints 4 % interior / 5 % edge / 6 % corner / 8 % at a lap.
    // A count that fixes the spacing can cross that ceiling, and then the app
    // has answered one clause by breaking another.
    final layout = columnLongitudinalLayout(bMm: 350, hMm: 350);
    expect(layout.bars, 8);
    expect(
      longitudinalRatio(bMm: 350, hMm: 350, bars: layout.bars, barDiaMm: 25),
      lessThan(maxLongitudinalRatio(ColumnPosition.interior)),
      reason: 'eight phi 25 in a 350 square is over the interior ceiling',
    );
  });

  test('no face over 300 mm is detailed with bars further apart than 250 mm', () {
    // 300 is outside the clause's reach: a 300 mm side is the last one that may
    // carry corner bars alone, and four corner bars on it are 300 mm apart by
    // definition. The rule starts at 301, and that is where this list starts.
    for (final side in <double>[301, 450, 600, 750, 900, 1200]) {
      final layout = columnLongitudinalLayout(bMm: side, hMm: side);
      expect(layout.spacingMm, lessThanOrEqualTo(kColumnBarMaxSpacingMm),
          reason: 'a $side mm side came out at ${layout.spacingMm} mm');
    }
  });
}
