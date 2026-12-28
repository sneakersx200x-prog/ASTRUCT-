// بند ٣ needs the span the panel runs into, and the plan has it.
//
// The engine passed `spansWithinTolerance: null` and `barsFollowMomentCurve:
// true`, so the clause could never apply: the row read "not permitted - the
// adjacent spans are not known to this engine" on a building whose spans are
// known to the model, and half the main steel was never curtailed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_curtailment.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

void main() {
  TwoWayDesign design({double? adjacent}) => designTwoWaySolid(
        shortSpan: 5.0,
        longSpan: 6.0,
        wuKnm2: 12.5,
        wDeadKnm2: 8.5,
        wLiveKnm2: 2.0,
        fcu: 25,
        fy: 420,
        coverMm: 20,
        barMm: 10,
        shortContinuity: 2,
        longContinuity: 2,
        thicknessOverrideMm: 140,
        adjacentSpanMm: adjacent,
      )!;

  test('a 5 m span beside a 5 m span is within the clause tolerance', () {
    expect(
      slabSpansWithinCurtailmentTolerance(spanMm: 5000, adjacentSpanMm: 5000),
      isTrue,
    );
    expect(
      slabSpansWithinCurtailmentTolerance(spanMm: 5000, adjacentSpanMm: 6500),
      isFalse,
      reason: '1500 is 23 % of the larger span, over the 20 % the clause allows',
    );
  });

  test('with the neighbour known the clause is permitted, and the bars are not on the curve',
      () {
    final TwoWayDesign d = design(adjacent: 5000);
    expect(d.curtailment!.spansWithinTolerance, isTrue);
    expect(d.curtailment!.barsFollowMomentCurve, isFalse,
        reason: 'one diameter at one spacing does not follow the moment curve');
    expect(d.curtailment!.permitted, isTrue);
    // A fifth of the clear span, and a quarter of the larger span into the next.
    expect(d.curtailment!.cutPointMm, 1000);
    expect(d.curtailment!.extensionMm, 1500);
  });

  test('a panel with no neighbour is not computed, and says which input is missing',
      () {
    final TwoWayDesign d = design();
    expect(d.curtailment!.spansWithinTolerance, isNull);
    expect(d.curtailment!.permitted, isFalse);
    expect(d.curtailment!.lineEn, contains('adjacent spans are not known'));
  });

  test('the model hands the panel its neighbour span, and null at one bay', () {
    expect(adjacentSpanMm(spans: const <double>[5, 5], index: 0), 5000);
    expect(adjacentSpanMm(spans: const <double>[5, 6], index: 1), 5000);
    expect(adjacentSpanMm(spans: const <double>[5], index: 0), isNull);
  });
}
