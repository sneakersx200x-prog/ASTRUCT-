// One slab against the workbook, cell by cell.
//
// The panel is `البلاطات Slabs` row 24: 5 x 6 m, ratio 1.2, case 4, both
// continuity codes 1, wu 12.853 kN/m2, fy 400, fcu 25, cover 20 mm, 10 mm bar,
// 140 mm thick. Every sheet number below is the cell the old app's parity test
// recorded, and the cell is named beside it.
//
// The bill printed 14.1 kg/m2 for this panel where the sheet prints 9.61, and
// the difference had to be a number, not a shrug. The first pass answered it
// with the length rule alone; then the spacing grid was corrected from 25 mm to
// the sheet's own 5 mm (FLOOR(...,5), Slabs!BD24), which took the same design
// from 523.6 to 462.0 mm2/m for a 452 mm2/m requirement. The numbers below are
// after that correction. The difference is two numbers:
//
//   1. the moments are the sheet's, to the digit (16.629 / 20.605 / 12.090 /
//      17.689 against Slabs!AB24 / AC24 / AE24 / AF24), so no moment is
//      overstated;
//   2. the sheet's 9.61 kg/m2 is an AREA formula, ((BH+BJ) + 0.4*(BI+BK)) *
//      0.00785, while the schedule is a CUT LENGTH: hooks on the bottom bars,
//      0.25 L + 0.15 m past the support on the top bars, two top strips a
//      direction. The same areas give 9.61 by the sheet's formula and 12.59 by
//      the schedule, and the 31 % between them is those lengths.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

/// The sheet's panel, designed with the sheet's own inputs.
TwoWayDesign sheetPanel() => designTwoWaySolid(
  shortSpan: 5,
  longSpan: 6,
  wuKnm2: 12.853,
  wDeadKnm2: 6.895,
  wLiveKnm2: 2.0,
  fcu: 25,
  fy: 400,
  coverMm: 20,
  barMm: 10,
  shortContinuity: 1,
  longContinuity: 1,
  thicknessOverrideMm: 140,
)!;

/// The same panel as the project designs it: the project's grade, and the
/// thickness the clause gives.
TwoWayDesign appPanel() => designTwoWaySolid(
  shortSpan: 5,
  longSpan: 6,
  wuKnm2: 12.853,
  wDeadKnm2: 6.895,
  wLiveKnm2: 2.0,
  fcu: 30,
  fy: 400,
  coverMm: 20,
  barMm: 10,
  shortContinuity: 1,
  longContinuity: 1,
)!;

double scheduleKg(TwoWayDesign d) => slabBarSchedule(d)
    .whereType<SlabBarRow>()
    .fold<double>(0.0, (a, r) => a + r.weightKg);

/// The sheet's own steel weight expression, `Slabs!AU24`.
double sheetWeightFormula(TwoWayDesign d) =>
    (d.asPosShort + d.asPosLong + 0.4 * (d.asNegShort + d.asNegLong)) * 0.00785;

void main() {
  final sheet = sheetPanel();
  final app = appPanel();

  test('the four design moments are the sheet\'s cells, to the digit', () {
    expect(sheet.mPosShort, closeTo(16.62856875, 1e-5)); // Slabs!AB24
    expect(sheet.mNegShort, closeTo(20.605, 5e-3)); // Slabs!AC24
    expect(sheet.mPosLong, closeTo(12.089853125, 1e-5)); // Slabs!AE24
    expect(sheet.mNegLong, closeTo(17.689, 5e-3)); // Slabs!AF24
    // The app's own panel takes the same moments: the same spans and the same
    // design load, so no moment is invented and none is overstated.
    expect(app.mPosShort, closeTo(sheet.mPosShort, 1e-9));
    expect(app.mNegShort, closeTo(sheet.mNegShort, 1e-9));
    expect(app.mPosLong, closeTo(sheet.mPosLong, 1e-9));
    expect(app.mNegLong, closeTo(sheet.mNegLong, 1e-9));
  });

  test('the required areas at the sheet\'s inputs are the sheet\'s areas', () {
    // The sheet's own provided areas are 448.799 / 560.999 / 392.699 / 523.599
    // (BH, BI, BJ, BK): its chosen bars rounded up from these requirements.
    expect(sheet.asPosShort, closeTo(442.2, 0.5));
    expect(sheet.asNegShort, closeTo(557.2, 0.5));
    expect(sheet.asPosLong, closeTo(349.1, 0.5));
    expect(sheet.asNegLong, closeTo(525.3, 0.5));
    // By the sheet's own weight expression the same areas are 9.611 kg/m2.
    expect(sheetWeightFormula(sheet), closeTo(9.611, 0.01));
  });

  test('the same areas weigh 31 % more as cut lengths than as an area formula',
      () {
    // Slabs!AU24 is an area formula: it carries no hook and weights the top
    // steel at 0.4 of the span. The schedule is a cut length: 0.75 Ld hooked at
    // each end of a bottom bar, and 0.25 L + 0.15 m past the support on a top
    // bar, two strips a direction.
    final byFormula = sheetWeightFormula(sheet);
    final bySchedule = scheduleKg(sheet) / 30; // the panel is 5 x 6 = 30 m2
    expect(byFormula, closeTo(9.611, 0.01));
    expect(bySchedule, closeTo(12.59, 0.01));
    expect(bySchedule / byFormula, closeTo(1.31, 0.01));
  });

  test('the app\'s own panel: 130 mm, because a 6.00 m span is outside Eq 4-82',
      () {
    // The sheet applied the skip-deflection equation to a 6.00 m span and got
    // 134.53 -> 140 mm. The clause covers spans under six metres, so the app
    // takes the span/depth route: 125 mm, rounded to 130.
    expect(app.thickness, 130);
    expect(app.thicknessRequired, closeTo(125, 0.6));
    expect(app.thicknessPath.skipDeflectionAvailable, isFalse);
    // The thinner slab is the whole of the difference in the areas: d is 105
    // against 115, and the steel goes with it. fcu 30 works the other way.
    expect(app.asPosShort, closeTo(484.3, 0.5));
    expect(app.asNegShort, closeTo(610.2, 0.5));
    expect(sheetWeightFormula(app), closeTo(10.576, 0.01));
  });

  test('the bill\'s slab weight is the schedule, not a second design', () {
    // 404.8 kg over the panel's 30 m2, from the four rows of the schedule, with
    // the 5 mm grid: 38 T10 bottom bars where the 25 mm grid gave 41.
    expect(scheduleKg(app), closeTo(404.8, 0.5));
    expect(scheduleKg(app) / 30, closeTo(13.49, 0.02));
  });
}
