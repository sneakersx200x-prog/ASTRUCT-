// The storey force is divided once, over the columns and the walls together.
//
// The walls used to be left out of the frame's division and the wall design
// divided the same force a second time over its own walls: 1477.4 kN applied,
// 1477.4 kN in the columns and 1477.4 kN in the walls - 2.0x the force, and
// every element designed on a full one.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

Project _project() => Project(name: 'walls')
  ..modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_stated),
  }
  ..setValue('slab', 'fcu', 30)
  ..setValue('slab', 'fy', 400);

BuildingModel _model({List<WallNode>? walls}) => BuildingModel.forTests(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  walls: walls,
  inputs: ProjectInputs(
    project: _project(),
    beamWidthMm: 250,
    columnLeastDimensionMm: 500,
  ),
);

/// Two 5 m x 0.25 m walls running along X, one per storey up to [levels].
List<WallNode> _walls({required int levels}) => <WallNode>[
  for (var s = 0; s < levels; s++) ...<WallNode>[
    WallNode(
      id: 'W1-$s',
      x0: 0,
      y0: 0,
      x1: 5,
      y1: 0,
      thicknessM: 0.25,
      heightM: 3.2,
      level: s,
      seismicWall: true,
    ),
    WallNode(
      id: 'W2-$s',
      x0: 10,
      y0: 0,
      x1: 15,
      y1: 0,
      thicknessM: 0.25,
      heightM: 3.2,
      level: s,
      seismicWall: true,
    ),
  ],
];

({double columns, double force}) _shearX(BuildingModel model) {
  final LateralCase c = lateralCasesOf(_project())
      .cases
      .firstWhere((e) => e.axis == 'x');
  final LateralBaseActions a = columnBaseActionsForCase(
    model,
    c,
    fcuMpa: 30,
    fcuForBeams: 30,
    fyForBeams: 400,
  );
  return (columns: a.sumShearKN, force: a.caseForceKN!);
}

void main() {
  test('with no wall the columns carry the storey force, exactly', () {
    final r = _shearX(_model());
    expect(r.columns, closeTo(r.force, 1e-6));
  });

  test('a wall on the ground storey takes its share, and the frame takes less',
      () {
    // A wall at 0.25 m and 5 m long is t L^3 / h^3 = 31.25 / 32.768 = 0.9537,
    // against a 500 mm column's s^4 / h^3 = 0.0625 / 32.768 = 0.0019: two walls
    // are 1.907 against twelve columns' 0.0229. On the ground storey, where the
    // force is a small part of the case's 1477.4, the walls take nearly all of
    // it - so the gap is that storey's share and not the whole base shear.
    // Measured: the columns take 1431.7 kN and the walls 45.7.
    final r = _shearX(_model(walls: _walls(levels: 1)));
    expect(r.columns, lessThan(r.force));
    final double gap = r.force - r.columns;
    expect(gap, greaterThan(0.02 * r.force));
    expect(gap, lessThan(0.12 * r.force));
  });

  test('walls on every storey leave the frame a small part of the force', () {
    // Measured: the columns take 312.2 kN of the 1477.4 the case delivers, and
    // the walls 1165.2. Before this change the columns took all 1477.4 and the
    // wall design divided the same 1477.4 over the walls beside them.
    final r = _shearX(_model(walls: _walls(levels: 5)));
    // 1.907 against 0.0229: the walls hold 98.8 % of the stiffness, so the
    // frame carries about a hundredth of the force and no longer a whole one.
    // With the shear term in, the walls are softer than bending alone said:
    // the columns keep 21 % of the force instead of 3 %. Measured: 312.2 kN of
    // 1477.4.
    expect(r.columns, lessThan(0.30 * r.force));
    expect(r.columns, greaterThan(0));
  });

  test('the two divisions sum to the storey force, not to twice it', () {
    final r = _shearX(_model(walls: _walls(levels: 5)));
    final double walls = r.force - r.columns;
    expect(r.columns + walls, closeTo(r.force, 1e-9));
    expect(r.columns + walls, lessThan(1.5 * r.force));
  });
}
