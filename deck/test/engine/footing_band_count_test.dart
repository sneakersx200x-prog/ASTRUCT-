// The band's bar count is measured on the band's width in millimetres.
//
// `bandWidthBMm` is millimetres - the engine sets it as
// `max(sizeB * 1000, column + thickness)` - and `_bandCount` takes its width in
// millimetres. The count was handed `bandWidthBMm * 1000`, a width of millions
// of millimetres. `_bandSpacing` divides by the same width so the per-metre
// steel nearly cancels and the spacing comes out absurd (40,210 mm) rather than
// wrong by a factor; the count then rides on the 25 mm floor and the 5 mm grid,
// and lands one to three bars short of what the strip holds.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';

void main() {
  const FootingsConfig config = FootingsConfig(
qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.44,
      soilDensity: 18,
      concreteDensity: 25,
    );

  FootingResult design(double puKN) => FootingsDesign(config, [
        FootingInput(
          code: 'X',
          type: FootingType.interior,
          puKN: puKN,
          deadKN: null,
          columnBMm: 500,
          columnHMm: 500,
          mxKNm: 0,
          myKNm: 0,
        ),
      ]).results.first;

  test('the band count is the count its own spacing gives on its own width',
      () {
    for (final double puKN in <double>[1500, 2500, 4000, 6000, 9000, 12000]) {
      final FootingResult r = design(puKN);
      final int fromSpacing = (r.bandWidthBMm / r.bandSpacingBMm).floor() + 1;
      expect(
        r.bandBarsB,
        r.barsB < fromSpacing ? r.barsB : fromSpacing,
        reason: 'pu $puKN: the band is ${r.bandWidthBMm} mm wide at '
            '${r.bandSpacingBMm} mm, which holds $fromSpacing bars',
      );
      // And the spacing is a spacing: a strip cannot be laid at 40 metres.
      expect(r.bandSpacingBMm, lessThanOrEqualTo(400));
      expect(r.bandSpacingLMm, lessThanOrEqualTo(400));
      expect(r.bandSpacingBMm, greaterThanOrEqualTo(25));
    }
  });

  test('a heavy footing keeps the bars its band holds', () {
    // The case the defect showed on: a 4.4 m pad carrying 6000 kN. The strip
    // holds 51 bars at its spacing and the whole direction has 51, so the band
    // is the direction - and the old count said 50, leaving the edge rows one
    // bar between them that was never there.
    final FootingResult r = design(6000);
    expect(r.sizeBM, closeTo(4.4, 0.05));
    expect(r.barsB, 51);
    expect(r.bandBarsB, 51);
    expect(r.bandSpacingBMm, lessThanOrEqualTo(400));
  });
}
