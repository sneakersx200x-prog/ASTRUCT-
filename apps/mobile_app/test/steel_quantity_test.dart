// The bill's arithmetic: the parts add up, the waste is the stated percentage,
// and a part the rows cannot supply is absent and named, never zero.
import 'package:astruct/bar_schedule.dart';
import 'package:astruct/bar_schedules.dart';
import 'package:astruct/materials/steel_quantity.dart';
import 'package:flutter_test/flutter_test.dart';

ElementSchedule column(int bars, double phi, double cutMm, {int laps = 0, int anchorages = 0}) =>
    ElementSchedule(
      code: 'C1',
      kind: 'Column',
      basis: 'per column of the group',
      rows: [
        BarScheduleRow(
          mark: 'C1-M',
          role: 'main, per column',
          diameterMm: phi,
          shape: ScheduleShape.straight,
          cutMm: cutMm,
          count: bars,
          laps: laps,
          anchorages: anchorages,
        ),
      ],
    );

void main() {
  test('the parts add up to the bill, and the waste is the stated percentage', () {
    final q = SteelQuantity.of(
      schedules: [column(8, 16, 3100, laps: 1)],
      ldMm: 828,
      lapMm: 1040,
      wastePercent: 8,
    );
    final designed = q.designedKg!;
    expect(q.wasteKg, closeTo(designed * 0.08, 1e-9));
    expect(
      q.computedKg,
      closeTo(designed + (q.lapsKg ?? 0) + (q.anchorageKg ?? 0) + q.wasteKg!, 1e-9),
    );
    // 8 bars of phi 16, one 1040 mm lap each: the lap the cut does not hold.
    expect(q.lapsKg, closeTo(8 * 1.040 * (16 * 16 / 162.2), 1e-9));
    // No row states an anchored end, so that part is absent and named.
    expect(q.anchorageKg, isNull);
    expect(q.missing.map((p) => p.name), contains('anchorage'));
  });

  test('the waste element prints no steel that no total carries', () {
    // The 8 % used to be printed in the schedule's own WASTE row while the row
    // added nothing to the page's total: a reader saw the percentage and priced
    // it himself, and the total under it was short. The allowance lives in the
    // bill now, as a part with a basis and inside the bill's total, so this
    // element carries no steel at all.
    expect(wasteAllowanceSchedule().totalKg, 0);
  });
}
