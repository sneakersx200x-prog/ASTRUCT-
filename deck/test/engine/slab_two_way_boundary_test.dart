// The ratio 2.00 boundary, at the one place both sides of it meet.
//
// 2-1-2-6 definition 2 (printed p.6-4, ECP 203/2025): a rectangular slab is
// one-way when the ratio of its longer to its shorter side «تزيد على ٢» -
// greater than 2. 2-1-2-6-3-1 item 1 (printed p.6-7): it is two-way when that
// ratio «تقل عن أو تساوي ٢» - 2 or less.
//
// So a 5.00 x 10.00 m panel is two-way, and the minimum thickness it must meet
// is a/35 = 142.9 mm, not L/30 = 166.7 mm. The one-way designer took the strict
// `<`, so the same panel was designed two-way and given the one-way floor.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';

void main() {
  PanelResult panel({required double otherSpanM}) => designOneWayPanel(
    spanM: 5,
    otherSpanM: otherSpanM,
    wu: 13.0,
    fcu: 30,
    fy: 400,
    thickness: 160,
    cover: 25,
    barDiameter: 12,
    continuity: 0,
  );

  test('a 5 x 10 panel is two-way and takes a/35', () {
    final PanelResult p = panel(otherSpanM: 10);
    expect(p.minThickness.twoWay, isTrue);
    expect(p.minThickness.divisor, 35);
    expect(p.minThickness.ratioMm, closeTo(5000 / 35, 1e-6));
  });

  test('a 5 x 10.1 panel is one-way and takes L/30', () {
    // Past 2.00 the one-way clause governs: «تزيد على ٢».
    final PanelResult p = panel(otherSpanM: 10.1);
    expect(p.minThickness.twoWay, isFalse);
    expect(p.minThickness.divisor, 30);
    expect(p.minThickness.ratioMm, closeTo(5000 / 30, 1e-6));
  });
}
