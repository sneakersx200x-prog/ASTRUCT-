// The topping's perpendicular steel against the quarter of the main steel.
//
// 6-2-2-2 p.6-14 sends the perpendicular distribution steel to «القيم المغطاة في
// البند (٦-٢-١-٣-١)». 6-2-1-3-1 p.6-7 carries no values: three items on the
// r <= 2 classification, on elastic analysis, and on scope. The only printed
// numbers for the secondary direction are 6-2-1-3-4-أ p.6-9 - a quarter of the
// main steel, at least five bars a metre, spacing not over 200 mm - so those are
// the floor applied here, and the row says which pages it came from.
//
// Without the floor the topping was held only to its own moment and to the
// minimum of 6-2-1-2-3, which at wu 16 kN/m2 is 90 mm2/m against a quarter of
// the rib steel of 111.5: 21.5 mm2/m short, and 88.3 short at wu 24.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';

RibbedPanelDesign panel(double wu) => ribbedPanelDesign(
      dimensions: const RibbedDimensions(
        kind: RibbedKind.ribbed,
        ribSpacingMm: 500,
        ribWidthMm: 120,
        toppingMm: 60,
        depthMm: 300,
      ),
      shortSpanM: 4.0,
      longSpanM: 9.0,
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
  test('the floor is a quarter of the rib steel per metre', () {
    final d = panel(16);
    final ribPerM = d.rib!.asRequiredMm2 * 1000 / 500;
    expect(d.topping!.secondaryFloorMm2PerM, closeTo(ribPerM / 4, 1e-6));
    // 222.9 mm2 per rib at a 500 mm pitch: 445.8 per metre, 111.5 a quarter.
    expect(d.topping!.secondaryFloorMm2PerM, closeTo(111.46, 0.05));
    expect(d.topping!.asMinMm2PerM, closeTo(90, 1e-6));
    expect(d.topping!.governedBySecondaryFloor, isTrue);
    expect(d.topping!.asRequiredMm2PerM,
        closeTo(d.topping!.secondaryFloorMm2PerM, 1e-6));
  });

  test('at a light load the minimum still governs, and the floor does not', () {
    final d = panel(12);
    expect(d.topping!.secondaryFloorMm2PerM, closeTo(81.3, 0.05));
    expect(d.topping!.asMinMm2PerM, closeTo(90, 1e-6));
    expect(d.topping!.governedBySecondaryFloor, isFalse);
    expect(d.topping!.asRequiredMm2PerM, closeTo(90, 1e-6));
  });

  test('the row names both pages it came from', () {
    final d = panel(16);
    expect(d.topping!.basis, contains('6-2-2-2'));
    expect(d.topping!.basis, contains('6-2-1-3-1'));
    expect(d.topping!.basis, contains('6-2-1-3-4'));
    expect(d.topping!.basis, contains('6-2-1-3-1 p.6-7 carries no values'));
  });

  test('a panel with no rib steel claims no floor', () {
    final t = toppingSteelFor(
      clearBetweenRibsM: 0.38,
      toppingMm: 60,
      coverMm: 25,
      barMm: 6,
      wuKnm2: 12,
      fcu: 30,
      fy: 420,
      momentCase: SlabMomentCase.simplySupported,
    );
    expect(t!.secondaryFloorMm2PerM, 0);
  });
}
