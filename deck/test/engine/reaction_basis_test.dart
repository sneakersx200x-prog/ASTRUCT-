// The column's axial has one basis: the frame's load, his Q, per floor.
//
// `reactionFactor` is (dead + shear) / (dead + slab) - the ratio that turns a
// design-load reaction into a frame-load one. So `designLoad x factor` and
// `frameLoad x 1` are the same number, and this test pins that on the repo's
// own building before any code leans on it. If the two ever part, the fallback
// in column_engine.dart:2180 is on the wrong load.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model() {
  final Project project = Project(name: 'reaction basis');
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
  test('the factor on the design load is the frame load, on every line', () {
    final BuildingModel m = _model();
    var lines = 0;
    for (final BeamLine line in m.beamLines) {
      final BeamLineDesign? d =
          designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
      if (d == null) continue;
      lines++;
      final List<double> onFrame = reactionEnvelope(line, d.frameLoadKNm);
      final List<double> onDesign = reactionEnvelope(line, d.designLoadKNm);
      for (var i = 0; i < onFrame.length; i++) {
        expect(onFrame[i], closeTo(onDesign[i] * d.reactionFactor, 1e-6),
            reason: '${line.name} support $i: the two expressions are one load');
      }
    }
    expect(lines, greaterThan(0), reason: 'no line had a design to compare');
    // ignore: avoid_print
    print('lines compared: $lines');
  });
}
