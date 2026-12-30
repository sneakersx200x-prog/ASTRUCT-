// One input, one assumption: whether the footing is designed to resist moment.
//
// The engine carried two answers at once. The effective length read the
// project's `baseMomentDesigned` and took alpha = 10 at a base stated as not
// designed for moment; the space frame pinned every base whatever the project
// said, and the plane frame fixed every base. So a project that said its
// footings carry moment was designed on a pinned base and on a fixed one at the
// same time, and the bottom storey's column kept the full V h of a cantilever.
//
// Measured on the reference building with a seismic case: C8 at the first
// storey takes 62.50 kN of base shear, and 62.50 x 3.2 = 200.0 kN.m - the
// moment the record held. A fixed base halves it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/frame/joint_moments.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/misc/line_frame.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

const double _h = 3.2;

(Project, BuildingModel) _reference() {
  final Project p = Project(name: 'base')
    ..modules['model'] = <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[_h, _h, _h, _h, _h],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'brace': 'unbraced',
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
  final BuildingModel model = BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: _h,
    storeyHeights: const <double>[_h, _h, _h, _h, _h],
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
  const double area = 180;
  final double deadKN = 0.14 * 25 * area +
      (1.995 + 0.4 + 1.0) * area +
      93 * 0.25 * 0.5 * 25 +
      model.columns.length * 0.25 * _h * 25;
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(
      SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        soil: SoilClass.c,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.limited,
        storeys: <SeismicStorey>[
          for (var i = 0; i < 5; i++)
            SeismicStorey(
              heightM: _h,
              deadKN: i == 4
                  ? deadKN - 0.2 * (1.995 + 0.4 + 1.0) * area
                  : deadKN,
              liveKN: 2.0 * area,
              elasticDriftM: 0.004 + 0.001 * i,
            ),
        ],
        planLengthM: 15,
        planWidthM: 12,
        regularInPlan: true,
        regularInElevation: true,
        frictionCoefficient: 0.55,
        requiredOverturningFactor: 1.5,
        requiredSlidingFactor: 1.5,
      ),
    ),
  };
  return (p, model);
}

void main() {
  test('the base condition moves the moment from the top to the base, and the '
      'sum stays V h', () {
    // One storey force per level, so the column's share is deterministic and
    // the arithmetic can be read off the print. C8 takes 50.89 kN pinned and
    // 49.86 kN fixed of the 100 kN storey - the same order, because the flag
    // changes the base's rotation and not the frame's stiffness by much.
    final BuildingModel model = _reference().$2;
    const LateralCase push = LateralCase(
      name: 'push',
      axis: 'x',
      storeyForcesKN: <double>[100, 100, 100, 100, 100],
    );
    for (final bool fixed in <bool>[false, true]) {
      final ModelFrame3 probe =
          frame3ForModel(model, fcuMpa: 30, baseMomentDesigned: fixed);
      final ModelFrame3 built = frame3ForModel(
        model,
        fcuMpa: 30,
        baseMomentDesigned: fixed,
        loads: lateralLoads(model, probe, push, 1.0),
      );
      final Frame3Result r = built.frame.solve();
      final int mi = built.memberOfColumn[0][7];
      final Frame3MemberForces f = r.memberForces[mi];
      final double vh = f.shearYI.abs() * 3.2;
      // The member's two end moments add up to the shear times the height,
      // whichever end carries them: the flag moves the share, it does not
      // create or destroy a moment.
      expect((f.momentZI.abs() + f.momentZJ.abs()), closeTo(vh, 0.05),
          reason: 'fixed=$fixed: the two ends must sum to V h');
      if (!fixed) {
        // A pinned base carries no moment at all, so the top takes the whole
        // cantilever: 50.89 x 3.2 = 162.86.
        expect(f.momentZI.abs(), lessThan(1e-6));
        // The hand number, to the precision the hand carries: 50.89 x 3.2 is
        // 162.85 on the rounded shear and 162.87 on the engine's own, and the
        // identity above is what settles it. A string compared at two decimals
        // turned that third digit into a failure on a code that had not moved.
        expect(f.momentZJ.abs(), closeTo(162.86, 0.05));
      } else {
        // A fixed base takes the larger share: 112.01 at the base and 47.55 at
        // the top, and the top drops to 0.29 of the cantilever's 162.86.
        expect(f.momentZI.abs(), closeTo(112.01, 0.05));
        expect(f.momentZJ.abs(), closeTo(47.55, 0.05));
      }
    }
  });

  test('the record follows the same input, and the envelope changes with it',
      () {
    final (Project p, BuildingModel model) = _reference();
    final LateralCases lc = lateralCasesOf(p);
    final JointMoments pinned = jointMomentsOf(
      model,
      fcuMpa: 30,
      lateralCases: lc.cases,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    final JointMoments fixed = jointMomentsOf(
      model,
      fcuMpa: 30,
      lateralCases: lc.cases,
      fcuForBeams: 30,
      fyForBeams: 400,
      baseMomentDesigned: true,
    );
    final JointMoment? a = pinned.at('C8', 1);
    final JointMoment? b = fixed.at('C8', 1);
    expect(a, isNotNull);
    expect(b, isNotNull);
    expect(a!.mxKNm, closeTo(200.01, 0.05));
    expect(b!.mxKNm, closeTo(54.57, 0.05));
    // The envelope takes the largest case, so the drop is bigger than the
    // member's own: the case that governs this joint changes when the base is
    // held. That is why the two numbers are pinned and the ratio is not.
    expect(b.mxKNm, lessThan(a.mxKNm));
  });

  test('the plane frame reads the same input as the space frame', () {
    final (Project _, BuildingModel model) = _reference();
    final line = model.beamLines.first;
    final pinned = solveLineFrameEnveloped(model, line, fcu: 30, fy: 400);
    final fixed = solveLineFrameEnveloped(
      model,
      line,
      fcu: 30,
      fy: 400,
      baseMomentDesigned: true,
    );
    expect(pinned, isNotNull);
    expect(fixed, isNotNull);
    // A pinned base carries no base moment; a fixed one carries one. The plane
    // frame used to fix every base, which is why it and the space frame gave the
    // same column two different moments.
    expect(pinned!.columnBaseMomentsKNm.first.abs(), lessThan(1e-6));
    expect(fixed!.columnBaseMomentsKNm.first.abs(), greaterThan(1.0));
    // And the top rises when the base takes its share: a fixed column is
    // stiffer, so the joint hands it more of the beam's moment. Both numbers are
    // pinned so a change to the base condition shows on both ends at once.
    expect(pinned.columnTopMomentsKNm.first.abs(), closeTo(23.71, 0.05));
    expect(fixed.columnTopMomentsKNm.first.abs().toStringAsFixed(2), '27.52');
  });
}
