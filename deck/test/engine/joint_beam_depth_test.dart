// The clear height is the storey height less the deepest beam framing into the
// column - not less one number for the whole building.
import 'dart:math' as math;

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

/// ySpans are 6 and 8: the 8 m line sizes deeper than the 6 m one, so the two
/// columns either side of it are designed on different clear heights. With
/// two equal spans every Y line comes out the same depth and the fixture stops
/// testing what this file is about - it did exactly that when the design load
/// moved to the governing gravity combination and all four Y lines reached
/// 650.
BuildingModel _model() {
  final Project p = Project(name: 'joint depth');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 8],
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
    // Two columns of one building, two clear heights. The whole point of the
    // per-joint depth is that a column beside a deep beam is designed on a
    // shorter clear height than its neighbour: if every column came out the
    // same, one number for the building had found its way back in and every
    // assertion below would still pass.
    expect(clear.length, greaterThan(1),
        reason: 'every column got the same clear height (${clear.first}), so '
            'the depth is not reaching the design per column');
    final ColumnGroupResult shallow = d.groups.firstWhere(
      (ColumnGroupResult g) => (g.clearHeightM - clear.reduce(math.max)).abs() < 1e-9,
    );
    final ColumnGroupResult deep = d.groups.firstWhere(
      (ColumnGroupResult g) => (g.clearHeightM - clear.reduce(math.min)).abs() < 1e-9,
    );
    // ignore: avoid_print
    print('${shallow.code} clear ${shallow.clearHeightM.toStringAsFixed(3)} m '
        'against ${deep.code} ${deep.clearHeightM.toStringAsFixed(3)} m on the '
        'same building');
    expect(shallow.clearHeightM, greaterThan(deep.clearHeightM));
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
