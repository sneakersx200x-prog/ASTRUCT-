// What does Eq [6-35] give on C1 and C5, against the 2 and 3 entered by hand?
//
// Measurement only: the numbers are printed, nothing is asserted about them.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/joint_stiffness.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

import 'measurement_log.dart';

BuildingModel _model() {
  final project = Project(name: 'alpha 6-35');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('alpha from 6-35 on a corner column and an interior one', () {
    final m = _model();
    final List<String> rows = <String>[];
    for (final c in m.columns) {
      final JointAlpha a = alphaAtEnds(m, c);
      // ignore: avoid_print
      print('${c.id} at (${c.xM}, ${c.yM}) '
          'top=${a.top?.toStringAsFixed(3)} bottom=${a.bottom?.toStringAsFixed(3)}');
      rows.add('- ${c.id} at (${c.xM}, ${c.yM}): alpha top '
          '${a.top?.toStringAsFixed(3)} / bottom '
          '${a.bottom?.toStringAsFixed(3)}');
    }
    // The numbers this test exists for: if either moves, the joint stiffness
    // changed and the sheet's assumption moved with it.
    final ColumnNode c1 = m.columns.firstWhere((ColumnNode c) => c.id == 'C1');
    final ColumnNode c5 = m.columns.firstWhere((ColumnNode c) => c.id == 'C5');
    expect(alphaAtEnds(m, c1).top, closeTo(0.801, 0.001));
    expect(alphaAtEnds(m, c5).top, closeTo(0.400, 0.001));
    expect(alphaAtEnds(m, c1).bottom, 10,
        reason: 'the base end, with no foundation stated as moment-resisting');
    recordMeasurement('alpha-635', 'Eq 6-35 alpha on the five-storey model',
        <String>[
          'Building 3x5 m by 2x6 m, 5 storeys, 250x500 column, fcu 30. The '
              'hand-entered alpha was 2 at the top and 3 at the base.',
          '',
          ...rows,
        ]);
  });
}
