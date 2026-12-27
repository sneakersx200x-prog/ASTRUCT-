import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/stair/stair_bars.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import '../engine/stair_project_test_support.dart';

// The schedule has to say what the sheet says. A row whose arithmetic is right
// and whose number is not the one drawn is a row a man counts steel from twice:
// once off the drawing, once off the table, and the two do not meet.
//
// This is the first element of that check: the stair's main bar, on the sheet
// and in the schedule, from one design.
void main() {
  const base = StairInput(fcu: 30, fy: 400, coverMm: 20);
  const space = StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800);
  final project = stairProjectAtStoreyHeightMm(3200);
  final solved = StairSpaceSolver.solve(space, project: project);
  final detail = StairDetailer.detail(
    spaceInput: space,
    base: base,
    space: solved,
  );

  test('the sheet and the schedule carry one main bar', () {
    expect(detail.flights, isNotEmpty, reason: 'the space has to fit');
    final flight = detail.flights.first;

    // What the sheet prints: the call the stair's own bars module made.
    final sheet = StairDxf(
      input: base,
      design: flight.design,
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build().toDxf();
    final call = StairBars.main(base, flight.design);
    expect(sheet, contains(call.call),
        reason: 'the sheet prints the call: ${call.call}');

    // What the schedule prints: the same bar, in its own row.
    final schedule = stairElementSchedule(detail, space: space, base: base);
    final mainRow = schedule.rows.firstWhere(
      (r) => r.role.toLowerCase().contains('main'),
      orElse: () => throw StateError(
        'no main row in ${schedule.rows.map((r) => r.role).toList()}',
      ),
    );
    expect(mainRow.diameterMm, call.diaMm,
        reason: 'the schedule diameter is the sheet diameter');
    expect(mainRow.spacingMm, call.spacingMm,
        reason: 'the schedule spacing is the sheet spacing');
    // The mark is the table's own: the element sheet prints the call, not a
    // bar mark, and the mark is what the plate puts beside both. What has to
    // agree here is the bar - and it does, on the two numbers a man counts.
    expect(mainRow.mark, isNotEmpty);
    expect(
      schedule.rows.where((r) => r.mark == mainRow.mark).length,
      1,
      reason: 'a mark that appears twice in one table is a bar counted twice',
    );
  });
}
