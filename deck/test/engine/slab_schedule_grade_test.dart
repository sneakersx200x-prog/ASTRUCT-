// The schedule's anchorage lengths are the project's grade.
//
// `slabBarSchedule` and `slabAnchorage` defaulted to fcu = 30 and every caller
// in the app left it out, so a shop drawing carried anchorage lengths computed
// at 30 MPa for a project poured at 25. The grade now comes from the design;
// this test fails if it ever goes back to a number of its own.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

TwoWayDesign _design(double fcu) => designTwoWaySolid(
  shortSpan: 5,
  longSpan: 6,
  wuKnm2: 12.3,
  wDeadKnm2: 5.5,
  wLiveKnm2: 2,
  fcu: fcu,
  fy: 400,
  coverMm: 20,
  barMm: 10,
  shortContinuity: 1,
  longContinuity: 1,
)!;

void main() {
  test('a 25 MPa slab and a 30 MPa slab do not get the same anchorage', () {
    final TwoWayDesign at25 = _design(25);
    final TwoWayDesign at30 = _design(30);
    final List<SlabScheduleRow> r25 = slabBarSchedule(at25);
    final List<SlabScheduleRow> r30 = slabBarSchedule(at30);
    expect(r25, isNotEmpty);
    expect(r30, isNotEmpty);
    final SlabAnchorage? a25 = slabAnchorage(at25);
    final SlabAnchorage? a30 = slabAnchorage(at30);
    expect(a25, isNotNull);
    expect(a30, isNotNull);
    expect(a25!.bottomMm, isNot(equals(a30!.bottomMm)),
        reason: 'the grade did not reach the anchorage: the two are the same '
            'number, so it is still the 30 of a helper, not the project');
  });

  test('a grade handed in still wins', () {
    final TwoWayDesign at25 = _design(25);
    expect(
      slabAnchorage(at25, fcu: 30)!.bottomMm,
      isNot(equals(slabAnchorage(at25)!.bottomMm)),
    );
  });
}
