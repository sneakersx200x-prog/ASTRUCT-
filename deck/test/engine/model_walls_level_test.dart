// The storey a wall stands on survives the trip from the row to the model.
//
// modelWalls built its WallNode without the level, so every wall a caller placed
// through it landed on the ground storey - and took the ground storey's shear,
// which is the largest one in the building.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_walls.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';

WallInput _row({required int level}) => WallInput(
  id: 'W$level',
  x0: 0,
  y0: 0,
  x1: 5,
  y1: 0,
  t: 250,
  height: 3200,
  level: level,
);

void main() {
  test('a wall on the third storey is a wall on the third storey', () {
    final List<WallNode>? walls = modelWalls(<WallInput>[
      _row(level: 0),
      _row(level: 2),
    ]);
    expect(walls, isNotNull);
    expect(walls!.map((WallNode w) => w.level).toList(), <int>[0, 2]);
  });

  test('a wall with no place is still not a wall', () {
    // The level is carried, and carrying it does not make an unplaced row
    // placeable: a wall with no coordinates is not in the model.
    expect(
      modelWalls(<WallInput>[const WallInput(id: 'W', t: 250, height: 3200)]),
      isNull,
    );
  });
}
