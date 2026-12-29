// The two-way ribbed panel: ribs in BOTH directions, each carrying its own
// direction's moment.
//
// 6-2-1-2 p.6-4 makes a rectangular panel two-way when its long side is no more
// than twice its short side. The workbook designs every ribbed panel one way
// whatever the ratio and says nothing; this module takes the ratio, and on a
// two-way bay it designs the second direction from beta of the same table
// (6-2-2-3, tables 6-2-a and 6-2-b) instead of leaving half the panel without a
// rib.
//
// The transverse ribs of 6-2-2-2 belong to the ONE-WAY slab: they stand in for
// the ribs a one-way panel does not have the other way. A two-way panel has
// those ribs, so it is asked for none.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';

RibbedPanelDesign panel({
  double shortSpan = 4.0,
  double longSpan = 5.0,
  double live = 4,
  bool oneWay = false,
}) =>
    ribbedPanelDesign(
      dimensions: const RibbedDimensions(
        kind: RibbedKind.ribbed,
        ribSpacingMm: 500,
        ribWidthMm: 120,
        toppingMm: 60,
        depthMm: 300,
      ),
      shortSpanM: shortSpan,
      longSpanM: longSpan,
      wuKnm2: 12,
      liveLoadKnm2: live,
      flangeComplete: true,
      toppingMm: 60,
      coverMm: 25,
      barMm: 12,
      fcu: 30,
      fy: 420,
      oneWay: oneWay,
      support: RibbedSupportState.continuous,
    );

RibbedPanel asPanel(RibbedPanelDesign d) => RibbedPanel(
      id: 'S1',
      i: 0,
      j: 0,
      inputs: const RibbedInputs(
        kind: RibbedKind.ribbed,
        spacingMm: 500,
        ribWidthMm: 120,
        toppingMm: 60,
        depthMm: 300,
        shortSpanM: 4.0,
        longSpanM: 5.0,
        wuKnm2: 12,
        liveKnm2: 4,
        coverMm: 25,
        barMm: 12,
        fcu: 30,
        fy: 420,
        toppingBarMm: 10,
      ),
      design: d,
    );

void main() {
  test('a two-way bay gets a rib in the long direction, from beta', () {
    final d = panel();
    expect(d.oneWay, isFalse);
    expect(d.twoWayByRatio, isTrue);
    expect(d.longRib, isNotNull);
    expect(d.refused, isFalse);
    // The long direction carries less: beta on the long span, alpha on the
    // short one, and at this ratio beta is the smaller coefficient.
    expect(d.longRib!.asRequiredMm2, lessThan(d.rib!.asRequiredMm2));
    expect(
        d.caveats.any((String c) => c.contains('ribs in both directions')),
        isTrue);
  });

  test('a one-way bay gets no long rib and keeps its transverse rib', () {
    final d = panel(shortSpan: 4.0, longSpan: 9.0, oneWay: true);
    expect(d.oneWay, isTrue);
    expect(d.longRib, isNull);
    expect(d.transverse!.count, greaterThan(0));
    expect(d.refused, isFalse);
  });

  test('a two-way panel is asked for no transverse rib', () {
    final d = panel();
    expect(d.transverse, isNotNull);
    expect(d.transverse!.count, 0);
    expect(d.transverse!.bottomSteelMm2, 0);
    expect(d.transverse!.caveat, contains('ONE-WAY'));
  });

  test('a two-way bay above 5 kN/m2 with a complete flange is refused by '
      '6-2-2-3, not designed one way', () {
    final d = panel(live: 6);
    expect(d.branch, isNotNull);
    expect(d.branch!.hasTable, isFalse);
    expect(d.refused, isTrue);
    expect(d.refusalReason, contains('6-2-2-3'));
  });

  test('a ratio of exactly 2.00 is still two-way, on a printed row', () {
    final d = panel(shortSpan: 4.0, longSpan: 8.0);
    expect(d.oneWay, isFalse);
    expect(d.twoWayByRatio, isTrue);
    expect(d.refused, isFalse);
    expect(d.moments!.interpolated, isFalse,
        reason: 'r = 2.00 is a printed row, not a value between two');
    expect(d.moments!.alpha, 0.849);
  });

  test('a panel above the tables\' range, handed in as two-way, is refused '
      'with the range named - not quietly designed one way', () {
    final d = panel(shortSpan: 4.0, longSpan: 8.5);
    expect(d.refused, isTrue);
    expect(d.refusalReason, contains('1.00 to 2.00'));
    expect(d.longRib, isNull);
    expect(d.rib, isNull,
        reason: 'no short-way rib either: the panel is not designed at all');
  });
}
