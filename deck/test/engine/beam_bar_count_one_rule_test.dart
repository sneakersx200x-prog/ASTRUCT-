// One rule for the number of bars, because there were two.
//
// The bar call on the drawing and in the report read `max(2, ceil(area / one))`.
// The crack check read `max(1, round(area / one))` off the same area. Two rules
// for one quantity is how a beam comes to be checked with two bars and drawn
// with three - and the checked number is the one the crack width is computed
// on, so the two numbers are not the same beam.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/bar_schedule.dart';

void main() {
  test('the bar count rounds up, and never goes below two', () {
    // 469 mm2 at Ø16: 2.33 bars. Rounding gave two, and two bars of Ø16 carry
    // 402 mm2 - a beam drawn with three and checked with two.
    expect(barCountFor(469, 16), 3);
    // 583 mm2 at Ø16: 2.90 bars. Round and ceil agree here; both must say 3.
    expect(barCountFor(583, 16), 3);
    // 701.5 mm2 at Ø16: 3.49 bars. Round gave 3 (603 mm2, short of the area the
    // flexure asked for), ceil gives 4.
    expect(barCountFor(701.5, 16), 4);
    // A required area under one bar is still two bars: one bar is not a beam.
    expect(barCountFor(100, 16), 2);
    // No diameter is not a count: it says two, the same as the bar call does.
    expect(barCountFor(500, 0), 2);
  });
}
