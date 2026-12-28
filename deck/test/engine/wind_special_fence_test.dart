// The fence and billboard case of 7-6-5, against arithmetic done by hand.
//
// wind_special (1460 lines) carries seven special cases and had no numeric
// test. This file takes the first of them, the one whose force is a single
// product, and holds the two things the case is built on: the coefficient is
// read against d/h and the force is that coefficient times the pressure times
// the area, with the exposure coefficient k coming from the height alone.
//
//   figure (7-7), p.7-96:  grounded  1.10 at d/h = 1, 1.20 at d/h = 10
//                          lifted    1.15 at d/h = 1, 1.30 at d/h = 10
//                          above d/h = 10: 1.20 grounded, 2.00 lifted
//   the figure prints three points and no rule between them, so the reading
//   between them interpolates and says so.
//
// k is not asserted here - it is the exposure table's, and it is the same for
// two fences of the same height. So the force is checked as a ratio between two
// fences that share it, which is arithmetic that holds whatever k is.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_special.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

WindCaseResult _fence({
  double? length = 4,
  double? height = 2,
  WindFenceSupport? support = WindFenceSupport.grounded,
  double q = 0.6,
}) => fenceDesign(
  qKnm2: q,
  exposure: WindExposure.b,
  i: WindFenceInputs(lengthM: length, heightM: height, support: support),
);

void main() {
  group('the coefficient is read against d/h', () {
    test('d/h = 1 reads the figure\'s first point exactly', () {
      expect(_fence(length: 2, height: 2).cf!.low, 1.10);
      expect(_fence(length: 2, height: 2, support: WindFenceSupport.elevated)
          .cf!.low, 1.15);
    });

    test('d/h = 10 reads the figure\'s second point exactly', () {
      expect(_fence(length: 20, height: 2).cf!.low, 1.20);
      expect(_fence(length: 20, height: 2, support: WindFenceSupport.elevated)
          .cf!.low, 1.30);
    });

    test('above d/h = 10 the two supports part company: 1.20 against 2.00',
        () {
      expect(_fence(length: 24, height: 2).cf!.low, 1.20);
      expect(_fence(length: 24, height: 2, support: WindFenceSupport.elevated)
          .cf!.low, 2.00);
      // 2.00 / 1.20 is 67 percent, and that is the whole reason the support
      // has no default.
      expect(2.00 / 1.20, closeTo(1.6667, 1e-4));
    });

    test('between the printed points it interpolates, and says so', () {
      // d/h = 2 is 1/9 of the way from 1.10 to 1.20
      final cf = _fence(length: 4, height: 2).cf!;
      expect(cf.low, closeTo(1.10 + 0.10 / 9, 1e-12));
      expect(cf.low, closeTo(1.111111, 1e-6));
      expect(cf.note, contains('interpolates'));
      // d/h = 5.5 is half way
      expect(_fence(length: 11, height: 2).cf!.low, closeTo(1.15, 1e-12));
    });
  });

  group('the force is Cf x k x q x (d h)', () {
    test('the area is the fence itself, not the ground it stands on', () {
      expect(_fence(length: 4, height: 2).areaM2, 8);
      expect(_fence(length: 10, height: 3).areaM2, 30);
    });

    test('two fences of one height share k, so the force ratio is Cf x area',
        () {
      final short = _fence(length: 4, height: 2); // d/h = 2, Cf = 1.111111
      final long = _fence(length: 24, height: 2); // d/h = 12, Cf = 1.20
      final expected = (1.20 * 48) / ((1.10 + 0.10 / 9) * 8);
      expect(expected, closeTo(6.48, 1e-9));
      expect(long.forceKn! / short.forceKn!, closeTo(expected, 1e-9));
    });

    test('the force is linear in q, which is what a coefficient means', () {
      final one = _fence(q: 0.6);
      final two = _fence(q: 1.2);
      expect(two.forceKn! / one.forceKn!, closeTo(2, 1e-12));
    });

    test('a lifted fence above d/h = 10 carries 2.00/1.20 of the grounded one',
        () {
      final grounded = _fence(length: 24, height: 2);
      final lifted =
          _fence(length: 24, height: 2, support: WindFenceSupport.elevated);
      expect(lifted.forceKn! / grounded.forceKn!, closeTo(2.00 / 1.20, 1e-12));
    });
  });

  group('a missing input is a refusal that names itself', () {
    test('the support has no default', () {
      final r = _fence(support: null);
      expect(r.forceKn, isNull);
      expect(r.refusals.map((e) => e.code), contains('FENCE_SUPPORT_NOT_SET'));
      expect(r.lines, isEmpty);
    });

    test('the dimensions are refused together', () {
      final r = _fence(length: null);
      expect(r.refusals.map((e) => e.code), contains('FENCE_DIMENSIONS_NOT_SET'));
    });

    test('a height of zero is its own refusal, not a division', () {
      final r = _fence(height: 0);
      expect(r.refusals.map((e) => e.code), contains('FENCE_HEIGHT_ZERO'));
    });

    test('d/h under 1 is outside the figure and stops', () {
      // d/h = 0.5: the figure starts at 1
      final r = _fence(length: 1, height: 2);
      expect(r.forceKn, isNull);
      expect(r.gates.single.code, 'FENCE_DH_BELOW_TABLE');
      expect(r.refusals.map((e) => e.code), contains('FENCE_DH_BELOW_TABLE'));
    });
  });
}
