// The cover verdict needs two legs, and the project already holds both.
//
// The sheet's cov_s is MAX(durability, fire). The fire leg comes from the table
// by the fire band; the durability leg comes from the cover card, which the
// project fills in from its exposure class. The slab engine had the first and
// was never handed the second, so the verdict read REVIEW on a project that had
// chosen its exposure - the comparison was not made, not passed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/results/check.dart';

SlabInputs _slab({double cover = 20, double? durability}) => SlabInputs(
  fcu: 30,
  fy: 400,
  cover: cover,
  barDiameter: 10,
  thickness: 140,
  durabilityCoverMm: durability,
);

Computed _row(SlabInputs d, String nameFragment) => d.results.firstWhere(
  (Computed c) => c.label.contains(nameFragment),
);

void main() {
  test('with no durability leg the verdict is held, not passed', () {
    final SlabInputs d = _slab();
    final Computed verdict = _row(d, 'Cover verdict');
    expect(verdict.value, 'REVIEW');
    expect(d.governingCover, isNull);
    // The fire leg on its own is still known and printed.
    expect(d.requiredCover, isNotNull);
  });

  test('a durability leg makes the comparison, and a thin cover fails it', () {
    // Fire at two hours for this aggregate is the smaller of the two, so a
    // 35 mm durability cover governs, and a 20 mm cover is under it.
    final SlabInputs d = _slab(cover: 20, durability: 35);
    expect(d.governingCover, 35);
    final Computed verdict = _row(d, 'Cover verdict');
    expect(verdict.value, startsWith('FAIL'));
    expect(verdict.value, contains('35'));
  });

  test('a cover at the governing value passes', () {
    final SlabInputs d = _slab(cover: 35, durability: 35);
    expect(_row(d, 'Cover verdict').value, 'PASS');
  });
}
