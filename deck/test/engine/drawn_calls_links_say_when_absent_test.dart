// A drawing that reads a nought where the schedule has no links row.
//
// `DrawnCalls.linkSpacingMm` was a `double` filled from
// `links?.spacingMm ?? 0`. An element with no links row and an element drawn at
// nought spacing arrived at the drawing as the same number, and the reader has
// no way to tell which they are holding. The two sentences are held here: the
// call with links prints the spacing, the call without says it has none.
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

BarScheduleRow row(String mark, {int count = 4, double dia = 16, double spacing = 0}) =>
    BarScheduleRow(
      mark: mark,
      role: 'main',
      diameterMm: dia,
      shape: ScheduleShape.straight,
      cutMm: 3000,
      count: count,
      spacingMm: spacing,
    );

void main() {
  test('a beam with links prints their spacing', () {
    final e = ElementSchedule(
      code: 'B1',
      kind: 'Beam',
      basis: 'test',
      rows: [
        row('B1-B1'),
        row('B1-T1', count: 2),
        row('B1-S1', count: 20, dia: 8, spacing: 150),
      ],
    );
    final calls = drawnBeamCalls(e);
    expect(calls.linkSpacingMm, 150);
    expect(calls.linkSpacingText, '150');
  });

  test('a beam with no links row says so, and carries no number', () {
    final e = ElementSchedule(
      code: 'B2',
      kind: 'Beam',
      basis: 'test',
      rows: [row('B2-B1'), row('B2-T1', count: 2)],
    );
    final calls = drawnBeamCalls(e);
    expect(calls.linkSpacingMm, isNull);
    expect(calls.linkSpacingText, 'NO LINKS IN THE SCHEDULE');
  });

  test('a column with no links row says so too', () {
    final e = ElementSchedule(
      code: 'C1',
      kind: 'Column',
      basis: 'test',
      rows: [row('C1-M', count: 8)],
    );
    final calls = drawnColumnCalls(e);
    expect(calls.linkSpacingMm, isNull);
    expect(calls.linkSpacingText, 'NO LINKS IN THE SCHEDULE');
  });

  test('a links row that could not be counted carries no spacing', () {
    final e = ElementSchedule(
      code: 'B3',
      kind: 'Beam',
      basis: 'test',
      rows: [
        row('B3-B1'),
        const BarScheduleRow.uncounted(
          mark: 'B3-S1',
          role: 'links',
          cannotCount: 'the spacing is not entered',
        ),
      ],
    );
    final calls = drawnBeamCalls(e);
    expect(calls.linkSpacingMm, isNull);
    expect(calls.linkLabel, 'NOT BUILT YET');
    expect(calls.linkSpacingText, 'NO LINKS IN THE SCHEDULE');
  });
}
