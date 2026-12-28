// بند ٣، ص.٦-٧ (PDF ١٩٨) من 6-2-1-2-3 «التسليح»:
//
//   «... يمكن أن يكمش نصف التسليح الرئيسي عند خمس البحر الخالص من وجه الركائز
//    التي تستمر فوقها البلاطة ويتمتد في البحر المجاور إلى مسافة تساوي ربع أكبر
//    البحر إذا لم تكن الأسياخ قد رتبت تبعاً لمنحنى عزوم الانحناء.»
//
// A permission behind three conditions, and the third is the one that gets
// dropped: the bars must NOT be arranged on the moment curve. The app arranges
// them on the curve, so the permission does not arise and every bar runs its
// full length. These tests hold the three conditions apart from each other,
// because a rule that reads as "cut at a fifth" without them is a rule that
// removes steel nobody asked it to remove.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_curtailment.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

SlabCurtailmentRule _rule({
  bool? spans = true,
  bool ordinary = true,
  bool onCurve = false,
}) => slabCurtailmentRule(
  clearSpanMm: 5000,
  largerSpanMm: 6000,
  spansWithinTolerance: spans,
  ordinaryLoading: ordinary,
  barsFollowMomentCurve: onCurve,
);

void main() {
  test('the two lengths are a fifth of the clear span and a quarter of the larger', () {
    final SlabCurtailmentRule r = _rule();
    expect(r.cutPointMm, closeTo(1000, 1e-9));
    expect(r.extensionMm, closeTo(1500, 1e-9));
    expect(kSlabCurtailmentShare, 0.5);
  });

  test('all three conditions met permits the cut', () {
    expect(_rule().permitted, isTrue);
    expect(_rule().lineEn, contains('permitted'));
  });

  test('bars on the moment curve take the permission away', () {
    final SlabCurtailmentRule r = _rule(onCurve: true);
    expect(r.permitted, isFalse);
    expect(r.lineEn, contains('moment curve'));
    // The lengths are still the clause's, so a report can say what it would
    // have allowed. They are not applied.
    expect(r.cutPointMm, closeTo(1000, 1e-9));
  });

  test('spans further apart than 20 percent take it away', () {
    expect(_rule(spans: false).permitted, isFalse);
    expect(_rule(spans: false).lineEn, contains('20'));
  });

  test('loading that is not ordinary takes it away', () {
    expect(_rule(ordinary: false).permitted, isFalse);
    expect(_rule(ordinary: false).lineEn, contains('ordinary'));
  });

  test('unknown spans are not a pass, and the line says which fact is missing', () {
    final SlabCurtailmentRule r = _rule(spans: null);
    expect(r.permitted, isFalse);
    expect(r.lineEn, contains('not known'));
  });

  test('the 20 percent boundary is inclusive, and a hair over is out', () {
    expect(
      slabSpansWithinCurtailmentTolerance(spanMm: 5000, adjacentSpanMm: 6250),
      isTrue,
    );
    expect(
      slabSpansWithinCurtailmentTolerance(spanMm: 5000, adjacentSpanMm: 6251),
      isFalse,
    );
  });

  test('a non-positive span throws', () {
    expect(
      () => slabCurtailmentRule(
        clearSpanMm: 0,
        largerSpanMm: 6000,
        spansWithinTolerance: true,
        ordinaryLoading: true,
        barsFollowMomentCurve: false,
      ),
      throwsArgumentError,
    );
  });

  test('the design carries the rule, and it decides on the spans it was given', () {
    // This test used to assert `permitted == false` and `barsFollowMomentCurve
    // == true` - it was guarding the reading that made بند ٣ unreachable. The
    // bars this app schedules are one diameter at one spacing, so they do not
    // follow the moment curve, and with the neighbour span known the clause
    // applies.
    TwoWayDesign design({double? adjacent}) => designTwoWaySolid(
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
          adjacentSpanMm: adjacent,
        )!;

    final TwoWayDesign withNeighbour = design(adjacent: 4000);
    expect(withNeighbour.curtailment, isNotNull);
    expect(withNeighbour.curtailment!.barsFollowMomentCurve, isFalse);
    expect(withNeighbour.curtailment!.permitted, isTrue);
    expect(withNeighbour.curtailment!.cutPointMm, closeTo(800, 1e-9));

    // No neighbour stated: the row is not computed, and says which input it
    // needs rather than refusing on a general sentence.
    final TwoWayDesign alone = design();
    expect(alone.curtailment!.permitted, isFalse);
    expect(alone.curtailment!.spansWithinTolerance, isNull);
    expect(alone.curtailment!.lineEn, contains('adjacent spans are not known'));
  });
}
