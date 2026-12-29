// The transverse rib count of 6-2-2-2, printed pp.6-14 and 6-15, on the span
// the clause names.
//
//   live load 3 kN/m² or less AND a span over 5.00 m  -> one rib at mid-span
//   live load above 3 kN/m², span 4.00 to 7.00 m      -> one rib
//   live load above 3 kN/m², span over 7.00 m         -> three ribs
//   a span below those                                -> the clause asks for none
//
// The 5.00 m condition was missing: every light-load panel got one rib whatever
// its span, which counted steel the page does not ask for. The boundary cases
// are here on purpose - 5.00 m exactly is not "longer than 5.00 m", and 4.00 m
// is the floor the heavy-load branch starts at.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';

void main() {
  test('3 kN/m2 or less, span over 5.00 m: one rib', () {
    expect(transverseRibsFor(liveLoadKnm2: 2, spanM: 6.0).count, 1);
    expect(transverseRibsFor(liveLoadKnm2: 3, spanM: 5.2).count, 1);
  });

  test('3 kN/m2 or less, span 5.00 m exactly: none - not longer than 5.00', () {
    expect(transverseRibsFor(liveLoadKnm2: 3, spanM: 5.0).count, 0);
  });

  test('3 kN/m2 or less, span 4.00 m: none', () {
    expect(transverseRibsFor(liveLoadKnm2: 2, spanM: 4.0).count, 0);
  });

  test('above 3 kN/m2, span 4.00 to 7.00 m: one rib', () {
    expect(transverseRibsFor(liveLoadKnm2: 4, spanM: 4.0).count, 1);
    expect(transverseRibsFor(liveLoadKnm2: 4, spanM: 7.0).count, 1);
  });

  test('above 3 kN/m2, span over 7.00 m: three ribs', () {
    expect(transverseRibsFor(liveLoadKnm2: 4, spanM: 7.5).count, 3);
  });

  test('above 3 kN/m2, span under 4.00 m: the clause does not reach it', () {
    expect(transverseRibsFor(liveLoadKnm2: 4, spanM: 3.5).count, 0);
  });

  test('a panel with no rib asked for is not refused, and counts no steel',
      () {
    final d = ribbedPanelDesign(
      dimensions: const RibbedDimensions(
        kind: RibbedKind.ribbed,
        ribSpacingMm: 500,
        ribWidthMm: 120,
        toppingMm: 60,
        depthMm: 300,
      ),
      shortSpanM: 4.0,
      longSpanM: 9.0,
      wuKnm2: 8,
      liveLoadKnm2: 2,
      flangeComplete: true,
      toppingMm: 60,
      coverMm: 25,
      barMm: 12,
      fcu: 30,
      fy: 420,
      oneWay: true,
      support: RibbedSupportState.continuous,
    );
    expect(d.transverse, isNotNull);
    expect(d.transverse!.count, 0);
    expect(d.transverse!.bottomSteelMm2, 0);
    expect(d.transverse!.topSteelMm2, 0);
    // None is a result, not a refusal.
    expect(d.refused, isFalse);
  });
}
