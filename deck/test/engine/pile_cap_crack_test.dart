// The crack check reads both directions, and says which one governs.
//
// The block computed X and only X: asPerMetre, sRm, fs and wk all came from
// momentX and asProvidedX. On the cap below the Y direction governs - 1.319
// against X's 0.988 - so the old row passed a cap that fails its own crack
// check, and the number it printed was about a direction that was not the
// problem.
//
// The arithmetic is the clause's own (his C180 to C189): the ratio is
// w_k / w_max with w_k = 1.7 s_rm eps_sm, and each direction takes its own
// spread - X bars across the width, Y bars along the length - and its own
// service moment. This test holds the two directions apart and holds the row to
// the larger of them, which is the part that was missing.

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

void main() {
  test('the two directions are computed apart', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    expect(d.crackRatioX, closeTo(0.98828, 1e-4));
    expect(d.crackRatioY, closeTo(1.31915, 1e-4));
    expect(d.crackRatioX, isNot(closeTo(d.crackRatioY, 1e-3)));
  });

  test('the row is the larger direction, and names it', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    expect(d.crackRatio, d.crackRatioY);
    expect(d.crackRatio, greaterThan(d.crackRatioX));
    expect(d.crackGoverns, 'Y');
    expect(d.crackGovernsY, isTrue);
  });

  test('the direction the old check read would have passed this cap', () {
    final d = PileCapDesign.tryFrom(_cap)!;
    // X alone is inside the limit; the cap is not.
    expect(d.crackRatioX, lessThanOrEqualTo(1));
    expect(d.crackRatio, greaterThan(1));
    expect(d.crackOk, isFalse);
  });
}
