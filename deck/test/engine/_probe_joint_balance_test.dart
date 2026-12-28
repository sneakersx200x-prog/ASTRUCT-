import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  test('probe: beam moment against column moment at every joint', () {
    final Project p = Project(name: 'balance');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    final BuildingModel m = BuildingModel(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final ModelFrame3 mf = frame3ForModel(m, fcuMpa: 30);
    final Frame3Result r = mf.frame.solve();
    final Map<int, double> beam = <int, double>{};
    final Map<int, double> col = <int, double>{};
    for (var mi = 0; mi < mf.frame.members.length; mi++) {
      final Frame3Member mem = mf.frame.members[mi];
      final Frame3MemberForces f = r.memberForces[mi];
      final double worst = <double>[
        f.momentYI.abs(),
        f.momentYJ.abs(),
        f.momentZI.abs(),
        f.momentZJ.abs(),
      ].reduce((a, b) => a > b ? a : b);
      final bool isBeam = (mem.label ?? '').startsWith('B:');
      for (final int node in <int>[mem.i, mem.j]) {
        if (isBeam) {
          beam[node] = (beam[node] ?? 0) + worst;
        } else {
          col[node] = (col[node] ?? 0) + worst;
        }
      }
    }
    var worstRel = 0.0;
    var worstNode = -1;
    var worstB = 0.0;
    var worstC = 0.0;
    beam.forEach((int node, double b) {
      final double c = col[node] ?? 0;
      if (c <= 0 || b <= 0) return;
      final double rel = (b - c).abs() / ((b + c) / 2);
      if (rel > worstRel) {
        worstRel = rel;
        worstNode = node;
        worstB = b;
        worstC = c;
      }
    });
    // ignore: avoid_print
    print('worst joint ${(worstRel * 100).toStringAsFixed(1)}% at node '
        '$worstNode: beams ${worstB.toStringAsFixed(0)} kNm, '
        'columns ${worstC.toStringAsFixed(0)} kNm, over ${beam.length} nodes');
  });
}
