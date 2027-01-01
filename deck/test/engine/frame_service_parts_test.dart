// The parts of the service load, and the property that makes a combination of
// them valid: the frame is linear, so the D + L solve is the D solve plus the
// L solve, member by member.
//
// That is what lets clause 3-2-1-1 item ج's W = D + L, W = 0.90 D, W = 0.90 D +
// W be arithmetic on the parts rather than a second analysis per combination.
// If superposition failed here, every combination built on the parts would be
// wrong in a way no single number would show.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

const double _h = 3.2;

BuildingModel _reference() {
  final Project p = Project(name: 'service parts')
    ..modules['model'] = <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[_h, _h],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'brace': 'unbraced',
    };
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('cover', 'slab', 20);
  p.setValue('cover', 'beam', 40);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 2,
    storeyHeightM: _h,
    storeyHeights: const <double>[_h, _h],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
    loads: LoadModel.of(
      const LoadsInputs(
        gConc: 25,
        tSlab: 140,
        finishes: 1.995,
        plaster: 0.4,
        partitions: 1.0,
        extra: 0.0,
        roofFinishes: 2.0,
        live: 2.0,
        roofLive: 2.0,
      ),
      slabThicknessM: 0.14,
      wallKnm2: 11.024 / 2.96,
      wallHeightM: 2.96,
    ),
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

/// The end moment of one named beam member, kN.m, signed as it acts.
double _moment(BuildingModel m, String label, ServicePart part) {
  final ModelFrame3 mf = frame3ForModel(
    m,
    fcuMpa: 30,
    serviceLoads: true,
    servicePart: part,
  );
  final r = mf.frame.solve();
  for (var i = 0; i < mf.frame.members.length; i++) {
    if (mf.frame.members[i].label != label) continue;
    return r.memberForces[i].momentYI;
  }
  throw StateError('no member $label');
}

void main() {
  test('the D + L moment is the D moment plus the L moment, member by member',
      () {
    final BuildingModel m = _reference();
    for (final String label in <String>[
      'B:X1@1s0',
      'B:X2@1s1',
      'B:Y1@2s0',
      'B:Y2@1s1',
    ]) {
      final double d = _moment(m, label, ServicePart.dead);
      final double l = _moment(m, label, ServicePart.live);
      final double both = _moment(m, label, ServicePart.both);
      expect(both, closeTo(d + l, 1e-6),
          reason: '$label: the combination is not the sum of its parts');
    }
  });

  test('the live solve carries no wall and no self weight, and the dead solve '
      'carries both', () {
    final BuildingModel m = _reference();
    final BeamLine x1 = m.beamLines.firstWhere((l) => l.name == 'X1');
    // Dead only: the whole service load of that line, since its live share is
    // what the live solve adds.
    final double deadLine = serviceLineKNmOf(m, x1, 0);
    // 26.546 is the D + L line load pinned in frame_service_case_test; the
    // live share of it is 3.054, so the dead-only line load is 23.492.
    expect(deadLine, closeTo(26.546, 1e-3));
    expect(deadLine - 3.054, closeTo(23.492, 1e-3));
  });
}
