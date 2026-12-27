// Every number the bill prints for a tie is reproducible from the tie's own
// fields. A row a reader cannot re-add is a row he has to trust, and a row he
// has to trust is one nobody has checked.
//
// A 450 x 450 column tie, 8 mm, 25 mm cover, one inner tie per set, 64 sets:
//
//   net    = 450 - 2 x 25 = 400 mm each way
//   cut    = 2 x (400 + 400) + 2 x hook
//   outer  = 64 x cut / 1000 x 8^2/162.2
//   inner  = outer x 0.6 x 1        (the sheet's allowance, not a length)
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/engine/input/tools/stirrup_detail.dart';

void main() {
  final tie = StirrupDetail.of(
    bMm: 450,
    hMm: 450,
    coverMm: 25,
    diaMm: 8,
    barDiaMm: 16,
    spacingMidMm: 200,
    spacingEndMm: 100,
    count: 64,
    innerTieCount: 1,
  );

  test('the outer ties are their own count, cut length and bar weight', () {
    expect(tie.widthNetMm, closeTo(400, 1e-9));
    expect(tie.depthNetMm, closeTo(400, 1e-9));
    final byHand = tie.count * tie.cutLengthM * barKgPerM(tie.diaMm);
    expect(tie.outerKg, closeTo(byHand, 1e-9));
    // 64 x 1.760 x 0.3946 = 44.445 kg
    expect(tie.outerKg, closeTo(44.445, 0.002));
  });

  test('the inner ties are the sheet allowance on the outer, and say so', () {
    // Not a length: the sheet counts each inner tie as 0.6 of an outer one.
    // The field that says so is public, so the number can be re-added.
    expect(innerTieWeightFactor, 0.6);
    expect(
      tie.innerKg,
      closeTo(tie.outerKg * innerTieWeightFactor * tie.innerTieCount, 1e-9),
    );
    expect(tie.totalKg, closeTo(tie.outerKg + tie.innerKg, 1e-9));
  });

  test('the hook is a length a reader can see, not a hidden allowance', () {
    expect(tie.cutLengthMm, closeTo(2 * (400 + 400) + 2 * tie.hook.returnMm, 1e-6));
  });
}
