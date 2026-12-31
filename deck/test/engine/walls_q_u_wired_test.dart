// The wall's share of the storey shear, from a project that has a seismic run:
// one number, computed, with the clause it came from.
//
// The plan here is the one the seismic input states - 24 m by 14 m, five
// storeys of 3.2 m - and the walls are the two that resist each direction, one
// at each face. That is the symmetric case, so the numbers can be checked by
// hand: half the force each, and the torsion of 8-7-3-2-4 at the face of the
// plan where |x| = L_e / 2.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/walls/lateral_share.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(
        heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  final Project p = Project(name: 'walls-q-u')
    ..modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_stated),
    };
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);

  // Four walls: two along X at the two faces in y, two along Y at the two faces
  // in x. 200 mm thick, 3.2 m high.
  const List<WallNode> walls = <WallNode>[
    WallNode(
        id: 'W1', x0: 0, y0: 0, x1: 24, y1: 0, thicknessM: 0.2, heightM: 3.2),
    WallNode(
        id: 'W2', x0: 0, y0: 14, x1: 24, y1: 14, thicknessM: 0.2, heightM: 3.2),
    WallNode(
        id: 'W3', x0: 0, y0: 0, x1: 0, y1: 14, thicknessM: 0.2, heightM: 3.2),
    WallNode(
        id: 'W4', x0: 24, y0: 0, x1: 24, y1: 14, thicknessM: 0.2, heightM: 3.2),
  ];

  test(
      'the project has a base shear, and every wall takes a computed share of '
      'it', () {
    final double? vb = designBaseShearKNOf(p);
    expect(vb, isNotNull, reason: 'the seismic run was refused');
    // ignore: avoid_print
    print('V_b = ${vb!.toStringAsFixed(2)} kN');

    final Map<int, double> storeys = storeyShearKNOf(p);
    expect(storeys, isNotEmpty);
    expect(storeys[0], closeTo(vb, 1e-6));
    final Map<String, LateralShare> shares = wallShearShares(
      walls: walls,
      storeyShearKN: storeys,
      fcuMpa: 30,
    );
    expect(shares.keys, containsAll(<String>['W1', 'W2', 'W3', 'W4']));

    for (final String id in <String>['W1', 'W2', 'W3', 'W4']) {
      final LateralShare s = shares[id]!;
      // ignore: avoid_print
      print('$id: K = ${s.stiffnessKnPerM.toStringAsFixed(0)} kN/m, '
          '${(s.share * 100).toStringAsFixed(1)} %, '
          'd = ${s.amplification!.toStringAsFixed(2)}, '
          'Q_u = ${s.qUKn.toStringAsFixed(1)} kN');
      // Two equal walls in each direction, at the faces of the plan: half the
      // force each, amplified by 1 + 0.6 (L_e / 2) / L_e = 1.30.
      expect(s.share, closeTo(0.5, 1e-9));
      expect(s.amplification, closeTo(1.30, 1e-9));
      expect(s.qUKn, closeTo(0.65 * vb, 1e-6));
    }
    // The two directions are two divisions of the same force, not one division
    // of twice it: four walls at 0.65 V_b each is 2.6 V_b over two directions,
    // which is 1.3 V_b a direction.
    final double sum =
        shares.values.fold<double>(0, (double a, LateralShare s) => a + s.qUKn);
    expect(sum, closeTo(2.6 * vb, 1e-6));
  });

  test(
      'a wall on the fifth storey takes the fifth storey\'s shear, not the '
      'ground storey\'s', () {
    final Map<int, double> storeys = storeyShearKNOf(p);
    expect(storeys.length, 5);
    const List<WallNode> twoLevels = <WallNode>[
      WallNode(
          id: 'W1', x0: 0, y0: 0, x1: 24, y1: 0, thicknessM: 0.2, heightM: 3.2),
      WallNode(
          id: 'W2',
          x0: 0,
          y0: 14,
          x1: 24,
          y1: 14,
          thicknessM: 0.2,
          heightM: 3.2),
      WallNode(
          id: 'W5',
          x0: 0,
          y0: 0,
          x1: 24,
          y1: 0,
          thicknessM: 0.2,
          heightM: 3.2,
          level: 4),
      WallNode(
          id: 'W6',
          x0: 0,
          y0: 14,
          x1: 24,
          y1: 14,
          thicknessM: 0.2,
          heightM: 3.2,
          level: 4),
    ];
    final Map<String, LateralShare> shares = wallShearShares(
      walls: twoLevels,
      storeyShearKN: storeys,
      fcuMpa: 30,
    );
    final LateralShare ground = shares['W1']!, top = shares['W5']!;
    expect(ground.level, 0);
    expect(top.level, 4);
    expect(ground.storeyShearKN, closeTo(storeys[0]!, 1e-6));
    expect(top.storeyShearKN, closeTo(storeys[4]!, 1e-6));
    // The top storey carries its own force only, so its wall takes far less -
    // and a design that gave it the ground storey's shear would be a design for
    // a building that does not exist.
    expect(top.qUKn, lessThan(ground.qUKn / 3));
    // ignore: avoid_print
    print('storey 1: V = ${storeys[0]!.toStringAsFixed(1)} kN, '
        'Q_u = ${ground.qUKn.toStringAsFixed(1)} kN');
    // ignore: avoid_print
    print('storey 5: V = ${storeys[4]!.toStringAsFixed(1)} kN, '
        'Q_u = ${top.qUKn.toStringAsFixed(1)} kN');
  });
}
