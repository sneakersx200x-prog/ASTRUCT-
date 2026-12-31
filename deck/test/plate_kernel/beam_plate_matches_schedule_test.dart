// The beam sheet and the bar-bending schedule are one document about one beam.
//
// They were two, built from two sources, and they disagreed: the sheet printed
// TOP AT SPAN NONE while the schedule cut three T12 through the span, and it
// printed six T12 at the support while the schedule cut three T12 and two T16 -
// the extra support bar was not on the sheet at all.
//
// This test does not count bars on either side. It reads the groups out of
// `scheduleForModel` and compares them, line by line, with the calls the plate
// prints, so two numbers that agree by accident cannot pass.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/plate_kernel/bridge/model_rows.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';

String _call(ScheduleBarGroup g) =>
    '${g.count}\u00D8${g.diameterMm.toStringAsFixed(0)}';

String _calls(Iterable<BeamBarSet> sets) => sets.map((BeamBarSet b) => b.call).join(' + ');

void main() {
  final BuildingModel model = referenceBuilding(referenceProject());
  final List<BeamRow> rows = beamRowsForModel(model);
  final BarSchedule schedule = scheduleForModel(model);
  final Map<String, ScheduleRow> byMark = <String, ScheduleRow>{
    for (final ScheduleRow r in schedule.rows) r.mark: r,
  };

  test('the reference building has both documents', () {
    expect(rows, isNotEmpty);
    expect(schedule.rows, isNotEmpty);
  });

  test('every plate row prints the groups the schedule cuts', () {
    for (final BeamRow row in rows) {
      final String line =
          row.mark.contains('-') ? row.mark.split('-').first : row.mark;
      final ScheduleRow? sr = byMark[line];
      expect(sr, isNotNull, reason: '${row.mark}: no schedule row for $line');
      final ScheduleBarGroup cont =
          sr!.bars.firstWhere((ScheduleBarGroup g) => g.position == 'top continuous');
      final List<ScheduleBarGroup> extra = sr.bars
          .where((ScheduleBarGroup g) => g.position == 'extra top over the support')
          .toList();
      final ScheduleBarGroup bottom =
          sr.bars.firstWhere((ScheduleBarGroup g) => g.position == 'bottom');

      // The span: the continuous group, and nothing else. This is the cell that
      // read NONE.
      expect(_calls(row.topBarsMidspan), _call(cont),
          reason: '${row.mark}: TOP AT SPAN against the schedule');

      // The support: the continuous group and the extra top over it. This is
      // the cell that dropped the T16.
      expect(
        _calls(row.topBarsSupport),
        <String>[_call(cont), for (final ScheduleBarGroup g in extra) _call(g)]
            .join(' + '),
        reason: '${row.mark}: TOP AT SUPPORT against the schedule',
      );

      // The bottom, which agreed before and must keep agreeing.
      expect(_calls(row.bottomBars), _call(bottom),
          reason: '${row.mark}: BOTTOM against the schedule');
    }
  });
}
