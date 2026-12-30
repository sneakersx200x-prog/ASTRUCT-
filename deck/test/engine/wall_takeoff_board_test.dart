// The drawn walls reach the bill: each wall is a line, and the door in it is
// taken out of that wall's own line.
//
// The old path measured the perimeter and took the openings as a percentage,
// because the workbook had no drawing. A wall that is drawn has a door at
// 1.40 m, and a percentage of the wall is a number about no door.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/quantities/wall_takeoff.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';

void main() {
  const BrickType brick = BrickType.red25x12x6;

  test('a drawn wall is its own length, and its door comes out of it', () {
    final WallTakeoff t = wallTakeoffOf(
      walls: drawnWallsOf(
        <({String id, double lengthM, double heightM, double thicknessM})>[
          (id: 'w1', lengthM: 6.0, heightM: 3.0, thicknessM: 0.25),
        ],
        <
            ({
              String id,
              String wallId,
              double fromM,
              double widthM,
              double heightM,
              double sillM,
            })
        >[
          (
            id: 'd1',
            wallId: 'w1',
            fromM: 2.0,
            widthM: 1.4,
            heightM: 2.1,
            sillM: 0,
          ),
        ],
        brick: brick,
      ),
      brick: brick,
    );

    expect(t.rows.length, 1);
    final WallTakeoffRow r = t.rows.single;
    expect(r.source, 'drawn');
    expect(r.lengthM, 6.0);
    expect(r.grossAreaM2, closeTo(18.0, 1e-9));
    // The door is 1.40 x 2.10, and it is the door's own size - not 10% of the
    // wall, which is 1.80 and belongs to no door.
    expect(r.openingAreaM2, closeTo(1.4 * 2.1, 1e-9));
    expect(r.netAreaM2, closeTo(18.0 - 1.4 * 2.1, 1e-9));
    expect(t.problems, isEmpty);
  });

  test('the brick the project states is the brick the wall is counted in', () {
    final WallTakeoff t = wallTakeoffOf(
      walls: drawnWallsOf(
        <({String id, double lengthM, double heightM, double thicknessM})>[
          // The row was drawn at 250 mm; the block the project states is 200.
          (id: 'w1', lengthM: 4.0, heightM: 2.5, thicknessM: 0.25),
        ],
        const <
            ({
              String id,
              String wallId,
              double fromM,
              double widthM,
              double heightM,
              double sillM,
            })
        >[],
        brick: brick,
      ),
      brick: brick,
    );
    expect(t.rows.single.thicknessM, closeTo(brick.widthMm / 1000, 1e-9));
    expect(t.bricks, greaterThan(0));
    expect(t.rows.single.weightKN, isNotNull);
  });

  test('an opening in another wall is named, and not deducted', () {
    final WallTakeoff t = wallTakeoffOf(
      walls: drawnWallsOf(
        <({String id, double lengthM, double heightM, double thicknessM})>[
          (id: 'w1', lengthM: 4.0, heightM: 2.5, thicknessM: 0.2),
          (id: 'w2', lengthM: 3.0, heightM: 2.5, thicknessM: 0.2),
        ],
        <
            ({
              String id,
              String wallId,
              double fromM,
              double widthM,
              double heightM,
              double sillM,
            })
        >[
          // Past the end of its wall: a mistake to fix, not a hole.
          (
            id: 'd9',
            wallId: 'w1',
            fromM: 3.5,
            widthM: 1.0,
            heightM: 2.1,
            sillM: 0,
          ),
        ],
        brick: brick,
      ),
      brick: brick,
    );
    expect(t.problems, hasLength(1));
    expect(t.rows.firstWhere((WallTakeoffRow r) => r.wallId == 'w1').netAreaM2,
        closeTo(10.0, 1e-9),
        reason: 'the hole outside the wall was deducted anyway');
  });

  test('the bill carries a masonry section, and its total is the walls', () {
    final WallTakeoff t = wallTakeoffOf(
      walls: drawnWallsOf(
        <({String id, double lengthM, double heightM, double thicknessM})>[
          (id: 'w1', lengthM: 6.0, heightM: 3.0, thicknessM: 0.25),
          (id: 'w2', lengthM: 4.0, heightM: 3.0, thicknessM: 0.25),
        ],
        <
            ({
              String id,
              String wallId,
              double fromM,
              double widthM,
              double heightM,
              double sillM,
            })
        >[
          (
            id: 'd1',
            wallId: 'w1',
            fromM: 1.0,
            widthM: 1.4,
            heightM: 2.1,
            sillM: 0,
          ),
        ],
        brick: brick,
      ),
      brick: brick,
    );

    final QuantitySection? section = masonrySectionOf(t);
    expect(section, isNotNull);
    expect(section!.id, 'masonry');

    final QuantityLine total =
        section.lines.firstWhere((QuantityLine l) => l.isTotal);
    expect(total.amount, closeTo(t.netAreaM2, 1e-9));
    // Two walls, so two wall lines - one per wall, not one for the building.
    expect(
      section.lines.where((QuantityLine l) => l.id.startsWith('wall_')).length,
      2,
    );
    // Every line carries its own source: the two measures are never summed
    // into a number with no provenance.
    for (final QuantityLine l in section.parts) {
      expect(l.source, isNotEmpty);
    }
  });

  test('a project with no walls has no masonry section at all', () {
    expect(masonrySectionOf(null), isNull);
    expect(
      masonrySectionOf(
        wallTakeoffOf(
          walls: const <DrawnWall>[],
          brick: brick,
        ),
      ),
      isNull,
    );
  });
}
