import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/wall_takeoff.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';

// A drawn wall is measured from its drawing: its length, its storey height, and
// its own openings at their own sizes. The percentage the old takeoff used stays
// for walls that are not drawn, and each row says which one it is.
void main() {
  const BrickType red = BrickType.red25x12x6;

  test('the wall is its own length and height, less its own openings', () {
    final WallTakeoff t = wallTakeoffOf(
      walls: const <DrawnWall>[
        DrawnWall(
          id: 'W1',
          lengthM: 5,
          heightM: 3.1,
          thicknessM: 0.12,
          openings: <DrawnOpening>[
            DrawnOpening(id: 'O1', fromM: 1.0, widthM: 1.4, heightM: 1.2, sillM: 0.9),
            DrawnOpening(id: 'O2', fromM: 3.0, widthM: 0.8, heightM: 0.6, sillM: 1.6),
          ],
        ),
      ],
      brick: red,
    );
    final WallTakeoffRow row = t.rows.single;
    expect(row.source, 'drawn');
    expect(row.grossAreaM2, closeTo(5 * 3.1, 1e-9));
    expect(row.openingAreaM2, closeTo(1.4 * 1.2 + 0.8 * 0.6, 1e-9));
    expect(row.netAreaM2, closeTo(15.5 - 2.16, 1e-9));
    expect(t.problems, isEmpty);
  });

  test('the thickness and the weight are the brick\'s, not a constant', () {
    const BrickType block = BrickType.solidCement20x10x6;
    final WallTakeoff withRed = wallTakeoffOf(
      walls: const <DrawnWall>[
        DrawnWall(id: 'W1', lengthM: 4, heightM: 3, thicknessM: 0.12),
      ],
      brick: red,
    );
    final WallTakeoff withBlock = wallTakeoffOf(
      walls: const <DrawnWall>[
        DrawnWall(id: 'W1', lengthM: 4, heightM: 3, thicknessM: 0.10),
      ],
      brick: block,
    );
    expect(withRed.rows.single.thicknessM, closeTo(0.120, 1e-9));
    expect(withBlock.rows.single.thicknessM, closeTo(0.100, 1e-9));
    expect(
      withRed.rows.single.weightKN,
      closeTo(4 * 3 * 0.12 * red.densityKnM3, 1e-6),
      reason: 'the wall carries its own brick\'s weight',
    );
    expect(withBlock.rows.single.weightKN, isNot(withRed.rows.single.weightKN));
  });

  test('an opening outside its wall is named, and taken off no area', () {
    final WallTakeoff t = wallTakeoffOf(
      walls: const <DrawnWall>[
        DrawnWall(
          id: 'W1',
          lengthM: 3,
          heightM: 3,
          thicknessM: 0.12,
          openings: <DrawnOpening>[
            DrawnOpening(id: 'O1', fromM: 2.5, widthM: 1.4, heightM: 1.2),
            DrawnOpening(id: 'O2', fromM: 0.5, widthM: 0.9, heightM: 1.0),
          ],
        ),
      ],
      brick: red,
    );
    expect(t.rows.single.openingAreaM2, closeTo(0.9, 1e-9),
        reason: 'only the opening that is inside the wall is deducted');
    expect(t.problems, hasLength(1));
    expect(t.problems.single, contains('W1/O1'));
    expect(t.problems.single, contains('past the end'));
  });

  test('a wall that is not drawn says so, and is never read as a drawing', () {
    final WallTakeoffRow row = percentageWallRow(
      id: 'perimeter',
      perimeterM: 40,
      heightM: 3,
      thicknessM: 0.12,
      openingsPercent: 12.5,
      brick: red,
    );
    expect(row.source, 'percentage');
    expect(row.openingAreaM2, closeTo(40 * 3 * 0.125, 1e-9));
    expect(row.notes.join(' '), contains('not drawn'));
  });

  test('drawn and percentage are two rows, never one sum with no source', () {
    final WallTakeoff drawn = wallTakeoffOf(
      walls: const <DrawnWall>[
        DrawnWall(id: 'W1', lengthM: 5, heightM: 3, thicknessM: 0.12),
      ],
      brick: red,
    );
    final WallTakeoffRow pct = percentageWallRow(
      id: 'perimeter',
      perimeterM: 40,
      heightM: 3,
      thicknessM: 0.12,
      openingsPercent: 10,
      brick: red,
    );
    final WallTakeoff both = WallTakeoff(
      rows: <WallTakeoffRow>[...drawn.rows, pct],
      brick: red,
      problems: const <String>[],
    );
    expect(both.drawn, hasLength(1));
    expect(both.byPercentage, hasLength(1));
    expect(both.rows, hasLength(2));
  });
}
