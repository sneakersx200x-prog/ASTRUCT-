// What a wall takes of the storey shear, by its own stiffness.
//
// The numbers here are mechanics and the code's own sentences: ECP 201-2012
// 8-7-3-2-3 item 5 (p.138) divides the storey forces over the resisting elements
// by their actual stiffness, and 8-7-3-2-4 (p.138-139) amplifies by
// d = 1.0 + 0.6 (x / L_e). An equal share would drop the torsion, which is on
// the unsafe side by up to 1.6 at the edge of the plan.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/walls/lateral_share.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';

const double _fcu = 35;

void main() {
  test('two identical walls take half the force each', () {
    final LateralDivision? d = divideLateralForce(
      baseShearKN: 400,
      fcuMpa: _fcu,
      walls: const <LateralWall>[
        LateralWall(id: 'W1', thicknessMm: 200, lengthMm: 4000, heightMm: 3000),
        LateralWall(id: 'W2', thicknessMm: 200, lengthMm: 4000, heightMm: 3000),
      ],
    );
    expect(d, isNotNull);
    expect(d!.walls, hasLength(2));
    expect(d.walls[0].share, closeTo(0.5, 1e-9));
    expect(d.walls[0].qUKn, closeTo(200, 1e-6));
    expect(d.walls[1].qUKn, closeTo(200, 1e-6));
    // With no plan read, no wall carries a torsion factor - and the division
    // says so instead of carrying 1.0 as if it were computed.
    expect(d.torsionApplied, isFalse);
    expect(d.walls[0].amplification, isNull);
    expect(d.sumKN, closeTo(400, 1e-6));
  });

  test('a longer wall takes more, and the stiffnesses are not equal', () {
    final LateralDivision? d = divideLateralForce(
      baseShearKN: 400,
      fcuMpa: _fcu,
      walls: const <LateralWall>[
        LateralWall(id: 'W1', thicknessMm: 200, lengthMm: 4000, heightMm: 3000),
        LateralWall(id: 'W2', thicknessMm: 200, lengthMm: 2000, heightMm: 3000),
      ],
    );
    expect(d, isNotNull);
    final LateralShare a = d!.walls[0], b = d.walls[1];
    expect(a.stiffnessKnPerM, greaterThan(b.stiffnessKnPerM));
    expect(a.qUKn, greaterThan(b.qUKn));
    // I goes with L^3 and the shear term with L: four times the length is more
    // than four times the stiffness, and the share is not the length ratio.
    expect(a.stiffnessKnPerM / b.stiffnessKnPerM, greaterThan(4.0));
    expect(d.sumKN, closeTo(400, 1e-6));
  });

  test('the torsion of 8-7-3-2-4 is applied when the plan is read', () {
    // Two equal walls, 2 m either side of the centre of stiffness on a 12 m
    // plan: d = 1 + 0.6 (2/12) = 1.10, both sides, the same sign at every
    // storey.
    final LateralDivision? d = divideLateralForce(
      baseShearKN: 400,
      fcuMpa: _fcu,
      planExtentM: 12,
      centreM: 6,
      walls: const <LateralWall>[
        LateralWall(
          id: 'W1',
          thicknessMm: 200,
          lengthMm: 4000,
          heightMm: 3000,
          centrePerpM: 4,
        ),
        LateralWall(
          id: 'W2',
          thicknessMm: 200,
          lengthMm: 4000,
          heightMm: 3000,
          centrePerpM: 8,
        ),
      ],
    );
    expect(d, isNotNull);
    expect(d!.torsionApplied, isTrue);
    for (final LateralShare s in d.walls) {
      expect(s.amplification, closeTo(1.10, 1e-9));
      expect(s.qUKn, closeTo(220, 1e-6));
    }
    expect(worstAmplification(d), closeTo(1.10, 1e-9));
  });

  test('a missing number is not computed, and never a zero share', () {
    // No force.
    expect(
      divideLateralForce(
        baseShearKN: null,
        fcuMpa: _fcu,
        walls: const <LateralWall>[
          LateralWall(
              id: 'W1', thicknessMm: 200, lengthMm: 4000, heightMm: 3000),
        ],
      ),
      isNull,
    );
    // No concrete grade.
    expect(
      divideLateralForce(
        baseShearKN: 400,
        walls: const <LateralWall>[
          LateralWall(
              id: 'W1', thicknessMm: 200, lengthMm: 4000, heightMm: 3000),
        ],
      ),
      isNull,
    );
    // One wall of two without a height: the whole division is refused, because
    // giving the other its share is the unsafe direction.
    expect(
      divideLateralForce(
        baseShearKN: 400,
        fcuMpa: _fcu,
        walls: const <LateralWall>[
          LateralWall(
              id: 'W1', thicknessMm: 200, lengthMm: 4000, heightMm: 3000),
          LateralWall(id: 'W2', thicknessMm: 200, lengthMm: 2000),
        ],
      ),
      isNull,
    );
  });

  test(
      'two walls of one plan share the base shear by stiffness, with the '
      'torsion of 8-7-3-2-4', () {
    // Two equal walls parallel to X, one at y = 0 and one at y = 6: the centre
    // of stiffness is y = 3, the plan's extent across the force is 6 m, so
    // d = 1 + 0.6 * 3/6 = 1.30 on both - the same sign at every storey.
    final Map<String, LateralShare> shares = wallShearShares(
      walls: const <WallNode>[
        WallNode(
            id: 'W1', x0: 0, y0: 0, x1: 4, y1: 0, thicknessM: 0.2, heightM: 3),
        WallNode(
            id: 'W2', x0: 0, y0: 6, x1: 4, y1: 6, thicknessM: 0.2, heightM: 3),
      ],
      storeyShearKN: const <int, double>{0: 400},
      fcuMpa: _fcu,
    );
    expect(shares.keys, containsAll(<String>['W1', 'W2']));
    expect(shares['W1']!.share, closeTo(0.5, 1e-9));
    expect(shares['W1']!.amplification, closeTo(1.30, 1e-9));
    expect(shares['W1']!.qUKn, closeTo(260, 1e-6));
    expect(shares['W2']!.qUKn, closeTo(260, 1e-6));
  });

  test('a wall across the force is not in that direction\'s division', () {
    final Map<String, LateralShare> shares = wallShearShares(
      walls: const <WallNode>[
        WallNode(
            id: 'WX', x0: 0, y0: 0, x1: 4, y1: 0, thicknessM: 0.2, heightM: 3),
        WallNode(
            id: 'WY', x0: 0, y0: 0, x1: 0, y1: 4, thicknessM: 0.2, heightM: 3),
      ],
      storeyShearKN: const <int, double>{0: 400},
      fcuMpa: _fcu,
    );
    // Each is alone in its own direction, so each takes the whole force of
    // that direction - not half of a force they share.
    expect(shares['WX']!.share, closeTo(1.0, 1e-9));
    expect(shares['WY']!.share, closeTo(1.0, 1e-9));
  });

  test('no base shear is no share, and never a share of zero', () {
    expect(
      wallShearShares(
        walls: const <WallNode>[
          WallNode(
              id: 'W1',
              x0: 0,
              y0: 0,
              x1: 4,
              y1: 0,
              thicknessM: 0.2,
              heightM: 3),
        ],
        storeyShearKN: const <int, double>{},
        fcuMpa: _fcu,
      ),
      isEmpty,
    );
  });

  test('a wall stated as outside the system is not given a share', () {
    final Map<String, LateralShare> shares = wallShearShares(
      walls: const <WallNode>[
        WallNode(
          id: 'W1',
          x0: 0,
          y0: 0,
          x1: 4,
          y1: 0,
          thicknessM: 0.2,
          heightM: 3,
          seismicWall: true,
        ),
        WallNode(
          id: 'W2',
          x0: 0,
          y0: 6,
          x1: 4,
          y1: 6,
          thicknessM: 0.2,
          heightM: 3,
          seismicWall: false,
        ),
      ],
      storeyShearKN: const <int, double>{0: 400},
      fcuMpa: _fcu,
    );
    expect(shares.containsKey('W1'), isTrue);
    expect(shares.containsKey('W2'), isFalse);
    expect(shares['W1']!.share, closeTo(1.0, 1e-9));
  });

  test('the bending-only stiffness is the one a hand check uses', () {
    final double? full = wallStiffnessKnPerM(
      fcuMpa: _fcu,
      thicknessMm: 200,
      lengthMm: 4000,
      heightMm: 3000,
    );
    final double? bending = bendingOnlyStiffnessKnPerM(
      fcuMpa: _fcu,
      thicknessMm: 200,
      lengthMm: 4000,
      heightMm: 3000,
    );
    expect(full, isNotNull);
    expect(bending, isNotNull);
    // Shear flexibility makes the real wall softer than the bending formula, so
    // the full stiffness is the smaller of the two.
    expect(full, lessThan(bending!));
    // E = 4400 sqrt(35) = 26031 MPa; I = 200 * 4000^3 / 12 = 1.0667e12 mm4;
    // 3EI/H^3 = 3 * 26031 * 1.0667e12 / 2.7e10 = 3.085e6 N/mm, and 1 N/mm is
    // 1 kN/m - a 4 m wall is a very stiff thing in its own plane, which is why
    // one wall takes most of a storey and a column takes almost none.
    expect(bending, closeTo(3.085e6, 2.0e3));
    // The full stiffness is under the bending one, because the shear
    // flexibility adds to it - and for a squat wall (H/L = 0.75) it adds
    // almost as much again: 1/K = 3.24e-7 + 3.60e-7 mm/N, so K is 0.47 of the
    // bending-only number. A hand check that uses 3EI/H^3 alone is on the stiff
    // side, and stiffness is what hands a wall its force.
    expect(full! / bending, closeTo(0.474, 0.005));
  });
}
