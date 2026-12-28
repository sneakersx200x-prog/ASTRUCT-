// The lattice frame of 7-6-11, where d sqrt(q) selects a column and does not
// stop the case.
//
// The same condition that invalidates the chimney's table only picks a column
// here: a circular frame reads one of two printed columns, and the lower one is
// a third under the upper. So the test holds three things - the two columns,
// the row where they meet, and that a failure selects rather than refuses.
//
//   table (7-11), p.7-103, e = 0.0 0.1 0.2 0.3 0.4 0.5 0.7 1.0
//     flat members                     2.00 1.90 1.80 1.70 1.70 1.60 1.60 2.00
//     circular, d sqrt(q) over 1/6     1.20 1.20 1.20 1.20 1.50 1.50 1.50 2.00
//     circular, not over 1/6           0.80 0.80 0.90 1.10 1.10 1.10 1.40 2.00
//
// The rows jump from 0.50 to 0.70: e = 0.60 is a row the table does not print.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_special.dart';
import 'package:astruct/engine/design/wind/wind_gates.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

WindCaseResult _frame({
  double? e = 0.1,
  WindFrameShape? shape = WindFrameShape.circular,
  double? depth = 1.0,
  double? members = 5,
  double height = 20,
  double q = 0.6,
}) => frameDesign(
  qKnm2: q,
  exposure: WindExposure.b,
  i: WindFrameInputs(
    e: e,
    shape: shape,
    depthM: depth,
    memberAreaM2: members,
    heightM: height,
  ),
);

void main() {
  group('d sqrt(q) selects a column, it does not stop the case', () {
    test('at e = 0.1 the circular frame reads 1.20 over and 0.80 under', () {
      final over = frameCf(
          shape: WindFrameShape.circular, e: 0.1, dSqrtQOverLimit: true)!;
      final under = frameCf(
          shape: WindFrameShape.circular, e: 0.1, dSqrtQOverLimit: false)!;
      expect(over.low, 1.20);
      expect(under.low, 0.80);
      // 0.80 / 1.20 is a third under: the file says "up to 33 percent".
      expect(under.low / over.low, closeTo(2 / 3, 1e-12));
    });

    test('a frame over the limit carries more force than one under it', () {
      // d = 1.0 with q = 0.6 gives d sqrt(q) = 0.775, over 1/6; d = 0.1 gives
      // 0.077, under it.
      final over = _frame(depth: 1.0);
      final under = _frame(depth: 0.1);
      expect(over.forceKn, isNotNull);
      expect(under.forceKn, isNotNull);
      expect(over.forceKn! / under.forceKn!, closeTo(1.20 / 0.80, 1e-12));
    });

    test('the selector gate carries blocks = false', () {
      final g = DSqrtQCheck.of(dM: 0.1, qKnm2: 0.6).columnSelector();
      expect(g.code, 'DSQRTQ_BELOW_LIMIT');
      expect(g.blocks, isFalse);
    });
  });

  group('the two columns meet at the top row', () {
    test('at e = 1.0 both circular columns read 2.00', () {
      final over = frameCf(
          shape: WindFrameShape.circular, e: 1.0, dSqrtQOverLimit: true)!;
      final under = frameCf(
          shape: WindFrameShape.circular, e: 1.0, dSqrtQOverLimit: false)!;
      expect(over.low, 2.00);
      expect(under.low, 2.00);
    });

    test('flat members have one column, and the selector does not touch it',
        () {
      final over = frameCf(
          shape: WindFrameShape.flat, e: 0.1, dSqrtQOverLimit: true)!;
      final under = frameCf(
          shape: WindFrameShape.flat, e: 0.1, dSqrtQOverLimit: false)!;
      expect(over.low, 1.90);
      expect(under.low, 1.90);
    });
  });

  group('the row the table does not print', () {
    test('e = 0.60 has no coefficient at all', () {
      expect(frameCf(shape: WindFrameShape.circular, e: 0.6, dSqrtQOverLimit: true),
          isNull);
      expect(frameCf(shape: WindFrameShape.flat, e: 0.6, dSqrtQOverLimit: true),
          isNull);
    });

    test('a frame at that solidity is refused, and the gate says why', () {
      final r = _frame(e: 0.6);
      expect(r.forceKn, isNull);
      expect(r.gates.map((g) => g.code), contains('FRAME_E_IN_THE_GAP'));
      expect(r.refusals.map((e) => e.code), contains('FRAME_E_IN_THE_GAP'));
    });
  });

  group('a missing input is a refusal that names itself', () {
    test('the solidity and the shape are refused together', () {
      final r = _frame(e: null);
      expect(r.forceKn, isNull);
      expect(r.refusals.map((e) => e.code), contains('FRAME_INPUTS_NOT_SET'));
    });

    test('the member area is the reference area here too', () {
      final one = _frame(members: 5);
      final two = _frame(members: 10);
      expect(two.forceKn! / one.forceKn!, closeTo(2, 1e-12));
    });
  });
}
