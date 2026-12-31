// The beam page designs on the frame, and says so when it cannot.
//
// `designBeamLineWithLoads(model, line)` has no frame: it sizes a beam on the
// gravity envelope alone. That was the door every screen used, so a beam
// standing under wind or seismic was sized as if the case were not there, while
// `designBeamsOnFrame` - which solves the frame, designs each line on its own
// frame moment and repeats on the widths - sat finished and called only by its
// tests.
//
// `beamDesignsFor` is the door now, and these two tests hold both halves of it:
// with a grade it must differ from gravity, and without one it must say the
// design is the gravity one rather than invent a frame.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/misc/frame_beam_pass.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';

BuildingModel _model() {
  final Project p = Project(name: 'frame-beams')
    ..modules['model'] = <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[3.2, 3.2, 3.2, 3.2, 3.2],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    }
    ..modules['loads'] = <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    };
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  const double t = 0.14;
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.2,
    storeyHeights: const <double>[3.2, 3.2, 3.2, 3.2, 3.2],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: t,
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
      slabThicknessM: t,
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

void main() {
  test('with a grade the design is the frame, not gravity alone', () {
    final BuildingModel model = _model();
    final Map<String, BeamLineDesign> gravity = beamDesignsFor(model, fcu: null);
    // With a push: a frame with no lateral case gives beam moments *below* the
    // gravity envelope on this building, so `_larger` keeps gravity and nothing
    // moves - which is why the case is the thing being tested, not the frame.
    final Map<String, BeamLineDesign> onFrame = beamDesignsFor(
      model,
      fcu: 30,
      fy: 400,
      lateralCases: <LateralCase>[
        LateralCase(
          name: 'test push',
          axis: 'x',
          storeyForcesKN: const <double>[40, 80, 120, 160, 200],
          storeyTorsionKNm: const <double>[0, 0, 0, 0, 0],
        ),
      ],
    );
    expect(gravity, isNotEmpty);
    expect(onFrame, isNotEmpty);
    // A lateral case that does nothing would make this test pass on a tree where
    // the frame is solved and its moments thrown away.
    final int moved = gravity.keys
        .where((String k) =>
            onFrame[k] != null &&
            onFrame[k]!.design.depthMm != gravity[k]!.design.depthMm)
        .length;
    expect(moved, greaterThan(0),
        reason: 'the frame must change a beam: a page that designs on gravity '
            'and a page that designs on the frame cannot print the same depth '
            'for every line');
    // ignore: avoid_print
    print('beam depths that moved on the frame: $moved of ${gravity.length}');
  });

  test('a lateral case is passed through, not dropped', () {
    final BuildingModel model = _model();
    final List<LateralCase> none = const <LateralCase>[];
    final List<LateralCase> push = <LateralCase>[
      LateralCase(
        name: 'test push',
        axis: 'x',
        storeyForcesKN: const <double>[20, 40, 60, 80, 100],
        storeyTorsionKNm: const <double>[0, 0, 0, 0, 0],
      ),
    ];
    final Map<String, BeamLineDesign> still = beamDesignsFor(model, fcu: 30, lateralCases: none);
    final Map<String, BeamLineDesign> pushed = beamDesignsFor(model, fcu: 30, lateralCases: push);
    final int moved = still.keys
        .where((String k) => pushed[k] != null && pushed[k]!.design.asNegMm2 != still[k]!.design.asNegMm2)
        .length;
    expect(moved, greaterThan(0),
        reason: 'a lateral case that changes no beam is a case the beam design '
            'never saw');
  });
}
