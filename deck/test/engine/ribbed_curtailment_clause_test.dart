// Where the rib's bottom bars may stop: cl 4-2-5-4 item أ.
//
// The clause is on printed p.4-54 and its figure (25-4) is on p.4-55, both read
// at 600 dpi on 30 December. What it asks of a bar that stops:
//
//   * it extends past the section it is no longer required at by (l_d + 0.30d);
//     the 0.30d is the shift of the moment curve, "مقاسة من توزيع العزوم قبل
//     الترحيل" in the clause's own sentence;
//   * and the tail - from the bar's end back to that section - is not less than
//     (0.7d or 10 phi) or L/20 on the figure, d or (10 phi + 0.3d) in the
//     sentence. Every form the page prints is a minimum, so the largest governs.
//
// The function was computing `x + l_d`: the shift was not there at all, so on a
// 250 mm effective depth the bars stopped 75 mm before the clause puts them, on
// every ribbed panel the app details.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';

/// One rib: 300 mm deep, 40 mm cover, a 20 mm bottom bar, so the effective
/// depth is 300 - 40 - 20/2 = 250 mm exactly.
RibCurtailment _rib({
  double spanMm = 6000,
  double wuKnm2 = 30,
  double depthMm = 300,
  double coverMm = 40,
  double barMm = 20,
  double asRequiredMm2 = 1200, // four 20 mm bars: two run on, two stop
}) =>
    ribCurtailment(
      asRequiredMm2: asRequiredMm2,
      barMm: barMm,
      spanMm: spanMm,
      wuKnm2: wuKnm2,
      ribSpacingM: 0.5,
      ribWidthMm: 120,
      depthMm: depthMm,
      coverMm: coverMm,
      fy: 420,
      fcu: 30,
      oneWay: true,
      continuous: false,
    )!;

void main() {
  test('the bars stop l_d + 0.3d past the section they are not needed at', () {
    final RibCurtailment r = _rib();
    // The case is the case: there is a point where the two bars that run on
    // stop being enough, and bars are left to stop before it.
    expect(r.noLongerRequiredFromFaceMm, isNotNull);
    expect(r.cutOffFromFaceMm, isNotNull);
    expect(r.barsRequired, 4);
    expect(r.barsToSupport, 2);
    final double extension = r.cutOffFromFaceMm! - r.noLongerRequiredFromFaceMm!;
    // l_d + 0.30 d, at d = 250.
    expect(extension, closeTo(r.developmentMm + 0.3 * 250, 1e-9));
    // The number the report is about: the shift alone, exactly.
    expect(extension - r.developmentMm, closeTo(75, 1e-9));
    // And it is not what the function used to do: l_d and nothing else.
    expect(extension, isNot(closeTo(r.developmentMm, 1e-9)));
  });

  test('the tail floor is live: L/20 governs on a long span', () {
    // A 30 m span makes L/20 = 1500 mm, which is past l_d + 0.3d here, so the
    // floor is what decides the cut. A floor that is written and never reached
    // is a floor nobody can tell was read.
    final RibCurtailment r = _rib(spanMm: 30000);
    final double extension = r.cutOffFromFaceMm! - r.noLongerRequiredFromFaceMm!;
    expect(extension, closeTo(30000 / 20, 1e-9));
    expect(extension, greaterThan(r.developmentMm + 0.3 * 250));
  });

  test('the shift follows the effective depth, not the overall depth', () {
    // 400 mm deep, 40 cover, 20 bar: d = 350, so the shift is 105 mm.
    final RibCurtailment r = _rib(depthMm: 400, wuKnm2: 45);
    final double extension = r.cutOffFromFaceMm! - r.noLongerRequiredFromFaceMm!;
    expect(extension - r.developmentMm, closeTo(0.3 * 350, 1e-9));
    expect(extension - r.developmentMm, isNot(closeTo(0.3 * 400, 1e-9)));
  });
}
