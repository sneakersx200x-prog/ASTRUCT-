// The torsional moment reaches the columns, and it arrives whole.
//
// Two columns, equal stiffness, three metres either side of the centre, a
// hundred kNm between them: each takes 16.67 kN, and 16.67 x 3 twice is the
// hundred that was applied. The share is not equal over the plan - it is by
// stiffness and by distance - and the sum of the moments is the check that says
// the distribution did not lose or invent anything.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/torsion_shares.dart';

void main() {
  test('two symmetric columns split a torsional moment and return it whole', () {
    final f = torsionalShares(
      stiffness: const [1, 1],
      positionsM: const [3, -3],
      torsionKNm: 100,
    );
    expect(f[0], closeTo(16.6667, 0.001));
    expect(f[1], closeTo(-16.6667, 0.001));
    expect(f[0] * 3 + f[1] * -3, closeTo(100, 0.001));
  });

  test('the stiffer column takes more, and the moment still comes back', () {
    final f = torsionalShares(
      stiffness: const [3, 1],
      positionsM: const [2, -2],
      torsionKNm: 80,
    );
    // Hand check: the centre of rigidity is at (3x2 + 1x-2)/4 = 1 m, so the
    // arms are 1 m and -3 m and the polar term is 3x1 + 1x9 = 12. The stiff
    // column takes 80x3x1/12 = 20 kN and the other 80x1x-3/12 = -20 kN, and
    // 20x2 + -20x-2 is the 80 that was applied. The shares are equal here and
    // the signs are not: that is the lever arm, not the stiffness.
    expect(f[0], closeTo(20, 1e-9));
    expect(f[1], closeTo(-20, 1e-9));
    expect(f[0] * 2 + f[1] * -2, closeTo(80, 1e-9));
  });

  test('a column on the centre of rigidity takes none of it', () {
    final f = torsionalShares(
      stiffness: const [1, 1, 1],
      positionsM: const [-4, 0, 4],
      torsionKNm: 60,
    );
    expect(f[1], closeTo(0, 1e-12));
    expect(f[0] * -4 + f[2] * 4, closeTo(60, 1e-9));
  });

  test('a storey with no lever arm refuses rather than returning zeros', () {
    expect(
      () => torsionalShares(
        stiffness: const [1, 1],
        positionsM: const [0, 0],
        torsionKNm: 50,
      ),
      throwsArgumentError,
    );
  });
}
