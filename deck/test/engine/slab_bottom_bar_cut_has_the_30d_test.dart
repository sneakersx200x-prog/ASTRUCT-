// The slab's bottom bar is cut at L_d + 0.30d past the critical section, and the
// hook does not replace the 0.30d.
//
// cl 4-2-5-3 item أ, printed 4-54: a bar extends not less than (L_d + 0.30d)
// from the critical section where its maximum stress occurs. A hooked bar
// counts 0.75 L_d of bond (alpha 0.75), and the 0.30d is a separate term of the
// same rule - the beam schedule's anchored() already reads it that way as
// 0.75 L_d + 0.30d.
//
// The slab's schedule read it as 0.75 L_d alone, so each end of the bottom bar
// stopped 0.30d short of the cut the clause names, and one bar came out 0.60d
// short over its two ends.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

TwoWayDesign _design() => designTwoWaySolid(
  shortSpan: 5,
  longSpan: 6,
  wuKnm2: 12.3,
  wDeadKnm2: 5.5,
  wLiveKnm2: 2,
  fcu: 30,
  fy: 400,
  coverMm: 20,
  barMm: 10,
  shortContinuity: 1,
  longContinuity: 1,
)!;

void main() {
  test('the bottom bar carries 0.30d past the hooked L_d at each end', () {
    final TwoWayDesign d = _design();
    final List<SlabScheduleRow> rows = slabBarSchedule(d);
    final SlabBarRow bottom =
        rows.whereType<SlabBarRow>().firstWhere((SlabBarRow r) => r.mark == 'B1');
    final double ld = anchorageLengthMm(barMm: d.bars[0].diameter, fcu: d.fcu);
    final double embed = 0.75 * ld + 0.3 * d.dShortMm;
    final double spanMm = d.shortSpan * 1000;
    expect(bottom.cutMm, closeTo(spanMm + 2 * embed, 1e-6),
        reason: 'the cut is the span plus two ends, each 0.75 L_d + 0.30d');
    // And the number the clause adds is not lost in a rounding: the difference
    // from the hook-only reading is exactly 0.60d over the bar's two ends.
    expect(bottom.cutMm - (spanMm + 2 * 0.75 * ld),
        closeTo(0.6 * d.dShortMm, 1e-6),
        reason: 'd_short ${d.dShortMm} mm');
  });
}
