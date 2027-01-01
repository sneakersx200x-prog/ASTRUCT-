// One member has one effective depth.
//
// The combined footing and the pile cap each computed d twice: once to the
// bar's outer face for the shear and the punching, and once to its centre for
// the flexure. On a phi16 the two are 8 mm apart, on a phi32 sixteen, and the
// member was checked in shear at a depth its own steel was not designed at.
//
// These are the two numbers measured on the head before the fix:
//   combined footing, 800 mm thick, cover 75, phi16: shear 709, flexure 717
//   pile cap,        1500 mm thick, cover 75, phi20: shear 1405, flexure 1415
// The fix leaves one d per member, measured to the centre of the bar, and the
// second place reads it instead of computing it again.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/project/combined_footing_input.dart';

CombinedFootingDesign _combined({double barMm = 16}) =>
    CombinedFootingDesign.tryFrom(
      CombinedFootingInput(
        eSoilKnm2: 20000,
        dead1Kn: null,
        dead2Kn: null,
        qAllKnm2: 200,
        fcu: 30,
        fy: 400,
        bottomBarMm: barMm,
      ),
    )!;

void main() {
  test('the combined footing has one depth, to the centre of its bar', () {
    final c = _combined();
    expect(c.effectiveDepthMm, c.flexureDepthMm,
        reason: 'the shear and the flexure are checked at one depth');
    expect(c.effectiveDepthMm, 800 - 75 - 16 / 2);
    expect(c.effectiveDepthMm, 717);
  });

  test('a bigger bar moves that one depth, and moves it once', () {
    final c = _combined(barMm: 32);
    expect(c.effectiveDepthMm, c.flexureDepthMm);
    expect(c.effectiveDepthMm, 800 - 75 - 32 / 2);
    // The gap the two formulas left on this bar: 16 mm.
    expect(c.effectiveDepthMm - (800 - 75 - 32), 16);
  });

  test('the pile cap has one depth, to the centre of its bar', () {
    const capInput = PileCapInput(
      exposureWmaxMm: 0.20,
      pileCapacityKn: 1500,
      pileCount: 9,
      fcu: 30,
      fy: 400,
      maxAggregateMm: 20,
    );
    final cap = PileCapDesign.tryFrom(capInput)!;
    expect(cap.d, cap.flexureDepth,
        reason: 'the punching and the flexure are checked at one depth');
    expect(cap.d, 1500 - 75 - 20 / 2);
    expect(cap.d, 1415);
  });
}
