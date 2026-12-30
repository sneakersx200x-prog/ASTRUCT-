// A project with walls on its plan: the storey force is resisted once.
//
// This is the end-to-end version of walls_in_the_lateral_division_test: the
// model comes from the project through modelFor3D, the walls come from the plan
// rows, and the two divisions - the frame's column base shears and the wall
// engine's shares - are added up against the force the case delivers.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/design/walls/lateral_share.dart' show LateralShare;
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';

const SeismicInput _seismic = SeismicInput(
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
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

Map<String, dynamic> _wall(String id, double x0, double x1, int level) =>
    <String, dynamic>{
      'id': id,
      'x0': x0,
      'y0': 0.0,
      'x1': x1,
      'y1': 0.0,
      't': 250,
      'h': 3200,
      'level': level,
    };

Project _project({required bool withWalls}) => Project(
  name: 'walls',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 3,
      'storeyHeights': <double>[3.2, 3.2, 3.2],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 400, 't': 140},
    'loads': <String, dynamic>{
      'finishes': 1.5,
      'plaster': 0.5,
      'partitions': 0.5,
      'extra': 0.5,
      'live': 2.0,
      'gConc': 25.0,
    },
    if (withWalls)
      'walls': <String, dynamic>{
        'rows': <Map<String, dynamic>>[
          for (var s = 0; s < 3; s++) ...<Map<String, dynamic>>[
            _wall('W1-$s', 0, 5, s),
            _wall('W2-$s', 10, 15, s),
          ],
        ],
        // The engineer declares both walls part of the resisting system. A wall
        // the project does not declare is in the building and not in the
        // analysis, and the frame carries the whole force.
        'loads': <String, dynamic>{
          for (var s = 0; s < 3; s++) ...<String, dynamic>{
            'W1-$s': <String, dynamic>{'seismic': true},
            'W2-$s': <String, dynamic>{'seismic': true},
          },
        },
      },
    kSeismicModule: <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_seismic),
    },
  },
);

void main() {
  test('the plan rows reach the model as walls, with their storeys', () {
    final Project walled = _project(withWalls: true);
    final List<WallNode>? walls = wallsOf(planSourceOf(walled));
    expect(walls, isNotNull);
    expect(walls!.length, 6, reason: 'two walls on each of three storeys');
    expect(walls.map((WallNode w) => w.level).toSet(), <int>{0, 1, 2});
    expect(walls.first.thicknessM, closeTo(0.25, 1e-12));
    // And a project with no wall rows has no walls, not a wall of zero.
    expect(wallsOf(planSourceOf(_project(withWalls: false))), isNull);
  });

  test('the walls the plan gives carry a share of the storey force', () {
    final Project walled = _project(withWalls: true);
    final List<WallNode> walls = wallsWithTheirSeismicFlag(
      walled,
      wallsOf(planSourceOf(walled)),
    )!;
    // The declaration reaches the node, and it is the project's answer, not a
    // default the builder made up.
    expect(walls.every((WallNode w) => w.seismicWall == true), isTrue);
    BuildingModel model({List<WallNode>? withWalls}) => BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      storeyHeightM: 3.2,
      storeyHeights: const <double>[3.2, 3.2, 3.2],
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
      walls: withWalls,
      inputs: ProjectInputs(
        project: walled,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );

    final LateralCase c = lateralCasesOf(walled)
        .cases
        .firstWhere((e) => e.axis == 'x');
    double columns(BuildingModel m) => columnBaseActionsForCase(
      m,
      c,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    ).sumShearKN;

    final double force = c.storeyForcesKN.fold(0.0, (a, b) => a + b);
    final double bare = columns(model());
    final double walled_ = columns(model(withWalls: walls));
    expect(bare, closeTo(force, 1e-6));
    // Measured on this project: the case delivers 1126.3 kN, the columns take
    // all of it with no wall (1126.3) and 37.3 kN with the plan's six walls
    // (3.3 %); the walls are 2 x 0.25 x 5^3 / 3.2^3 = 1.907 against twelve
    // columns' 0.0229 on every storey.
    expect(walled_, lessThan(0.30 * force));
    expect(walled_, greaterThan(0));

    // And the gate: the same six walls with nothing declared leave the frame
    // the whole force, and the model says so by giving no wall a share.
    final List<WallNode> undeclared = walls!
        .map((WallNode w) => w.withLoads(seismicWall: false))
        .toList();
    expect(columns(model(withWalls: undeclared)), closeTo(force, 1e-6));
  });
}

/// The walled project, for a one-off measurement print.
Project walledProjectForPrint() => _project(withWalls: true);
