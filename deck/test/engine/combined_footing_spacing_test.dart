// The bar spacing measures the cover to the face of the bar, not to its centre.
//
// The formula divided the clear width between the cover lines by the number of
// gaps, so the first and last centres sat on the cover line and half a bar
// stood outside the cover at each end - 8 mm on a 16 mm bar - and the two ends
// were not symmetrical. The drawing and the schedule already used the right
// measure; the engine handed back the wrong one, and anyone reading
// `barSpacingMm` took it.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/input/project/combined_footing_input.dart';

void main() {
  const CombinedFootingInput input = CombinedFootingInput(
    dead1Kn: null,
    dead2Kn: null,
    qAllKnm2: 250,
    fcu: 30,
    fy: 400,
    // E_soil is measured or the design refuses; the app no longer supplies it.
    eSoilKnm2: 20000,
    widthMm: 2000,
    coverMm: 75,
    bottomBarMm: 16,
    topBarMm: 16,
  );

  test('the outer bars stand on the cover, on both sides', () {
    final CombinedFootingDesign d = CombinedFootingDesign.tryFrom(input)!;
    final int bars = d.barsLongitudinal;
    expect(bars, greaterThan(1));

    // The centres run from cover + half a bar to the mirror of it.
    final double firstCentre = input.coverMm + input.bottomBarMm / 2;
    final double lastCentre =
        input.widthMm - input.coverMm - input.bottomBarMm / 2;
    expect(
        d.barSpacingMm * (bars - 1), closeTo(lastCentre - firstCentre, 1e-9));

    // And what a reader measures: the face of the first bar to the face of the
    // concrete, and the same at the other end.
    final double firstFace = firstCentre - input.bottomBarMm / 2;
    final double lastFace = lastCentre + input.bottomBarMm / 2;
    expect(firstFace, closeTo(input.coverMm, 1e-9));
    expect(input.widthMm - lastFace, closeTo(input.coverMm, 1e-9));
    // Not the old measure: the centres were on the cover line.
    expect(d.barSpacingMm,
        isNot(closeTo((input.widthMm - 2 * input.coverMm) / (bars - 1), 1e-9)));
  });

  test('the top mesh is measured the same way', () {
    final CombinedFootingDesign d = CombinedFootingDesign.tryFrom(input)!;
    final int bars = d.barsTop;
    expect(bars, greaterThan(1));
    final double firstCentre = input.coverMm + input.topBarMm / 2;
    final double lastCentre =
        input.widthMm - input.coverMm - input.topBarMm / 2;
    expect(
      d.barSpacingTopMm * (bars - 1),
      closeTo(lastCentre - firstCentre, 1e-9),
    );
  });
}
