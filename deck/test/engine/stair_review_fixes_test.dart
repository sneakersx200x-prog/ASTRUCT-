// Three defects an outside review found in the engine, held here so they cannot
// come back: the spacing that rounded up and took steel away, the moment past
// the section's capacity that was clamped into a number, and the geometry that
// was never checked at all.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

StairInput _input({
  double thicknessMm = 150,
  double goingMm = 300,
  double riserMm = 175,
  double liveKnm2 = 3,
}) => StairInput(landingSupport: LandingSupport.beam, 
  fy: 400,
  fcu: 25,
  coverMm: 20,
  thicknessMm: thicknessMm,
  thicknessMode: StairThicknessMode.manual,
  goingMm: goingMm,
  riserMm: riserMm,
  liveKnm2: liveKnm2,
);

void main() {
  test(
    'the spacing rounds down, and the provided area is the steel placed',
    () {
      // A waist where the required area is not a whole number of bars: 665.28
      // mm2/m asks for 170 mm of phi 12, and the bender works in 25 mm steps.
      final r = StairEngine.run(_input(thicknessMm: 130));
      expect(r.spacingMm % 25, 0);
      expect(r.spacingMm, lessThanOrEqualTo(r.spacingCalcMm));
      final placed = 1000 * (3.141592653589793 * 12 * 12 / 4) / r.spacingMm;
      expect(r.asProvided, closeTo(placed, 1e-6));
      expect(r.asProvided, greaterThanOrEqualTo(r.asRequired - 1e-9));
    },
  );

  test('a moment past the section is OVER LIMIT, not a clamped number', () {
    final r = StairEngine.run(_input(thicknessMm: 60, liveKnm2: 5));
    expect(r.momentOverLimit, isTrue);
    expect(r.momentDesignKnmPerM, greaterThan(r.momentCapacityKnmPerM));
    final d = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: _input(thicknessMm: 60, liveKnm2: 5),
      space: StairSpaceSolver.solve(
        const StairSpaceInput(),
        project: stairProjectAtStoreyHeightMm(3000),
      ),
    );
    final row = d.checks.firstWhere(
      (c) => c.name == 'Section capacity in bending',
    );
    expect(row.passes, isFalse);
    expect(row.detail, contains('OVER LIMIT'));
    expect(row.detail, contains('deepen the waist'));
  });

  test('a section that carries its moment says so with both numbers', () {
    final r = StairEngine.run(_input());
    expect(r.momentOverLimit, isFalse);
    final d = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: _input(),
      space: StairSpaceSolver.solve(
        const StairSpaceInput(),
        project: stairProjectAtStoreyHeightMm(3000),
      ),
    );
    final row = d.checks.firstWhere(
      (c) => c.name == 'Section capacity in bending',
    );
    expect(row.passes, isTrue);
    expect(row.detail, contains('PASS'));
  });

  test('a zero going is refused by name, not designed on', () {
    final i = _input(goingMm: 0);
    expect(i.missing, contains('the going'));
    final d = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: i,
      space: StairSpaceSolver.solve(
        const StairSpaceInput(),
        project: stairProjectAtStoreyHeightMm(3000),
      ),
    );
    expect(d.refused, isTrue);
  });

  test(
    'the geometry list names every field the engine cannot work without',
    () {
      expect(_input(riserMm: 0).missing, contains('the riser'));
      expect(_input(thicknessMm: 0).missing, contains('the waist thickness'));
      expect(_input().missing, isEmpty);
    },
  );

  test('the risers rise exactly the floor to floor, and the row says so', () {
    final d = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: _input(),
      space: StairSpaceSolver.solve(
        const StairSpaceInput(),
        project: stairProjectAtStoreyHeightMm(3000),
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Rise from the risers');
    expect(row.passes, isTrue);
    expect(row.detail, contains('3000'));
  });

  test('the drop is in the height the risers are chosen from', () {
    // The stair rises from the dropped landing to the floor above, so the
    // risers come from the floor to floor plus the drop and the row agrees.
    // A taller rise needs more room, so the opening is opened up: the point of
    // this case is the height, not the fit.
    const spaceInput = StairSpaceInput(
      openingLengthMm: 5200,
      openingWidthMm: 3000,
    );
    final base = _input().copyWith(dropMm: 300);
    final d = StairDetailer.detail(
      spaceInput: spaceInput,
      base: base,
      space: StairSpaceSolver.solve(
        spaceInput,
        project: stairProjectAtStoreyHeightMm(3000),
        additionalRiseMm: 300,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Rise from the risers');
    expect(row.passes, isTrue);
    expect(row.detail, contains('3300'));
  });

  test('the row still catches a layout solved without the drop', () {
    // The guard: if a caller ever solves the space without the drop again, the
    // stair lands short and the row says so. This is the case the row was
    // written for, kept after the defect was fixed so it cannot come back.
    const spaceInput = StairSpaceInput();
    final base = _input().copyWith(dropMm: 300);
    final d = StairDetailer.detail(
      spaceInput: spaceInput,
      base: base,
      space: StairSpaceSolver.solve(
        spaceInput,
        project: stairProjectAtStoreyHeightMm(3000),
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Rise from the risers');
    expect(row.passes, isFalse);
    expect(row.detail, contains('short'));
  });
}
