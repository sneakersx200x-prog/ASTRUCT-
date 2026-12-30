// A depth is millimetres, and the config that carries it says so.
//
// `BuildingModel.beamDepthPerLine` is documented in mm, and the column engine
// divides by 1000 itself. The results screen multiplied by 1000 on the way in,
// so a 700 mm beam reached the engine as 700 000 mm: the clear height came out
// negative, the slenderness ratio with it, and a negative ratio is under every
// cap - every column designed as short, silently, on the board and the 3D.
//
// No test caught it: the whole engine suite was green with the bug and green
// without it, because nothing asserted the unit of the number that crossed the
// boundary. This is that assertion. It is a guard on the unit, not on the
// arithmetic: any depth in a model is a few hundred millimetres, so a value
// over five metres in a depth field is a unit error and not a deep beam.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model() {
  final Project project = Project(name: 'beam depth units');
  project.put(StorageKey.slabFcu, 30);
  project.put(StorageKey.slabFy, 400);
  return BuildingModel.forTests(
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
  test('every depth the model holds is millimetres, not metres', () {
    final Map<String, double> depths = _model().beamDepthPerLine;
    expect(depths, isNotEmpty,
        reason: 'the model sized no beam, so this test measures nothing');
    for (final MapEntry<String, double> e in depths.entries) {
      expect(e.value, greaterThan(0),
          reason: 'line ${e.key} holds a depth that is not a section');
      expect(e.value, lessThan(5000),
          reason: 'line ${e.key} holds ${e.value} mm for its depth. A depth '
              'over five metres is a unit error - metres written as '
              'millimetres, or millimetres multiplied by a thousand - and it '
              'reaches the column engine as a negative clear height');
    }
  });

  test('the column config takes the deepest beam at its own value', () {
    final BuildingModel m = _model();
    final Map<String, double> depths = m.beamDepthPerLine;
    double deepest = 0;
    for (final double d in depths.values) {
      if (d > deepest) deepest = d;
    }

    final ColumnsConfig config =
        columnsConfigOf(model: m, project: null, fcu: 30, fy: 420);

    expect(config.beamMaxDepthMm, deepest,
        reason: 'the config carries ${config.beamMaxDepthMm} mm for a deepest '
            'beam of $deepest mm. The two are the same number in the same '
            'unit, and a factor between them is the engine reading a depth it '
            'cannot stand on');
  });
}
