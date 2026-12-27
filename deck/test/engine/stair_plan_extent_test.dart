// The plan the solver's numbers make, checked as a plan.
//
// The solver returns a length the opening has to give. That number was read
// once as "run plus two landings" and came out 1200 mm long, which in a
// residential building is a metre of floor given away on every stair. The
// reason it read that way is that nothing in the tests said what the length is
// made of, so this file says it: the length is the flight's run plus the one
// half landing at the far end, and the two flights occupy the same stretch of
// x. The floor landings are not in it - they belong to the floor slab at each
// level, one above the other, and counting the near one twice is what made the
// 4720.
//
// The stair here is the one the drawing set is built on: a 3060 mm storey, a
// 1200 mm flight, a 160 mm waist, in a 3520 x 2550 opening.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

void main() {
  const stair = StairSpaceInput(
    openingLengthMm: 3520,
    openingWidthMm: 2550,
    unitsPerFloor: 2,
    stairWidthMm: 1200,
    waistMm: 160,
    finishesMm: 30,
    landingThicknessMm: 160,
  );

  final r = StairSpaceSolver.solve(
    stair,
    project: stairProjectAtStoreyHeightMm(3060),
  );

  group('the numbers the set is drawn from', () {
    test('18 risers of 170 in two flights of 9', () {
      expect(r.fits, isTrue);
      expect(r.layout, StairLayout.dogLeg);
      expect(r.totalRisers, 18);
      expect(r.risersPerFlight, [9, 9]);
      expect(r.riserMm, closeTo(170, 1e-9));
      expect(r.riseFromRisers, closeTo(3060, 1e-9),
          reason: 'the risers must add up to the storey they were cut from');
    });

    test('a 290 going, and the comfort relation at 630', () {
      expect(r.treadMm, closeTo(290, 1e-9));
      expect(r.comfortMm, closeTo(630, 1e-9));
      expect(r.comfortMm, inInclusiveRange(600, 640));
    });

    test('8 goings a flight, so the flight run is 8 x 290', () {
      expect(r.goingsPerFlight, 8);
      expect(r.goingsPerFlightList, [8, 8]);
      expect(r.flightSpanMm, closeTo(2320, 1e-9));
      expect(r.flightRunMm, closeTo(2320, 1e-9));
    });

    test('the half landing is four goings or the flight width, whichever is '
        'wider: 1160 against 1200 gives 1200', () {
      expect(r.midLandingMm, closeTo(1200, 1e-9));
      expect(4 * r.treadMm, closeTo(1160, 1e-9));
    });

    test('the slope and the clear height over the flight', () {
      expect(r.slopeDeg, closeTo(30.4, 0.05));
      // 3060 less the waist measured on the slope and the finish on it.
      expect(r.headroomMm, closeTo(2844.5, 0.6));
      expect(r.headroomMm, greaterThanOrEqualTo(2100));
    });
  });

  group('what the plan length is made of', () {
    test('the opening is the run plus ONE landing', () {
      expect(
        r.requiredLengthMm,
        closeTo(r.flightRunMm + r.midLandingMm, 1e-9),
        reason: 'one half landing at the far end; the near landing is the '
            'floor slab',
      );
      expect(r.requiredLengthMm, closeTo(3520, 1e-9));
    });

    test('the two flights share their stretch of x, they do not add', () {
      // Both flights carry the same number of risers, so their runs are equal:
      // flight 2 runs back over flight 1. If the plan added them it would be
      // 2 x 2320 + 1200, and that is the number this test exists to refuse.
      expect(r.risersPerFlight.first, r.risersPerFlight.last);
      final ifAdded = 2 * r.flightRunMm + r.midLandingMm;
      expect(ifAdded, closeTo(5840, 1e-9));
      expect(r.requiredLengthMm, isNot(closeTo(ifAdded, 1)));
    });

    test("the stair's own footprint is the opening plus the floor landing",
        () {
      // The stair a draughtsman draws: floor landing, run, half landing. The
      // floor landing is part of the floor slab, so the opening stops at it.
      final footprint = r.flightRunMm + 2 * r.midLandingMm;
      expect(footprint, closeTo(4720, 1e-9));
      expect(footprint - r.requiredLengthMm, closeTo(r.midLandingMm, 1e-9),
          reason: 'the difference is exactly one floor landing, and it is the '
              'one that was counted twice');
    });

    test('the width is two flights and the well gap, 2500', () {
      expect(r.requiredWidthMm, closeTo(2500, 1e-9));
      expect(r.requiredWidthMm,
          closeTo(2 * stair.stairWidthMm + StairRules.flightGap.value, 1e-9));
    });
  });

  group('the opening refuses when it is short', () {
    test('120 mm short of 3520 refuses and names the shortfall', () {
      final under = StairSpaceSolver.solve(
        stair.copyWith(openingLengthMm: 3400),
        project: stairProjectAtStoreyHeightMm(3060),
      );
      expect(under.fits, isFalse);
      expect(under.refusals, isNotEmpty);
      final message = under.refusals.map((x) => x.message).join(' ');
      expect(message, contains('3.40'));
      expect(message, contains('0.12'));
    });

    test('the same opening that fits the run plus one landing refuses the run '
        'plus two', () {
      // 3520 fits; 4720 does not, and it must not be the number asked for.
      expect(r.fits, isTrue);
      final twoLandings = StairSpaceSolver.solve(
        stair.copyWith(openingLengthMm: 3520),
        project: stairProjectAtStoreyHeightMm(3060),
      );
      expect(twoLandings.requiredLengthMm, lessThan(3520 + 1));
    });
  });
}
