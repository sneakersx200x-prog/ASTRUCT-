// cl. 6-1(ي), p.6-1 and 6-2: an analysis by finite elements, by any numerical
// method or by the theory of elasticity takes the effect of cracking through
// effective second moments of area.
//
// The engine had no factor at all: both frames solved on the gross section, and
// the one factor it did carry was a wall's 0.5, written into the code with a
// comment saying no clause gave it. So a cracked wall and an uncracked column
// stood in one comparison.
//
// These are the guards. Each one pins a number the factor moves, so a factor
// that stops reaching the frame - or a factor quietly changed - goes red here
// rather than in a design table nobody re-reads.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/frame/stiffness_factors.dart';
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
import 'package:astruct/engine/input/project/storage_keys.dart';

const double _h = 3.2;

/// The reference building: 3 x 2 bays, five storeys, 500 mm columns, fcu 30.
(Project, BuildingModel) _reference() {
  final Project p = Project(name: 'stiffness')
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
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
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
  test('the clause\'s two sets, and the one number a beam has', () {
    // cl. 6-1(ي): 0.5 for a cracked column, 0.35 for a cracked wall.
    expect(StiffnessFactors.cracked.column, 0.5);
    expect(StiffnessFactors.cracked.wall, 0.35);
    // 0.7 and 0.7 for the uncracked exception.
    expect(StiffnessFactors.uncracked.column, 0.7);
    expect(StiffnessFactors.uncracked.wall, 0.7);
    // One number for a beam: the clause prints no second one.
    expect(StiffnessFactors.beam, 0.5);
    // A flat slab is 0.25 in the clause and is deliberately not a field: no
    // member of either frame is a flat slab, so there is nothing to multiply.
    // If a slab ever enters a frame, this file is where its factor belongs.
  });

  test('the project chooses the set, and absence is the cracked one', () {
    final (Project p, BuildingModel model) = _reference();
    // Nobody said: the clause's own case, because the analysis is asked to take
    // cracking into account and a building being designed is cracked in service.
    expect(stiffnessOf(null), same(StiffnessFactors.cracked));
    expect(stiffnessOf(p), same(StiffnessFactors.cracked));
    p.put(StorageKey.frameStiffness, 1);
    expect(stiffnessOf(p), same(StiffnessFactors.cracked));
    p.put(StorageKey.frameStiffness, 2);
    expect(stiffnessOf(p), same(StiffnessFactors.uncracked));

    // And the choice reaches the config every column path reads, not only the
    // frame: one choice, three paths.
    final cfg = columnsConfigOf(model: model, project: p, fcu: 30, fy: 400);
    expect(cfg.stiffness, same(StiffnessFactors.uncracked));
    p.put(StorageKey.frameStiffness, 1);
    expect(
      columnsConfigOf(model: model, project: p, fcu: 30, fy: 400).stiffness,
      same(StiffnessFactors.cracked),
    );
  });

  test('the factor reaches the space frame, and the moment is the cracked '
      'one', () {
    final (Project p, BuildingModel model) = _reference();
    final LateralCases lc = lateralCasesOf(p);
    double momentFor(StiffnessFactors s) {
      final Frame3Envelope env = frame3Envelope(
        model,
        fcuMpa: 30,
        fcuForBeams: 30,
        fyForBeams: 400,
        lateralCases: lc.cases,
        stiffness: s,
      );
      return env.moments
          .firstWhere((m) => m.columnId == 'C5' && m.storey == 1)
          .momentXKNm;
    }

    // C5 at the bottom storey, the column the seismic case governs. Two sets,
    // two numbers: 0.5 I_g against 0.7 I_g. A factor that stopped reaching the
    // solver would print the same number twice and this line would go red.
    expect(momentFor(StiffnessFactors.cracked).toStringAsFixed(2), '198.20');
    expect(momentFor(StiffnessFactors.uncracked).toStringAsFixed(2), '200.04');
  });

  test('the factor reaches the plane frame too', () {
    final (Project p, BuildingModel model) = _reference();
    double topFor(StiffnessFactors s) {
      final f = solveLineFrameEnveloped(
        model,
        model.beamLines.first,
        fcu: 30,
        fy: 400,
        stiffness: s,
      );
      return f!.columnTopMomentEnvelopeKNm;
    }

    // The other frame the column design reads. It carries its own inertias, so
    // it carries its own guard: 0.5 against 0.7 on the same line.
    expect(topFor(StiffnessFactors.cracked).toStringAsFixed(2), '59.47');
    expect(topFor(StiffnessFactors.uncracked).toStringAsFixed(2), '62.14');
  });

  test('the plane frame solves on the concrete\'s modulus, not on a constant',
      () {
    // E = 4700 sqrt(f_cu) in MPa, carried in kN/m2. The frame used to hold
    // 30000.0 here - 30 MPa, about 850 times under the real modulus - and it
    // cancelled out only because every member was given the same one. The
    // number is pinned because nothing else in a uniform frame can see it.
    expect(concreteModulusKNm2(30).toStringAsFixed(2), '25742960.20');
    expect(concreteModulusKNm2(25).toStringAsFixed(2), '23500000.00');
  });

  test('a frame with no grade is refused, not solved on a default', () {
    final (Project _, BuildingModel model) = _reference();
    // solveLineFrameEnveloped takes the grade; with none it has no modulus and
    // returns no frame, and the column under it is refused by name upstream.
    expect(
      solveLineFrameEnveloped(model, model.beamLines.first),
      isNull,
    );
  });
}
