// The frame now hands out each beam's own end moment, and this test is what
// says the hand-off is real.
//
// Before this, `memberForces` was read in one place - `jointMoments`, which
// resolves every member onto the nodes for the columns - and no member carried
// a name, so a beam's design could not ask the frame for anything. It is sized
// on a continuous-beam gravity solve in beam_loads.dart, and the frame it
// stands in was invisible to it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model() {
  final Project project = Project(name: 'beam frame moment');
  project.put(StorageKey.slabFcu, 30);
  project.put(StorageKey.slabFy, 400);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('every beam is named, and the frame reports its moment', () {
    final Frame3Envelope e = frame3Envelope(lateralCases: const [], _model(), fcuMpa: 30);
    expect(e.beamMoments, isNotEmpty,
        reason: 'no beam reached the envelope: the labels are not being read');
    for (final BeamEnvelopeMoment b in e.beamMoments) {
      expect(b.label.startsWith('B:'), isTrue);
      expect(b.maxMomentKNm, greaterThan(0),
          reason: '${b.label}: a beam under gravity carries a moment');
    }
    // ignore: avoid_print
    print('beams ${e.beamMoments.length}, worst '
        '${e.beamMoments.map((b) => b.maxMomentKNm).reduce((a, b) => a > b ? a : b).toStringAsFixed(1)} kN.m');
  });

  test('a lateral case puts a moment on the beams the gravity case did not',
      () {
    final BuildingModel m = _model();
    final Frame3Envelope gravity = frame3Envelope(lateralCases: const [], m, fcuMpa: 30);
    final Frame3Envelope lateral = frame3Envelope(
      m,
      fcuMpa: 30,
      lateralCases: <LateralCase>[
        LateralCase(
          name: 'wind x',
          axis: 'x',
          storeyForcesKN: List<double>.filled(m.floors, 20),
        ),
      ],
    );
    final Map<String, double> g = <String, double>{
      for (final BeamEnvelopeMoment b in gravity.beamMoments)
        b.label: b.maxMomentKNm,
    };
    var changed = 0;
    for (final BeamEnvelopeMoment b in lateral.beamMoments) {
      final double? before = g[b.label];
      if (before != null && (b.maxMomentKNm - before).abs() > 0.5) changed++;
    }
    // ignore: avoid_print
    print('beams whose moment moved under the lateral case: $changed '
        'of ${lateral.beamMoments.length}');
    expect(changed, greaterThan(0),
        reason: 'the lateral case reached no beam: the wiring is not live');
  });
}
