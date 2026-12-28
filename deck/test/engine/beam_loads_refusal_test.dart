// A span with no panel beside it has no share, and the line is refused.
//
// The share of a span that no slab panel edges was `momentKnm ?? 0.0`: a beam
// designed on a moment smaller than its own load, with the zero hidden behind
// the spans beside it that did have one. A span outside the slab - a cantilever
// past the last grid line, an edge beam on a line the slab does not reach - is
// exactly that case, and it is built here without a whole building.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _model() => BuildingModel(
      loads: LoadModel.reference(),
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      inputs: ProjectInputs(
        project: Project(name: 'beam loads'),
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );

/// A line whose single span runs past the building: from 20 m to 25 m on a
/// 15 m grid. No panel edges it, so no panel gives it a share.
BeamLine _outside(BuildingModel m) => BeamLine(
      name: 'X1',
      axis: 'X',
      gridIndex: 0,
      alongX: true,
      beams: <BeamNode>[
        BeamNode(
          id: 'X1-1',
          axis: 'X',
          startM: 20,
          spanM: 5,
          tributaryWidthM: 6,
          lineLoadKNm: 0,
        ),
      ],
    );

void main() {
  test('a span the slab does not edge refuses the line, and says so', () {
    final BuildingModel m = _model();
    final BeamLineLoads? loads =
        computeBeamLineLoads(m, _outside(m), 13.0);
    expect(loads, isNull,
        reason: 'a span with no panel beside it was given a zero share and the '
            'beam designed on it: ${loads?.momentKNm}');
  });

  test('a line the slab does edge still carries its share', () {
    // The same call on a line the building does have: the refusal above is about
    // the missing panel and not about the function refusing everything.
    final BuildingModel m = _model();
    final BeamLine inside = m.beamLines.firstWhere((BeamLine l) => l.beams.isNotEmpty);
    final BeamLineLoads? loads = computeBeamLineLoads(m, inside, 13.0);
    expect(loads, isNotNull, reason: 'the line ${inside.name} was refused');
    expect(loads!.momentKNm.length, inside.beams.length);
    expect(loads.momentKNm.every((double v) => v >= 0), isTrue);
    // ignore: avoid_print
    print('${inside.name}: ${loads.momentKNm.map((double v) => v.toStringAsFixed(1)).join(' / ')} kN.m');
  });
}
