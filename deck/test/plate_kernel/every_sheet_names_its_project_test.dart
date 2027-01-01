// Every sheet in a composed set carries the project's name in its title block.
//
// `project` was `String project = ''` on the footings sheet and `project: ''` on
// thirteen call sites: the field was required and every caller satisfied it with
// a blank, so a set could be printed, filed and handed over without saying which
// building it is. The project is now a required argument of every sheet
// function; this test reads the sheets those functions produce and asserts the
// name is on each block, so a blank fails here instead of on site.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  test('every sheet the bridge draws names its project', () {
    final Project project = referenceProject();
    final AppState state = AppState(isAr: false, webFonts: false);
    state.openProject(project);
    final BuildingModel model = state.model!;
    final List<String> refusals = <String>[];

    final List<BridgeResult> built = <BridgeResult>[
      const PlateBridge().beamSheet(
        rows: beamRowsForModel(model, refusals: refusals),
        sheetNo: PlateRegister.beamSchedule,
        project: project.name,
      ),
      const PlateBridge().columnSheet(
        rows: columnRowsForModel(model, project, refusals: refusals),
        sheetNo: PlateRegister.columnSchedule,
        project: project.name,
      ),
      const PlateBridge().generalScheduleSheet(
        rows: barRowsForModel(model, project, refusals: refusals),
        sheetNo: PlateRegister.barSchedule,
        project: project.name,
      ),
    ];

    final List<BridgePlate> plates = <BridgePlate>[
      for (final BridgeResult r in built) ...r.plates,
    ];
    expect(
      plates,
      isNotEmpty,
      reason: 'the bridge drew nothing: ${refusals.join('\n')}',
    );
    for (final BridgePlate p in plates) {
      expect(
        p.block.project,
        project.name,
        reason: 'plate ${p.block.sheetNo} carries "${p.block.project}" '
            'instead of the project name',
      );
    }
  });
}
