// A ribbed panel the rib cannot carry is refused, not crashed on.
//
// `flexureAs` returns infinity when the concrete is exhausted before the steel
// yields, and `ribCurtailment` turned that into `(infinity / barArea).ceil()`,
// which throws `Unsupported operation: Infinity or NaN toInt` and takes the app
// with it. A panel that cannot be designed has to say so; a number that does not
// exist must not reach a row, a schedule or a count.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';

RibbedPanelDesign panel({double depth = 140, double span = 4.0}) =>
    ribbedPanelDesign(
      dimensions: RibbedDimensions(
        kind: RibbedKind.ribbed,
        ribSpacingMm: 500,
        ribWidthMm: 120,
        toppingMm: 60,
        depthMm: depth,
      ),
      shortSpanM: span,
      longSpanM: 9.0,
      wuKnm2: 12,
      liveLoadKnm2: 4,
      flangeComplete: true,
      toppingMm: 60,
      coverMm: 25,
      barMm: 12,
      fcu: 30,
      fy: 420,
      oneWay: true,
      support: RibbedSupportState.continuous,
    );

void main() {
  test('a rib that cannot carry its moment refuses the panel, and does not '
      'throw', () {
    late final RibbedPanelDesign d;
    expect(() => d = panel(), returnsNormally);
    expect(d.rib!.overStressed, isTrue);
    expect(d.refused, isTrue);
    expect(d.refusalReason, contains('cannot carry the moment'));
    // Nothing was counted from the infinity: no bar call, no transverse rib.
    expect(d.curtailment, isNull);
    expect(d.transverse, isNull);
  });

  test('ribCurtailment answers null for an area that is not finite', () {
    expect(
      ribCurtailment(
        asRequiredMm2: double.infinity,
        barMm: 12,
        spanMm: 4000,
        wuKnm2: 12,
        ribSpacingM: 0.5,
        ribWidthMm: 120,
        depthMm: 140,
        coverMm: 25,
        fy: 420,
        fcu: 30,
        oneWay: true,
        continuous: true,
      ),
      isNull,
    );
    expect(
      ribCurtailment(
        asRequiredMm2: double.nan,
        barMm: 12,
        spanMm: 4000,
        wuKnm2: 12,
        ribSpacingM: 0.5,
        ribWidthMm: 120,
        depthMm: 140,
        coverMm: 25,
        fy: 420,
        fcu: 30,
        oneWay: true,
        continuous: true,
      ),
      isNull,
    );
  });

  test('a rib that carries its moment is still designed', () {
    final d = panel(depth: 300);
    expect(d.rib!.overStressed, isFalse);
    expect(d.refused, isFalse);
    expect(d.curtailment, isNotNull);
  });
}
