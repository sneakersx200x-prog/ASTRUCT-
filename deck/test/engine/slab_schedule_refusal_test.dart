// The schedule survives a panel it cannot reinforce, and says so in the panel's
// own place.
//
// A refused panel used to come back from `bars` with its refused lines dropped:
// three entries for one refusal, none for four. `slabBarSchedule` indexed b[0]
// to b[3], and `scheduleWithPanels` runs it in a loop over the panels, so one
// un-reinforceable slab threw a RangeError and took the whole schedule with it.
// The consumer that was tested was the one with a length guard.
//
// Now a refused panel takes one row in its place: B1-B4, not designed, with what
// it needs, what the schedule's tightest buildable spacing gives, and the
// shortfall. Its weight is zero because no bar of it was chosen.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';

// The live load stays inside table 6-1's own 5 kN/m2 limit: the panel that has
// to refuse for a bar is made un-reinforceable with a dead load, not with a
// live load the method does not cover.
TwoWayDesign _panel({required double live, double dead = 6}) => designTwoWaySolid(
  shortSpan: 3,
  longSpan: 6,
  thicknessOverrideMm: 120,
  fcu: 25,
  fy: 400,
  wuKnm2: 1.4 * dead + 1.6 * live,
  wDeadKnm2: dead,
  wLiveKnm2: live,
  coverMm: 20,
  barMm: 12,
  shortContinuity: 1,
  longContinuity: 1,
)!;

void main() {
  test('a panel that can be reinforced takes four bar rows', () {
    final d = _panel(live: 2);
    expect(d.barRefusal, isNull);
    final rows = slabBarSchedule(d);
    expect(rows, hasLength(4));
    expect(rows.every((r) => r is SlabBarRow), isTrue);
    expect(rows.map((r) => r.mark), ['B1', 'B2', 'B3', 'B4']);
    expect(rows.fold<double>(0, (a, r) => a + r.weightKg), greaterThan(0));
  });

  test('a refused panel takes one row that says it was not designed', () {
    final d = _panel(live: 5, dead: 60);
    final refusal = d.barRefusal;
    expect(refusal, isNotNull, reason: 'this panel has to refuse for the test');
    final rows = slabBarSchedule(d);
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row, isA<SlabNotDesignedRow>());
    final r = row as SlabNotDesignedRow;
    expect(r.mark, 'B1-B4');
    expect(r.requiredMm2, refusal!.requiredMm2);
    expect(r.providedMm2, refusal.maxProvidedMm2);
    expect(r.shortfallMm2, greaterThan(0));
    expect(r.weightKg, 0);
    expect(r.note, contains('not designed'));
  });

  test('the schedule carries the refused panel through instead of throwing', () {
    final refused = _panel(live: 5, dead: 60);
    final built = _panel(live: 2);
    final schedule = scheduleWithPanels(
      const BarSchedule(rows: [], note: ''),
      [(id: 'S1', design: refused), (id: 'S2', design: built)],
    );
    // Five rows: one for the refused panel, four for the built one.
    expect(schedule.slabMarks, hasLength(5));
    expect(
      schedule.slabMarks.where((m) => m.panel == 'S1').length,
      1,
    );
    expect(
      schedule.slabMarks.firstWhere((m) => m.panel == 'S1').row,
      isA<SlabNotDesignedRow>(),
    );
    expect(
      schedule.slabMarks.where((m) => m.panel == 'S2').length,
      4,
    );
    // The refused panel adds no steel, and the total is the built panel's own.
    final builtOnly = scheduleWithPanels(
      const BarSchedule(rows: [], note: ''),
      [(id: 'S2', design: built)],
    );
    expect(schedule.slabSteelKg, closeTo(builtOnly.slabSteelKg, 1e-9));
    expect(schedule.slabSteelKg, greaterThan(0));
  });

  test('a refused panel has no anchorage to state', () {
    expect(slabAnchorage(_panel(live: 5, dead: 60)), isNull);
    expect(slabAnchorage(_panel(live: 2)), isNotNull);
  });
}
