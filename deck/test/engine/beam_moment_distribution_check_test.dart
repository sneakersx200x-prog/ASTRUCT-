// Is the frame's beam moment the member's own end moment, distributed at the
// nodes - or the whole span moment put on one end?
//
// A beam of span L under w has wL^2/8 as its simple-span moment. A frame that
// distributes at the nodes gives each end about wL^2/12 and leaves the rest in
// the span. If the frame's end moment comes out near wL^2/8, nothing is being
// distributed and handing it to the design would double-count.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model() {
  final Project p = Project(name: 'distribution');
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
  test('the frame end moment against wL^2/8 and wL^2/12', () {
    final BuildingModel m = _model();
    final Frame3Envelope e = frame3Envelope(m, fcuMpa: 30);
    final Map<String, double> byLine = <String, double>{};
    for (final BeamEnvelopeMoment b in e.beamMoments) {
      final String body = b.label.substring(2);
      final int at = body.lastIndexOf('@');
      if (at <= 0) continue;
      final String line = body.substring(0, at);
      final double? prev = byLine[line];
      if (prev == null || b.maxMomentKNm > prev) byLine[line] = b.maxMomentKNm;
    }
    for (final BeamLine line in m.beamLines.take(4)) {
      final BeamLineDesign? d = designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
      if (d == null) continue;
      final double w = d.designLoadKNm;
      final double l = line.beams.first.spanM;
      final double simple = w * l * l / 8;
      final double fixed = w * l * l / 12;
      final double? frame = byLine[line.name];
      // ignore: avoid_print
      print('${line.name}: L ${l.toStringAsFixed(2)} m, w ${w.toStringAsFixed(2)} '
          'kN/m · wL^2/8 ${simple.toStringAsFixed(1)} · wL^2/12 '
          '${fixed.toStringAsFixed(1)} · frame end ${frame?.toStringAsFixed(1)}');
    }
  });
}
