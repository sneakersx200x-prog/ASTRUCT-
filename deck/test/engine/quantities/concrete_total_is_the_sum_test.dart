// The concrete total is the sum of its parts, and the stair is one of them.
//
// A total that is not the sum of the rows above it is the defect this port
// exists to remove: the merged tree printed a concrete total 1.3213 m3 short of
// its own parts, and that number was the stair counted twice - once as a part
// inside the total, once as a line beside it. So the identity is asserted, not
// assumed: every line added, the stair exactly once, and the difference zero.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart' show LateralCase;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import '../../fixtures/cover_fixture.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

void main() {
  test('the concrete total is the sum of its parts, and the stair is one line',
      () {
    final Project p = Project(name: 'sum');
    p.put(StorageKey.slabFcu, 30);
    p.put(StorageKey.slabFy, 400);
    p.put(StorageKey.coverSlab, 20);
    p.put(StorageKey.modelStoreyHeightM, 3.1);
    // The stair's landing is carried by a beam: the engine refuses a stair
    // whose landing stands on nothing, and a project that expects a stair says
    // what carries it - the value the stair page shows.
    p.put(StorageKey.stairLandingSupport, 'beam');
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
      columnSideM: 0.4,
      stairI: 0,
      stairJ: 0,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 400,
      ),
    );
    final columns = modelColumnDesign(
      model,
      const <LateralCase>[],
      const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
        fcu: 30,
        fy: 400,
        nFloors: 5,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
    );
    final footings = footingsForModel(
      model,
      config: const FootingsConfig(
        qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
        soilDensity: 18,
        concreteDensity: 25,
      ),
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      lateralCases: const <LateralCase>[],
    );
    final panels = slabPanelsForModel(model);
    final schedule = scheduleForModel(
      model,
      panels: panels.panels.map((e) => e.forSchedule).toList(),
    );
    final ties = tieBeamsForModel(
      model,
      footings,
      config: const TieBeamConfig(fcu: 30, fy: 400),
    );
    final List<({String id, TwoWayDesign design})> panelList =
        <({String id, TwoWayDesign design})>[
          for (final e in panels.panels) (id: e.id, design: e.design),
        ];
    final board = QuantityBoard.of(
      model: model,
      columns: columns,
      footings: footings,
      schedule: schedule,
      tieBeams: ties,
      panels: panelList,
    );

    final section = board.sectionById('concrete')!;
    final total = section.totalLine!;
    var sum = 0.0;
    for (final l in section.parts) {
      sum += l.amount ?? 0;
    }
    // The stair is a part of the measure, so it is a line of the section: one
    // line, not one line and a second beside it.
    final stairLines = section.parts.where((l) => l.id.contains('stair'));
    expect(stairLines.length, 1, reason: 'the stair is counted once');
    expect(stairLines.single.amount, isNotNull);
    expect(total.amount, isNotNull);
    expect(
      total.amount! - sum,
      closeTo(0, 1e-9),
      reason: 'the total is the sum of the rows above it',
    );
    // And the same identity on the measure the section was built from.
    expect(board.concrete.totalM3, closeTo(sum, 1e-9));
  });
}
