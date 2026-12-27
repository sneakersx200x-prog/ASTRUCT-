// The cap's quantities, on a cap that is not square.
//
// Two defects came out of the same habit: a number written for one direction and
// used for two.
//
//   formworkM2 = 4 * length * thickness   - the perimeter of a square cap, and
//                                            a short count on every other one.
//   steelBottomKg = barsX * 2 * (width - 2 cover)
//                                          - the 2 stood for "both directions"
//                                            and both were weighed as X bars cut
//                                            to the width.
//
// The cap below is 5200 x 3400 x 1500, cover 75, fcu 30, fy 400, aggregate 20,
// and it designs at 64 T20 across the width and 33 T20 along the length. A
// square cap cannot tell the two formulas apart, which is why this one is not
// square:
//
//   A_bar       = pi * 20^2 / 4                          = 314.159 mm2
//   kg per metre= 314.159 / 1e6 * 7850                    = 2.46615 kg/m
//   X bars run the length: 64 * (5200 - 150)/1000 * 2.46615 = 797.06 kg
//   Y bars run the width:  33 * (3400 - 150)/1000 * 2.46615 = 264.49 kg
//   bottom total                                            = 1061.55 kg
//   top mat: 39 bars each way, T16 (201.06 mm2, 1.5780 kg/m)
//            39 * (5.05 + 3.25) * 1.5780                    = 510.91 kg
//   concrete   5.2 * 3.4 * 1.5                              = 26.52 m3
//   formwork   2 * (5.2 + 3.4) * 1.5                        = 25.80 m2
//             the old 4 * 5.2 * 1.5                         = 31.20 m2, which
//             is the same number only when length == width.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

const _cap = PileCapInput(
  fcu: 30,
  fy: 400,
  maxAggregateMm: 20,
  lengthMm: 5200,
  widthMm: 3400,
  thicknessMm: 1500,
);

const double _bar20 = 3.141592653589793 * 20 * 20 / 4;
const double _bar16 = 3.141592653589793 * 16 * 16 / 4;

void main() {
  test('the two directions carry different bars, so the cap is a real test', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    expect(d.barsX, 64);
    expect(d.barsY, 33);
    expect(d.barsX, isNot(d.barsY));
  });

  test('bottom steel weighs both directions, each at its own length', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    final perM = _bar20 / 1e6 * 7850;
    final x = 64 * (5200 - 2 * 75) / 1000 * perM;
    final y = 33 * (3400 - 2 * 75) / 1000 * perM;
    expect(d.steelBottomKg, closeTo(x + y, 1e-6));
    // The old line: both directions weighed as X bars cut to the width.
    final old = 64 * 2 * (3400 - 2 * 75) / 1000 * perM;
    expect(d.steelBottomKg, isNot(closeTo(old, 1e-6)));
  });

  test('top steel weighs both directions too', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    final perM = _bar16 / 1e6 * 7850;
    final both = 39 * ((5200 - 150) + (3400 - 150)) / 1000 * perM;
    expect(d.steelTopKg, closeTo(both, 1e-6));
  });

  test('formwork is the whole perimeter, not four times the length', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    expect(d.formworkM2, closeTo(2 * (5200 + 3400) * 1500 / 1e6, 1e-9));
    expect(d.formworkM2, closeTo(25.8, 1e-9));
    // The old expression, 4 * length * thickness, on this cap.
    expect(d.formworkM2, isNot(closeTo(31.2, 1e-6)));
  });

  test('concrete is the volume, whatever the shape', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    expect(d.concreteM3, closeTo(5.2 * 3.4 * 1.5, 1e-9));
  });
}
