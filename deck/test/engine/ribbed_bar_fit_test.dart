// The bars have to get into the rib.
//
// A rib is not a beam: it has no links, its bars sit between two faces with the
// cover on each, and they are laid in one row. A count that does not fit the
// width is a rib nobody can build, so it is refused by name and the refusal
// says how wide the rib has to be - not printed as a number beside a section
// that cannot hold it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';

RibbedPanelDesign panel({
  double shortSpan = 4.75,
  double longSpan = 5.75,
  double ribWidth = 120,
  double wu = 26.7,
}) =>
    ribbedPanelDesign(
      dimensions: RibbedDimensions(
        kind: RibbedKind.ribbed,
        ribSpacingMm: 500,
        ribWidthMm: ribWidth,
        toppingMm: 60,
        depthMm: 300,
      ),
      shortSpanM: shortSpan,
      longSpanM: longSpan,
      wuKnm2: wu,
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
  test('three bars do not fit a 120 mm rib, and the fit says so', () {
    final RibBarFit fit = ribBarFitFor(
      areaMm2: 339,
      widthMm: 120,
      coverMm: 25,
      barMm: 12,
    );
    expect(fit.barsRequired, 3);
    expect(fit.barsPerLayer, 2);
    expect(fit.fits, isFalse);
    expect(fit.usableMm, 70);
    expect(fit.gapMm, 25, reason: 'the code gap, 7-3-3-1 item ب');
    expect(fit.widthRequiredMm, 136,
        reason: '3 x 12 + 2 x 25 + 2 x 25');
  });

  test('two bars fit a 120 mm rib', () {
    final RibBarFit fit = ribBarFitFor(
      areaMm2: 226,
      widthMm: 120,
      coverMm: 25,
      barMm: 12,
    );
    expect(fit.barsRequired, 2);
    expect(fit.fits, isTrue);
  });

  test('a 160 mm rib takes the three', () {
    final RibBarFit fit = ribBarFitFor(
      areaMm2: 339,
      widthMm: 160,
      coverMm: 25,
      barMm: 12,
    );
    expect(fit.barsRequired, 3);
    expect(fit.barsPerLayer, 3);
    expect(fit.fits, isTrue);
  });

  test('a rib that cannot hold its bars is refused, and the refusal names the '
      'width it needs', () {
    final d = panel(wu: 12);
    expect(d.rib, isNotNull);
    expect(d.ribFit, isNotNull);
    expect(d.ribFit!.fits, isFalse);
    expect(d.refused, isTrue);
    expect(d.refusalReason, contains('136 mm wide'));
    expect(d.refusalReason, contains('120 mm rib'));
    expect(d.refusalReason, contains('2 fit across'));
    // And the same panel at 160 mm is designed.
    final wide = panel(wu: 12, ribWidth: 160);
    expect(wide.refused, isFalse);
    expect(wide.ribFit!.fits, isTrue);
  });

  test('a 25 mm aggregate asks 37.5 mm, and the rib that passed at 25 mm '
      'fails at the mix the code was written for', () {
    final RibBarFit loose = ribBarFitFor(
      areaMm2: 339,
      widthMm: 120,
      coverMm: 25,
      barMm: 12,
    );
    final RibBarFit mix = ribBarFitFor(
      areaMm2: 339,
      widthMm: 120,
      coverMm: 25,
      barMm: 12,
      aggregateMm: 25,
    );
    expect(loose.gapMm, 25);
    expect(loose.aggregateMm, 0, reason: 'no aggregate entered');
    expect(mix.gapMm, 37.5, reason: '1.5 x 25');
    expect(mix.aggregateMm, 25);
    expect(mix.fits, isFalse);
    expect(mix.widthRequiredMm, 161,
        reason: '3 x 12 + 2 x 37.5 + 2 x 25');
    expect(mix.barsPerLayer, loose.barsPerLayer,
        reason: 'two bars still fit; the third was never going to');
  });

  test('a panel with no aggregate entered says which gap it was checked '
      'against', () {
    final d = panel(wu: 12);
    expect(d.ribFit!.aggregateMm, 0);
    expect(
        d.caveats.any((String c) =>
            c.contains('aggregate is not entered') && c.contains('37.5')),
        isTrue,
        reason: 'the sheet says the gap is an assumption: ${d.caveats}');
    // With the mix entered the assumption is gone.
    final RibbedPanelDesign withMix = ribbedPanelDesign(
      dimensions: d.dimensions,
      shortSpanM: 4.75,
      longSpanM: 5.75,
      wuKnm2: 12,
      liveLoadKnm2: 4,
      flangeComplete: true,
      toppingMm: 60,
      coverMm: 25,
      barMm: 12,
      fcu: 30,
      fy: 420,
      oneWay: true,
      aggregateMm: 20,
      support: RibbedSupportState.continuous,
    );
    expect(withMix.ribFit!.aggregateMm, 20);
    expect(
        withMix.caveats.any((String c) => c.contains('aggregate is not entered')),
        isFalse);
  });

  test('the fit is read on the bar the engineer typed, not on a guessed one', () {
    // A 16 mm bar of the same area takes more width: 3 x 16 + 2 x 25 + 2 x 25.
    final RibBarFit fit = ribBarFitFor(
      areaMm2: 339,
      widthMm: 120,
      coverMm: 25,
      barMm: 16,
    );
    expect(fit.barsRequired, 2, reason: '339 mm2 of phi 16 is two bars');
    expect(fit.gapMm, 25);
  });
}
