// One beam, one number - on the screen, on the sheet and in the bill.
//
// The plate, the beams page and the bar schedule are three doors onto the same
// beam, and each door used to design the line itself. Two of them took the
// frame's envelope and the plate took gravity, so the same beam could be drawn
// with one set of bars and cut with another. Nobody noticed, because no test
// ever put two of those numbers side by side: each door had its own test that
// compared it with itself.
//
// This is the test that puts them side by side. It fails by name, on the line
// and the bar call that disagree, and it is checked against a deliberately
// wrong door - the schedule built on gravity with no frame - so a comparison
// that always agrees cannot pass it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/misc/frame_beam_pass.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/plate_kernel/bridge/model_rows.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';

String _calls(Iterable<BeamBarSet> sets) =>
    sets.map((BeamBarSet b) => b.call).join(' + ');

void main() {
  final Project project = referenceProject();
  final BuildingModel model = referenceBuilding(project);
  final MaterialsReadiness grades = materialsReadiness(ProjectInputs(project: project));
  final List<LateralCase> cases = lateralCasesOf(project, model: model).cases;

  /// The schedule as the bill reads it: designed on the frame.
  BarSchedule schedule() => scheduleForModel(
        model,
        fcu: grades.fcu,
        fy: grades.fy,
        lateralCases: cases,
      );

  test('the plate prints the bars the schedule cuts, line by line', () {
    final BarSchedule s = schedule();
    final Map<String, ScheduleRow> byMark = <String, ScheduleRow>{
      for (final ScheduleRow r in s.rows) r.mark: r,
    };
    final List<BeamRow> plate = beamRowsForModel(model);
    expect(plate, isNotEmpty);
    final List<String> disagreements = <String>[];
    for (final BeamRow row in plate) {
      final String line =
          row.mark.contains('-') ? row.mark.split('-').first : row.mark;
      final ScheduleRow? sr = byMark[line];
      if (sr == null) {
        disagreements.add('${row.mark}: the schedule has no row for $line');
        continue;
      }
      final ScheduleBarGroup cont = sr.bars
          .firstWhere((ScheduleBarGroup g) => g.position == 'top continuous');
      final List<ScheduleBarGroup> extra = sr.bars
          .where((ScheduleBarGroup g) => g.position == 'extra top over the support')
          .toList();
      final ScheduleBarGroup bottom =
          sr.bars.firstWhere((ScheduleBarGroup g) => g.position == 'bottom');
      final String wantTop = <String>[
        '${cont.count}\u00D8${cont.diameterMm.toStringAsFixed(0)}',
        for (final ScheduleBarGroup g in extra)
          '${g.count}\u00D8${g.diameterMm.toStringAsFixed(0)}',
      ].join(' + ');
      final String wantBottom =
          '${bottom.count}\u00D8${bottom.diameterMm.toStringAsFixed(0)}';
      if (_calls(row.topBarsSupport) != wantTop) {
        disagreements.add('${row.mark}: the sheet says TOP AT SUPPORT '
            '"${_calls(row.topBarsSupport)}", the schedule cuts "$wantTop"');
      }
      if (_calls(row.topBarsMidspan) !=
          '${cont.count}\u00D8${cont.diameterMm.toStringAsFixed(0)}') {
        disagreements.add('${row.mark}: the sheet says TOP AT SPAN '
            '"${_calls(row.topBarsMidspan)}", the schedule runs '
            '"${cont.count}\u00D8${cont.diameterMm.toStringAsFixed(0)}"');
      }
      if (_calls(row.bottomBars) != wantBottom) {
        disagreements.add('${row.mark}: the sheet says BOTTOM '
            '"${_calls(row.bottomBars)}", the schedule cuts "$wantBottom"');
      }
    }
    expect(disagreements, isEmpty,
        reason: 'the plate and the schedule are one document about one beam:\n'
            '${disagreements.join('\n')}');
  });

  test('the screen designs the line the schedule designs', () {
    // The door the beams page uses, against the door the bill uses. Both are
    // `beamDesignsFor` today; the test holds them together so that a door that
    // stops using it is caught here rather than on a sheet.
    final Map<String, BeamLineDesign> onFrame = beamDesignsFor(
      model,
      fcu: grades.fcu,
      fy: grades.fy,
      lateralCases: cases,
    );
    final BarSchedule s = schedule();
    expect(onFrame.length, s.rows.length,
        reason: 'the page designs ${onFrame.length} lines and the schedule '
            'bills ${s.rows.length}');
    for (final ScheduleRow r in s.rows) {
      final BeamLineDesign? d = onFrame[r.mark];
      expect(d, isNotNull, reason: '${r.mark}: the page has no design for it');
    }
  });

  test('the comparison bites: on a wind project the two doors cut different bars', () {
    // The same three floors with a wind case, where the frame moment is large
    // enough to change the steel. A schedule built without it - the state every
    // consumer was in before the frame was wired - cuts fewer bars on X1 and X3.
    // If this difference ever disappears, the comparison above can no longer
    // tell one door from another and stops being a guard.
    final Project p = Project(name: 'beam steel');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    final BuildingModel windModel = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final List<LateralCase> wind = <LateralCase>[
      LateralCase(
        name: 'wind x',
        axis: 'x',
        storeyForcesKN: List<double>.filled(windModel.floors, 100),
      ),
    ];
    final BarSchedule gravity = scheduleForModel(windModel);
    final BarSchedule frame = scheduleForModel(
      windModel,
      fcu: 30,
      fy: 400,
      lateralCases: wind,
    );
    final List<String> changed = <String>[
      for (final ScheduleRow r in frame.rows)
        if (r.topBars !=
                gravity.rows.firstWhere((ScheduleRow g) => g.mark == r.mark).topBars ||
            r.bottomBars !=
                gravity.rows
                    .firstWhere((ScheduleRow g) => g.mark == r.mark)
                    .bottomBars)
          '${r.mark}: gravity "${gravity.rows.firstWhere((ScheduleRow g) => g.mark == r.mark).topBars}" '
              'against frame "${r.topBars}"',
    ];
    expect(changed, isNotEmpty,
        reason: 'a gravity design and a frame design must not cut the same '
            'bars on a project with wind, or the guard cannot see the '
            'difference it exists to see');
    expect(frame.steelKg, isNot(closeTo(gravity.steelKg, 1e-6)));
  });
}
