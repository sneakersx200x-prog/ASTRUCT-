// A wall whose coordinate is not a number does not enter the model, and the
// page does not then claim the building has no walls.
//
// The editor checks this before the model (plan_source.dart:244-249), which is
// a courtesy to the reader and not the gate: an import, a saved project, a
// fixture or a generated model never passes through the editor. The gate is in
// model_walls.dart, where the model is built.
import 'package:astruct/engine/design/model/model_walls.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:flutter_test/flutter_test.dart';

WallInput _wall({required double x1}) => WallInput(
      id: 'W1',
      x0: 0,
      y0: 0,
      x1: x1,
      y1: 4,
      t: 200,
      height: 3000,
    );

void main() {
  test('a NaN coordinate keeps the wall out of the model', () {
    final List<WallNode>? bad =
        modelWalls(<WallInput>[_wall(x1: double.nan)]);
    expect(bad, anyOf(isNull, isEmpty),
        reason: 'a wall at an undefined place is not a wall in the model');
  });

  test('a finite wall still arrives', () {
    final List<WallNode>? good = modelWalls(<WallInput>[_wall(x1: 6)]);
    expect(good, isNotNull);
    expect(good, hasLength(1));
  });
}
