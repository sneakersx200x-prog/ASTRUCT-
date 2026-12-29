// The beam on the screen and the beam on the sheet are one beam.
//
// Two row builders read the same design: the screens' `ScheduleRow` prints the
// bars as a sentence ("3Ø16"), and the plates' `BarScheduleRow` prints them as
// numbers (count 3, diameter 16). Nothing compared the two, so a screen that
// says three bars beside a sheet that draws four would have gone out quietly.
// This test parses the sentence and holds it against the numbers.
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bars a sentence names: "3Ø16" is three of sixteen, "2Ø12 + 1Ø12" is
/// three. Returns count and diameter, or null when the sentence names none.
({int count, double diameterMm})? _barsIn(String s) {
  final m = RegExp(r'(\d+)\s*[Ø\u00D8T]\s*(\d+)').allMatches(s);
  if (m.isEmpty) return null;
  var count = 0;
  double? dia;
  for (final g in m) {
    count += int.parse(g.group(1)!);
    final d = double.parse(g.group(2)!);
    dia = dia == null ? d : (dia == d ? dia : dia);
  }
  return dia == null ? null : (count: count, diameterMm: dia);
}

void main() {
  test('the bottom bars the screen prints are the bars the sheet counts', () {
    final Project project = referenceProject();
    final BuildingModel model = plannedReferenceBuilding(project);
    final BarSchedule screen = scheduleForModel(model);

    var compared = 0;
    var comparable = 0;
    for (final ScheduleRow row in screen.rows) {
      final BeamLine? line = model.beamLines
          .where((BeamLine l) => l.name == row.mark)
          .cast<BeamLine?>()
          .firstWhere((BeamLine? l) => l != null, orElse: () => null);
      if (line == null) continue;
      final BeamLineDesign? d = designBeamLineWithLoads(model, line);
      if (d == null) continue;
      final ({int count, double diameterMm})? onScreen = _barsIn(row.bottomBars);
      if (onScreen == null) continue;
      comparable++;

      final List<BarScheduleRow> sheet = <BarScheduleRow>[
        for (final ElementSchedule s in beamElementSchedules(
          model,
          line,
          d,
          project: project,
          coverMm: d.inputs.coverMm,
        ))
          for (final BarScheduleRow r in s.rows)
            if (r.role == 'bottom') r,
      ];
      if (sheet.isEmpty) continue;
      final BarScheduleRow bottom = sheet.first;
      expect(bottom.count, onScreen.count,
          reason: '${row.mark}: the screen prints "${row.bottomBars}" '
              '(${onScreen.count} bars) and the sheet counts ${bottom.count}');
      expect(bottom.diameterMm, onScreen.diameterMm,
          reason: '${row.mark}: the screen prints "${row.bottomBars}" '
              '(${onScreen.diameterMm} mm) and the sheet uses '
              '${bottom.diameterMm} mm');
      compared++;
    }
    // Every beam the screen names with a bottom sentence was compared: a
    // skip here would be the same silence this test exists to end.
    expect(compared, comparable,
        reason: 'the screen named $comparable beams with bottom bars and only '
            '$compared were held against the sheet');
    expect(compared, greaterThan(0),
        reason: 'no beam carried a bottom sentence to compare');
  });
}
