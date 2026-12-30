// The frame is solved on the width the design reached, not on the width the
// model started from.
//
// The loop's own evidence: a building whose lines start narrower than the
// design's own web floor lets them be built (0.30 h) settles on the wider web,
// and the frame is solved again with it. A cap that is too small says so
// by name instead of handing back the last pass's numbers, and a width that
// never settles stops at the cap rather than spinning.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/misc/frame_beam_pass.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model() {
  final Project project = Project(name: 'frame width loop');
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
  test('the width the design reaches is the width the frame is solved with',
      () {
    final BuildingModel m = _model();
    // Every line starts at 200 mm: narrower than the code floor for its depth,
    // so the design has to widen it and the frame has to see the wider web.
    final Map<String, int> start = <String, int>{
      for (final BeamLine l in m.beamLines) l.name: 200,
    };
    final FrameBeamPass p = designBeamsOnFrame(
      m,
      fcuMpa: 30,
      startWidthsMm: start,
    );

    expect(p.converged, isTrue, reason: 'the widths did not settle');
    expect(p.passes, greaterThanOrEqualTo(2),
        reason: 'the start width is not the width the design reaches, so one '
            'pass cannot be the answer');
    // The widths it reports are the widths its own designs reached: that is
    // what "settled" means here.
    for (final MapEntry<String, BeamLineDesign> e in p.designs.entries) {
      expect(p.widthsMm[e.key], e.value.design.widthMm.round(),
          reason: '${e.key}: solved at ${p.widthsMm[e.key]} mm, designed at '
              '${e.value.design.widthMm} mm');
    }
    // And the frame really was solved on them: solving again with the same
    // widths reproduces the moments this pass reports, and the start widths do
    // not.
    final Frame3Envelope again = frame3Envelope(
      m,
      fcuMpa: 30,
      beamWidthMmByLine: p.widthsMm,
      lateralCases: const <LateralCase>[],
    );
    final Frame3Envelope atStart = frame3Envelope(
      m,
      fcuMpa: 30,
      beamWidthMmByLine: start,
      lateralCases: const <LateralCase>[],
    );
    double worst(Frame3Envelope e) => e.beamMoments
        .map((BeamEnvelopeMoment b) => b.maxMomentKNm)
        .reduce((double a, double b) => a > b ? a : b);
    expect(worst(again), closeTo(worst(p.envelope), 1e-6));
    expect(worst(atStart), isNot(closeTo(worst(p.envelope), 1e-3)),
        reason: 'the width never changed the moments, so the loop proves '
            'nothing on this model');
  });

  test('one pass is not a design: it is refused by name', () {
    final BuildingModel m = _model();
    final Map<String, int> start = <String, int>{
      for (final BeamLine l in m.beamLines) l.name: 200,
    };
    final FrameBeamPass p = designBeamsOnFrame(
      m,
      fcuMpa: 30,
      maxPasses: 1,
      startWidthsMm: start,
    );
    expect(p.converged, isFalse);
    expect(p.refusalKey, kFrameWidthNotConverged);
    expect(p.passes, 1);
  });

  test('a width that never settles stops at the cap, not in a spin', () {
    final BuildingModel m = _model();
    // Two widths that point at each other: every pass lands on the other one,
    // so no number of passes settles it and the cap has to stop the loop.
    var calls = 0;
    final int lines = m.beamLines.length;
    final FrameBeamPass p = designBeamsOnFrame(
      m,
      fcuMpa: 30,
      widthOf: (BeamLineDesign d) {
        final int pass = calls ~/ lines;
        calls++;
        return pass.isEven ? 240 : 300;
      },
    );
    expect(p.passes, kBeamFrameWidthPassCap);
    expect(p.converged, isFalse);
    expect(p.refusalKey, kFrameWidthNotConverged);
    expect(p.widthsMm, isNotEmpty,
        reason: 'the refusal still reports the widths it stopped on');
  });

  test('the beam is designed on the frame moment, not on gravity alone', () {
    final BuildingModel m = _model();
    // A wind case large enough that the frame's beam moment is the demand: on
    // gravity alone no line's steel moves, which is the defect this wiring
    // removes.
    final FrameBeamPass p = designBeamsOnFrame(
      m,
      fcuMpa: 30,
      lateralCases: <LateralCase>[
        LateralCase(
          name: 'wind x',
          axis: 'x',
          storeyForcesKN: List<double>.filled(m.floors, 60),
        ),
      ],
    );
    expect(p.converged, isTrue);
    var differs = 0;
    for (final BeamLine l in m.beamLines) {
      final BeamLineDesign? gravity =
          designBeamLineWithLoads(m, l, fcu: 30, fy: null);
      final BeamLineDesign? onFrame = p.designs[l.name];
      if (gravity == null || onFrame == null) continue;
      final double g = gravity.design.asNegMm2 + gravity.design.asPosMm2;
      final double f = onFrame.design.asNegMm2 + onFrame.design.asPosMm2;
      if ((f - g).abs() > 1e-6) differs++;
    }
    expect(differs, greaterThan(0),
        reason: 'no line changed its steel when the frame moment arrived, so '
            'the moment is not reaching the design');
  });
}
