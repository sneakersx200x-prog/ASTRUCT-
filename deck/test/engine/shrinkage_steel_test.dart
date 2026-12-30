// The shrinkage and temperature steel, held to the clause's own numbers.
//
// The ratios are computed here by hand from the clause, not read back off the
// engine: 6-7-4-3 gives 0.15 % at f_cu <= 30 and 0.18 % at f_cu >= 40 with a
// straight line between, 0.25 % for mild steel whatever the grade, and never
// fewer than five 10 mm bars a metre each way.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/shrinkage/shrinkage_steel.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  tearDown(clearLanguageOverride);

  test('the ratio is the clause\'s, at the ends and between them', () {
    expect(shrinkageRatio(fcu: 30), closeTo(0.0015, 1e-12));
    expect(shrinkageRatio(fcu: 25), closeTo(0.0015, 1e-12));
    expect(shrinkageRatio(fcu: 40), closeTo(0.0018, 1e-12));
    expect(shrinkageRatio(fcu: 50), closeTo(0.0018, 1e-12));
    // Halfway between 30 and 40 is halfway between the two ratios: 0.165 %.
    expect(shrinkageRatio(fcu: 35), closeTo(0.00165, 1e-12));
    // Mild steel is a row of the table, not a grade: 0.25 % at any f_cu.
    expect(shrinkageRatio(fcu: 30, mildSteel: true), closeTo(0.0025, 1e-12));
    expect(shrinkageRatio(fcu: 45, mildSteel: true), closeTo(0.0025, 1e-12));
  });

  test('the floor of five 10 mm bars a metre governs a thin slab', () {
    // 0.15 % of a 140 mm section is 210 mm2 a metre; five 10 mm bars are 392.7,
    // so the floor governs and the row is held to 392.7 and not to 210.
    final Check c = slabShrinkageCheck(
      elementId: 'S1',
      // The floor is 6-7-4-3's, so the row that applies it is that clause's.
      which: SlabShrinkage.onGround,
      fcu: 30,
      thicknessMm: 140,
      placed: PlacedSteel.area(250),
      fy: 420,
    );
    expect(c.limit, closeTo(kFiveBars10PerMetreMm2, 1e-9));
    expect(c.value, 250);
    // 250 against 392.7 is under the floor, and the row says so.
    expect(c.verdict, CheckVerdict.fail);
  });

  test('a thick slab is held to Eq [6-61-b], and 800 mm2 no longer passes', () {
    // Three limbs, and the row takes the greatest: 0.18 % of 400 mm is 720 mm2
    // a metre, the floor of five 10 mm bars is 392.7, and 6-7-4-4 - read on
    // p.6-76 - asks 0.3 f_ctr/f_y = 0.3 x 0.6 sqrt(40) / 420 = 0.271 % of the
    // same section, 1084 mm2. It governs.
    //
    // This test used to expect 720 and pass on 800 mm2: the row was the grade
    // ratio and the floor, and 6-7-4-4's own floor was not in it.
    final Check c = slabShrinkageCheck(
      elementId: 'S2',
      which: SlabShrinkage.onGround,
      fcu: 40,
      thicknessMm: 400,
      placed: PlacedSteel.area(800),
      fy: 420,
    );
    expect(c.limit, closeTo(0.3 * 0.6 * math.sqrt(40) / 420 * 400000, 1e-6));
    expect(c.verdict, CheckVerdict.fail);

    // And a slab that places more than the clause asks passes on the same row.
    // 1200 and not 1100: the row calls anything within 5 per cent of its limit
    // a review rather than a pass, which is the shared rule and not this
    // clause's.
    final Check ok = slabShrinkageCheck(
      elementId: 'S2',
      which: SlabShrinkage.onGround,
      fcu: 40,
      thicknessMm: 400,
      placed: PlacedSteel.area(1200),
      fy: 420,
    );
    expect(ok.verdict, CheckVerdict.pass);
  });

  test('a footing is held to 0.10 per cent, a different clause', () {
    // 0.10 % of 600 mm is 600 mm2 a metre.
    final Check c = footingShrinkageCheck(
      elementId: 'F1',
      providedMm2PerMetre: 640,
      thicknessMm: 600,
    );
    expect(c.limit, closeTo(600, 1e-9));
    expect(c.verdict, CheckVerdict.pass);
    expect(c.source.reference, contains('6-7-1'));
  });

  test('the diameter is not chosen: it falls out of the area and the spacing',
      () {
    // 210 mm2 a metre at a 200 mm ceiling: an 8 mm bar every 200 mm gives
    // 251 mm2, which is the smallest standard bar that meets it.
    final b = shrinkageBarFor(requiredMm2PerMetre: 210);
    expect(b, isNotNull);
    expect(b!.diaMm, 8);
    expect(b.spacingMm, 200);
    expect(b.areaMm2, closeTo(251.3, 0.2));
    // 400 mm2 a metre needs a 10 mm bar at 200 (392.7 is short, 12 mm is not
    // needed): the next bar up is chosen because the smaller one falls short.
    final b2 = shrinkageBarFor(requiredMm2PerMetre: 400);
    expect(b2!.diaMm, 12);
    // Nothing standard meets 2000 mm2 a metre at 200 mm.
    expect(shrinkageBarFor(requiredMm2PerMetre: 2000), isNull);
  });

  test('a suspended slab takes the greater of 0.6/f_y and the ratio, and '
      'borrows no floor', () {
    // 6-2-1-2-6 p.6-6, read off the printed page. At 140 mm and f_y 420:
    // 0.6/420 x 140000 = 200.0 mm2 a metre, and 0.15 % x 140000 = 210, so the
    // ratio governs. The five-bars floor is 6-7-4-3's and is not applied: 210
    // is the requirement, not 392.7.
    final Check c = slabShrinkageCheck(
      elementId: 'S1',
      which: SlabShrinkage.suspended,
      fcu: 30,
      thicknessMm: 140,
      placed: PlacedSteel.area(250),
      fy: 420,
    );
    expect(c.limit, closeTo(210, 1e-9));
    expect(c.verdict, CheckVerdict.pass);
    // The 0.6/f_y limb governs when the grade is low: at f_y 280 the same
    // section asks 0.6/280 x 140000 = 300 mm2.
    final Check low = slabShrinkageCheck(
      elementId: 'S1',
      which: SlabShrinkage.suspended,
      fcu: 30,
      thicknessMm: 140,
      placed: PlacedSteel.area(250),
      fy: 280,
    );
    expect(low.limit, closeTo(300, 1e-9));
    expect(low.verdict, CheckVerdict.fail);
  });

  test('a clause whose steel grade is not held is not judged', () {
    final Check c = slabShrinkageCheck(
      elementId: 'S1',
      which: SlabShrinkage.suspended,
      fcu: 30,
      thicknessMm: 140,
      placed: PlacedSteel.area(250),
      fy: null,
    );
    expect(c.verdict, CheckVerdict.notComputed);
    expect(c.noteEn, contains('steel grade'));
  });

  test('a requirement with nothing placed against it still prints the '
      'requirement', () {
    // The slab's design places its moment steel and computes no shrinkage mesh.
    // The row says NOT COMPUTED - and carries the area the clause asks for, so
    // the reader sees 210 and not two dashes. Two dashes hide the one number he
    // came for, and this gap is the app's, not his.
    final Check c = slabShrinkageCheck(
      elementId: 'S1',
      which: SlabShrinkage.suspended,
      fcu: 30,
      fy: 420,
      thicknessMm: 140,
      placed: const PlacedSteel.none(kNoExtentNote),
    );
    expect(c.verdict, CheckVerdict.notComputed);
    expect(c.value, isNull);
    expect(c.limit, closeTo(210, 1e-9));
    // The reason is the caller's, and it is on the row: a bare `null` printed
    // the same sentence whether the design placed nothing or the caller forgot
    // the area, and the second is a defect no reader would ever see.
    expect(c.noteEn, contains('starts'));
    expect(c.noteEn, contains('and ends'));
  });

  test('an unplaced area cannot be passed as a bare null: the reason is '
      'required by the type', () {
    const PlacedSteel none = PlacedSteel.none(kNoExtentNote);
    const PlacedSteel placed = PlacedSteel.area(210);
    expect(none.isPlaced, isFalse);
    expect(none.whyKey, kNoExtentNote);
    expect(placed.isPlaced, isTrue);
    expect(placed.whyKey, isNull);
  });

  test('no number is a row that says so, never a pass', () {
    final Check c = slabShrinkageCheck(
      elementId: 'S3',
      which: SlabShrinkage.suspended,
      fcu: null,
      thicknessMm: 140,
      placed: PlacedSteel.area(400),
      fy: 420,
    );
    expect(c.verdict, CheckVerdict.notComputed);
    expect(c.value, isNull);
  });

  test('an element the clause does not reach says so, with the reason', () {
    final Check c = shrinkageNotApplicable(
      elementId: 'B1',
      why: '6-7-4-3 is the slab cast on the ground, and a beam is not one',
    );
    expect(c.verdict, CheckVerdict.notApplicable);
    expect(c.noteEn, isNotEmpty);
  });
}
