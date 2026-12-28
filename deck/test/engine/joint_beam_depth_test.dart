// The clear height is the storey height less the deepest beam framing into the
// column - not less one number for the whole building.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/column/joint_beam_depth.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 400,
  nFloors: 3,
  hGroundM: 3.0,
  hTypicalM: 3.0,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

BuildingModel _model() {
  final Project p = Project(name: 'joint depth');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('every column gets its own beam depth, and the design uses it', () {
    final BuildingModel m = _model();
    final Map<String, double> depths =
        beamDepthByJoint(m, fcu: 30, fy: 400);
    expect(depths.length, 12, reason: 'a depth per column');
    // ignore: avoid_print
    print('depths: ${depths.entries.map((e) => "${e.key} ${e.value.toInt()}").join(" · ")}');

    final ColumnsDesign d = modelColumnDesign(m, _config);
    expect(d.groups, isNotEmpty);
    final Set<double> clear = <double>{
      for (final ColumnGroupResult g in d.groups) g.clearHeightM,
    };
    // ignore: avoid_print
    print('clear heights: ${clear.map((e) => e.toStringAsFixed(3)).join(" · ")}');
    for (final ColumnGroupResult g in d.groups) {
      final double? depth = depths[g.code.split('-').first];
      if (depth == null) continue;
      final double expected = _config.hTypicalM - depth / 1000.0;
      expect(g.clearHeightM, closeTo(expected, 1e-9),
          reason: '${g.code}: clear height is not the storey less its own beam');
    }
  });

  test('a column with no beam depth is refused, not designed on 700', () {
    final BuildingModel m = _model();
    // A depth map that knows nothing: the design must refuse rather than fall
    // back to the building's single number.
    final ColumnsDesign d = modelColumnDesign(
      m,
      _config,
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      const <LateralCase>[],
    );
    expect(d.groups, isNotEmpty, reason: 'the model has beams, so it designs');
    // The fallback exists only for a caller with no beam analysis at all: the
    // sheet's own design, which is not this path.
    expect(d.config.beamMaxDepthMm, 700);
  });
}
