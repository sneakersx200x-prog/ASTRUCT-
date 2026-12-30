// The deflection check still refuses a panel that is genuinely weak.
//
// The two-way correction (`serviceMomentShort` on the panel's own alpha, and
// `loadShare` scaling the deflection to the strip that carries that moment)
// makes a 140 mm panel on a 5 m span pass - and it should: L/510 is a sound
// slab, and the 118.7 mm the old one-way route gave it was the artifact that
// made every panel fail. This file is the other side of that: a panel the code
// itself would refuse, 100 mm on a 6 m span, L/60, must still fail, and the
// same panel at 160 mm must pass. Without the second half a patch that simply
// stopped checking would pass this file too.
//
// The numbers are the engine's, not the sheet's: 100 mm, 6.00 x 6.00 m, fcu 25,
// fy 400, cover 20, bar 10, live 2.0, both ends simply supported.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/design/slab/slab_deflection.dart';

TwoWayDesign _panel({required double thickness, double shortSpan = 6.0}) {
  final double dead = thickness * 25 / 1000 + 3;
  const double live = 2;
  final TwoWayDesign? g = designTwoWaySolid(
    shortSpan: shortSpan,
    longSpan: shortSpan,
    wuKnm2: 1.4 * dead + 1.6 * live,
    wDeadKnm2: dead,
    wLiveKnm2: live,
    fcu: 25,
    fy: 400,
    coverMm: 20,
    barMm: 10,
    shortContinuity: 0,
    longContinuity: 0,
    thicknessOverrideMm: thickness,
    sustainedLiveFraction: 0.3,
    zeta1: 2.0,
    zeta2: 1.2,
  );
  expect(g, isNotNull, reason: 'the panel $thickness mm has a design');
  return g!;
}

void main() {
  test('100 mm on a 6 m span is refused: 112.0 mm against 24.0', () {
    final g = _panel(thickness: 100);
    final SlabPanelDeflection d = g.deflection!;
    final double total = d.deltaTotalMm + d.deltaIncrementalMm!;
    expect(total, closeTo(112.0, 0.5));
    expect(d.limitTotalMm, closeTo(24.0, 0.05));
    // Eq 4-76, the instantaneous part under live load, fails too: L/360 of
    // 6000 mm is 16.7 mm and the panel's live part is 19.5.
    expect(d.deltaLiveInstantMm, greaterThan(d.limitLiveInstantMm));
    expect(g.deflectionState, SlabDeflectionState.computed);
    expect(g.deflectionOk, isFalse);
  });

  test('the same panel at 160 mm passes, so the check is not a blanket no', () {
    final g = _panel(thickness: 160);
    final SlabPanelDeflection d = g.deflection!;
    expect(d.deltaTotalMm + d.deltaIncrementalMm!, lessThan(d.limitTotalMm));
    expect(g.deflectionOk, isTrue);
  });

  test('the short direction carries alpha of the load, not the whole of it', () {
    // r = 1.0, table (6-1) p.6-8: alpha = 0.35, so the deflection is the
    // deflection of a strip under 0.35 of the panel's load.
    final g = _panel(thickness: 100);
    expect(g.alpha, closeTo(0.35, 0.005));
    final SlabPanelDeflection d = g.deflection!;
    expect(
      d.notes.any((SlabDeflectionNote n) => n.en().contains('0.35')),
      isTrue,
      reason: 'the row says which share of the load it is built on',
    );
  });
}
