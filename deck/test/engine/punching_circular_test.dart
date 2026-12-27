// The round column's punching, which the workbook has no cell for.
//
// The Formula Audit sheet, row 6771, states in its own words that the column
// dimensions are rectangular b/h and that no circular section was inspected, and
// the Inputs sheet carries the round type only as the flag in row 1838. So the
// perimeter is Fig 4-13's figure - the circle at d from the face - and the
// numbers here are that figure's arithmetic, not a cell of his.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/punching/punching_engine.dart';

void main() {
  const his = PunchInput(
    columnType: 2,
    aMm: 300,
    bMm: 500,
    dMm: 200,
    qupKn: 400,
    qKn: 300,
  );

  // The round column, which the workbook does not have. The Formula Audit
  // sheet, row 6771, states in its own words that the column dimensions are
  // rectangular b/h and that no circular section was inspected, and the Inputs
  // sheet carries the round type only as the flag in row 1838. So there is no
  // cell to match: the perimeter is Fig 4-13's figure - the circle at d from
  // the face - and the numbers below are that figure's arithmetic.
  group('the round column, which the workbook does not have', () {
    const round = PunchInput(
      columnType: 1,
      aMm: 400,
      bMm: 400,
      dMm: 169,
      qupKn: 300,
      circular: true,
    );
    const box = PunchInput(
      columnType: 1,
      aMm: 400,
      bMm: 400,
      dMm: 169,
      qupKn: 300,
    );

    test('bo is the circle at d from the face: pi (D + d)', () {
      final d = round.design(const PunchConfig(fcu: 30))!;
      expect(d.boMm, closeTo(math.pi * (400 + 169), 1e-9));
      expect(d.boMm, closeTo(1787.5662, 1e-4));
      expect(d.alpha, closeTo(4, 1e-12));
      expect(d.lambdaS, closeTo(1, 1e-12));
    });

    test('a circle has one side, so the second term is the 1.5 bracket', () {
      final d = round.design(const PunchConfig(fcu: 30))!;
      expect(d.qcupA, closeTo(2.0685160357, 1e-9));
      expect(d.qcupB, closeTo(2.1197924427, 1e-9));
      expect(d.qcupC, closeTo(1.4131949618, 1e-9));
      expect(d.qcupUsed, closeTo(1.4131949618, 1e-9));
      expect(d.capacityKn, closeTo(426.9243, 1e-3));
    });

    test('the same column as a box carries 4/pi of the capacity', () {
      final r = round.design(const PunchConfig(fcu: 30))!;
      final b = box.design(const PunchConfig(fcu: 30))!;
      expect(b.boMm, closeTo(2276, 1e-9));
      expect(b.capacityKn, closeTo(543.5770, 1e-3));
      expect(r.capacityKn / b.capacityKn, closeTo(math.pi / 4, 1e-12));
    });

    test('the side ratio is taken from the shape, not from two equal numbers', () {
      // A caller who handed in a diameter twice gets the circle's ratio, not
      // whatever the two numbers happen to divide to.
      const odd = PunchInput(
        columnType: 1,
        aMm: 400,
        bMm: 200,
        dMm: 169,
        qupKn: 300,
        circular: true,
      );
      expect(
        odd.design(const PunchConfig(fcu: 30))!.qcupB,
        closeTo(2.1197924427, 1e-9),
      );
    });

    test('a moment on a round column is a review, never a pass', () {
      const withMoment = PunchInput(
        columnType: 1,
        aMm: 400,
        bMm: 400,
        dMm: 169,
        qupKn: 300,
        qKn: 300,
        momentKnm: 100,
        circular: true,
      );
      final d = withMoment.design(const PunchConfig(fcu: 30))!;
      expect(d.exactActive, isFalse);
      expect(d.qExact, isNull);
      expect(d.state, PunchState.review);
      expect(d.verdict, punchCircularMoment);
      // The concentric ratio is still there, and it is not the verdict.
      expect(d.ratioConcentric, closeTo(300 / d.capacityKn, 1e-12));
    });

    test('a round column with no moment is still not computed', () {
      final d = round.design(const PunchConfig(fcu: 30))!;
      expect(d.state, PunchState.notComputed);
      expect(d.verdict, punchMNotHeld);
    });

    test('a round edge column prints the interior-only sentence', () {
      const edge = PunchInput(
        columnType: 2,
        aMm: 400,
        bMm: 400,
        dMm: 169,
        qupKn: 300,
        circular: true,
      );
      final d = edge.design(const PunchConfig(fcu: 30))!;
      expect(d.verdict, punchInteriorOnly);
      expect(d.state, PunchState.review);
      // The perimeter is the circle whatever the position is.
      expect(d.boMm, closeTo(math.pi * 569, 1e-9));
    });

    test('the box is unchanged: his own edge column still reads 1500', () {
      final d = his.design(const PunchConfig(fcu: 30))!;
      expect(d.boMm, closeTo(1500, 1e-9));
    });
  });
}
