// What the base end's alpha costs on C1-G1: the joint's own stiffness at both
// ends against p.6-45 ب's 10 at a base not designed for moment.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/column/joint_stiffness.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model({bool momentResistingBase = false}) {
  final project = Project(name: 'alpha base');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    foundationsDesignedForMoment: momentResistingBase,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

// Both ends designed for moment (case 2), so the alpha at each end is the one
// computed rather than the 10 of a pinned end - that is what isolates the base.
const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.two,
  bottomEndCase: ColumnEndCase.two,
);

void main() {
  test('C1-G1 with the base at 0.801 and with the base at 10', () {
    for (final bool mr in <bool>[true, false]) {
      final BuildingModel m = _model(momentResistingBase: mr);
      final ColumnNode c1 = m.columns.firstWhere((ColumnNode c) => c.id == 'C1');
      final JointAlpha a = alphaAtEnds(m, c1);
      final ColumnsDesign d = modelColumnDesign(m, _config);
      // ignore: avoid_print
      print('  H0/H ${d.config.effectiveLengthWith(alphaTop: a.top, alphaBottom: a.bottom).ratio?.toStringAsFixed(3)}');
      final ColumnGroupResult g =
          d.groups.firstWhere((ColumnGroupResult x) => x.code == 'C1-G1');
      // ignore: avoid_print
      print('${mr ? 'base moment-resisting' : 'base pinned (10)'}: '
          'alpha top=${a.top?.toStringAsFixed(3)} bottom=${a.bottom?.toStringAsFixed(3)} '
          '· mx ${g.mxKNm.toStringAsFixed(2)} mdX ${g.mdXKNm.toStringAsFixed(2)} '
          'lambda ${g.lambda.toStringAsFixed(1)} · '
          '${g.bMm.toInt()}x${g.hMm.toInt()} · steel ${g.steelKg.toStringAsFixed(0)} kg');
    }
  });
}
