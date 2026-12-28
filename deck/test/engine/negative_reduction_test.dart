// بند ٨، ص.٦-٦ (PDF ١٩٧) من 6-2-1-2-3:
//
//   «... يُسمح بتخفيض العزوم السالبة ... الناتجة من الأحمال الحية فقط إلى نصف
//    قيمتها ... (p > 2g) ... ميلثيا (Monolithically) ...»
//
// The reduction is behind two conditions, and this file is about the one defect
// the clause was filed for: the workbook's 0.75 was applied to every panel, so
// a slab whose live load is not heavy, or which is not cast monolithically,
// was designed with less top steel than the section is asked for.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_negative_reduction.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

void main() {
  test('the clause factor is the sheet 0.75, and the full moment is 1.0', () {
    expect(kSlabNegativeReductionFactor, 0.75);
    expect(
      slabNegativeReduction(liveKnm2: 15, deadKnm2: 6, monolithic: true).factor,
      0.75,
    );
    expect(
      slabNegativeReduction(liveKnm2: 3, deadKnm2: 6.5, monolithic: true).factor,
      1.0,
    );
  });

  test('p > 2g is strict: equal is not heavy', () {
    final SlabNegativeReduction at =
        slabNegativeReduction(liveKnm2: 12, deadKnm2: 6, monolithic: true);
    expect(at.liveIsHeavy, isFalse);
    expect(at.allowed, isFalse);
    final SlabNegativeReduction over =
        slabNegativeReduction(liveKnm2: 12.1, deadKnm2: 6, monolithic: true);
    expect(over.liveIsHeavy, isTrue);
    expect(over.allowed, isTrue);
  });

  test('a heavy live load alone is not enough: the cast must be monolithic', () {
    final SlabNegativeReduction r =
        slabNegativeReduction(liveKnm2: 15, deadKnm2: 6, monolithic: false);
    expect(r.liveIsHeavy, isTrue);
    expect(r.allowed, isFalse);
    expect(r.factor, 1.0);
    expect(r.lineEn, contains('monolithic'));
  });

  test('the line names the condition that decided', () {
    expect(
      slabNegativeReduction(liveKnm2: 3, deadKnm2: 6.5, monolithic: true).lineEn,
      contains('not over twice'),
    );
    expect(
      slabNegativeReduction(liveKnm2: 15, deadKnm2: 6, monolithic: true).lineEn,
      contains('0.75'),
    );
  });

  test('a negative load throws', () {
    expect(
      () => slabNegativeReduction(liveKnm2: -1, deadKnm2: 6, monolithic: true),
      throwsArgumentError,
    );
  });

  test('the design keeps the full support moment where the clause does not allow a reduction', () {
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 12.5,
      wLiveKnm2: 3.0,
      wDeadKnm2: 6.5,
      fcu: 30,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
    )!;
    expect(d.negativeReduction, isNotNull);
    expect(d.negativeReduction!.allowed, isFalse);
    expect(d.mNegShort, greaterThan(0));
    // The wiring, measured rather than assumed: the same panel cast
    // monolithically with a heavy live load takes 0.75 of the same moment.
    TwoWayDesign design({required bool monolithic, required double live}) =>
        designTwoWaySolid(
          shortSpan: 4.0,
          longSpan: 5.0,
          wuKnm2: 1.4 * 1.5 + 1.6 * live,
          wLiveKnm2: live,
          wDeadKnm2: 1.5,
          fcu: 30,
          fy: 400,
          coverMm: 25,
          barMm: 12,
          shortContinuity: 1,
          longContinuity: 1,
          monolithic: monolithic,
        )!;
    // live 4.0 against dead 1.5 is over twice, and still inside table 6-1's
    // 5 kN/m2 limit - the reduction is about the ratio, not about a live load
    // the plate method does not cover.
    final TwoWayDesign heavyCast = design(monolithic: true, live: 4.0);
    final TwoWayDesign heavyNotCast = design(monolithic: false, live: 4.0);
    expect(
      heavyCast.mNegShort / heavyNotCast.mNegShort,
      closeTo(0.75, 1e-9),
    );
  });

  test('the design takes the 0.75 where both conditions hold', () {
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 1.4 * 1.5 + 1.6 * 4.0,
      wLiveKnm2: 4.0,
      wDeadKnm2: 1.5,
      fcu: 30,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
      // Stated, because not stated is not monolithic: the default used to be
      // true, which took a permission nobody granted.
      monolithic: true,
    )!;
    expect(d.negativeReduction!.allowed, isTrue);
    expect(d.negativeReduction!.factor, 0.75);
  });

  test('a cast nobody stated is not monolithic, so the moment stays full', () {
    TwoWayDesign design({bool? monolithic}) => designTwoWaySolid(
          shortSpan: 4.0,
          longSpan: 5.0,
          wuKnm2: 1.4 * 1.5 + 1.6 * 4.0,
          wLiveKnm2: 4.0,
          wDeadKnm2: 1.5,
          fcu: 30,
          fy: 400,
          coverMm: 25,
          barMm: 12,
          shortContinuity: 1,
          longContinuity: 1,
          monolithic: monolithic ?? false,
        )!;

    // The heavy live load alone does not earn the reduction.
    final TwoWayDesign stated = design(monolithic: true);
    final TwoWayDesign notStated = design();
    expect(stated.negativeReduction!.allowed, isTrue);
    expect(notStated.negativeReduction!.allowed, isFalse);
    expect(notStated.negativeReduction!.factor, 1.0);
    expect(notStated.mNegShort, greaterThan(stated.mNegShort));
    // And the mid-span negative of the same clause follows the same decision:
    // no reduction means no mid-span negative either.
    expect(notStated.mMinTop, 0);
    // The clause's own mid-span negative, (g - p/2) s^2 / 24: it is a hogging
    // moment, so the number is negative, and the test compares it with the
    // formula rather than with zero.
    expect(stated.mMinTop, closeTo((1.5 - 4.0 / 2) * 4.0 * 4.0 / 24, 1e-9));
  });
}
