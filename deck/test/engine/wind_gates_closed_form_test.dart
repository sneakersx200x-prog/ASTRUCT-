// The wind gates: one condition, two jobs, and the rows a table does not print.
//
// wind_gates (369 lines) had no numeric test. It is the file that decides
// whether a table may be used at all and which of its columns is read, so what
// has to be right is the arithmetic of the condition and which side of it a
// value falls on.
//
// d sqrt(q) > 1/6 appears twice in the chapter and does opposite things:
//   table (7-7), the chimney perimeter: over the limit or the table is not
//     valid and the calculation stops (blocks = true)
//   table (7-11), the lattice frame: over the limit or the lower column is
//     read and the calculation carries on (blocks = false)
// Both readings are asserted below on the same check, because a program that
// gives the condition one behaviour either refuses a case the code allows or
// reads a table outside its own condition.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_gates.dart';

void main() {
  group('d sqrt(q) against 1/6', () {
    test('1.0 x sqrt(1.0) = 1.0 is over the limit and prints the working', () {
      final c = DSqrtQCheck.of(dM: 1, qKnm2: 1);
      expect(c.product, closeTo(1, 1e-12));
      expect(DSqrtQCheck.limit, closeTo(1 / 6, 1e-15));
      expect(c.overLimit, isTrue);
      expect(c.text, 'd sqrt(q) = 1.000 x sqrt(1.000) = 1.0000 against '
          '1/6 = 0.1667');
    });

    test('2.0 x sqrt(0.25) = 1.0: the square root is the q, not the q', () {
      final c = DSqrtQCheck.of(dM: 2, qKnm2: 0.25);
      expect(c.product, closeTo(1, 1e-12));
      expect(c.overLimit, isTrue);
    });

    test('exactly 1/6 is not over it: d = 1, q = 1/36', () {
      final c = DSqrtQCheck.of(dM: 1, qKnm2: 1 / 36);
      expect(c.product, closeTo(1 / 6, 1e-15));
      expect(c.overLimit, isFalse);
    });

    test('the check carries a 1e-12 slack, and it is one-sided', () {
      // 1/6 + 5e-13 is not "over": the tolerance exists so that a product that
      // should be exactly 1/6 does not flip on round-off.
      final just = DSqrtQCheck.of(dM: 1, qKnm2: 1 / 36);
      final over = DSqrtQCheck(dM: 1, qKnm2: 1 / 36, product: 1 / 6 + 5e-13);
      final wellOver = DSqrtQCheck(dM: 1, qKnm2: 1 / 36, product: 1 / 6 + 1e-9);
      expect(just.overLimit, isFalse);
      expect(over.overLimit, isFalse);
      expect(wellOver.overLimit, isTrue);
    });

    test('the same check stops the chimney and only selects a column for the frame',
        () {
      final under = DSqrtQCheck.of(dM: 1, qKnm2: 1 / 36);
      final validity = under.validityGate();
      final selector = under.columnSelector();

      expect(validity.code, 'DSQRTQ_BELOW_LIMIT');
      expect(validity.passed, isFalse);
      expect(validity.blocks, isTrue);
      expect(validity.clause, 'table (7-7)');

      expect(selector.code, 'DSQRTQ_BELOW_LIMIT');
      expect(selector.passed, isFalse);
      expect(selector.blocks, isFalse);
      expect(selector.clause, 'table (7-11)');

      final over = DSqrtQCheck.of(dM: 1, qKnm2: 1);
      expect(over.validityGate().code, 'DSQRTQ_OVER_LIMIT');
      expect(over.validityGate().passed, isTrue);
      expect(over.columnSelector().blocks, isFalse);
    });
  });

  group('the rows the tables print, and the row one of them does not', () {
    test('table (7-11) jumps from e = 0.50 to 0.70, and the gap is refused', () {
      expect(frameEGate(0.5).code, 'FRAME_E_PRINTED');
      expect(frameEGate(0.5).passed, isTrue);
      // 0.60 is the row the table does not print.
      expect(frameEGate(0.6).code, 'FRAME_E_IN_THE_GAP');
      expect(frameEGate(0.6).passed, isFalse);
      expect(frameEGate(0.6).blocks, isTrue);
      expect(frameEGate(0.7).code, 'FRAME_E_PRINTED');
      expect(frameEGate(0.55).code, 'FRAME_E_IN_THE_GAP');
      // A value off every row and outside the gap is named as such, not as a gap.
      expect(frameEGate(0.35).code, 'FRAME_E_NOT_PRINTED');
      expect(frameEGate(1.0).code, 'FRAME_E_PRINTED');
    });

    test('a solidity the tower table does not print is not read as a row', () {
      expect(towerEGate(0.123).code, 'TOWER_E_NOT_PRINTED');
      expect(towerEGate(0.123).passed, isFalse);
    });

    test('the chimney stops at h/d = 25 and at zero', () {
      expect(chimneyHdGate(25).passed, isTrue);
      expect(chimneyHdGate(25.5).passed, isFalse);
      expect(chimneyHdGate(0).passed, isFalse);
      expect(chimneyHdGate(-1).passed, isFalse);
      expect(chimneyHdGate(0).code, 'CHIMNEY_HD_ZERO_OR_BELOW');
      expect(chimneyHdGate(-1).code, 'CHIMNEY_HD_ZERO_OR_BELOW');
      expect(chimneyHdGate(25).code, 'CHIMNEY_HD_IN_TABLE');
      expect(chimneyHdGate(30).code, 'CHIMNEY_HD_ABOVE_TABLE');
      expect(chimneyHdGate(12.5).passed, isTrue);
    });

    test('the vault ratio stops at 0.60', () {
      expect(vaultRatioGate(0.6).passed, isTrue);
      expect(vaultRatioGate(0.61).passed, isFalse);
      // Below the table's first row is a third case, not "in the table".
      expect(vaultRatioGate(0.05).passed, isFalse);
      expect(vaultRatioGate(0.05).code, 'VAULT_RATIO_BELOW_TABLE');
      expect(vaultRatioGate(0.1).code, 'VAULT_RATIO_IN_TABLE');
    });

    test('the fence is interpolated between h/d = 1 and 10, not outside', () {
      expect(fenceDhGate(0.5).code, 'FENCE_DH_BELOW_TABLE');
      expect(fenceDhGate(1).code, 'FENCE_DH_INTERPOLATED');
      expect(fenceDhGate(5).code, 'FENCE_DH_INTERPOLATED');
      expect(fenceDhGate(10).code, 'FENCE_DH_PRINTED');
      expect(fenceDhGate(10).passed, isTrue);
      expect(fenceDhGate(0.5).passed, isFalse);
    });

    test('the canopy stops at 30 degrees', () {
      expect(canopySlopeGate(30).code, 'CANOPY_SLOPE_IN_TABLE');
      expect(canopySlopeGate(30).passed, isTrue);
      expect(canopySlopeGate(30.5).code, 'CANOPY_SLOPE_ABOVE_TABLE');
      expect(canopySlopeGate(30.5).passed, isFalse);
      expect(canopySlopeGate(10).passed, isTrue);
      // A negative slope is its own case: the code names the bound it broke.
      // It used to say IN_TABLE while refusing the number, which is a code that
      // says the opposite of the verdict.
      expect(canopySlopeGate(-5).code, 'CANOPY_SLOPE_NEGATIVE');
      expect(canopySlopeGate(-5).passed, isFalse);
      expect(canopySlopeGate(0).code, 'CANOPY_SLOPE_IN_TABLE');
      expect(canopySlopeGate(0).passed, isTrue);
    });
  });

  group('the tables meet where they must', () {
    test('(7-10) and (7-11) meet at e = 1.00 with C_f = 2.00', () {
      final g = integrityGate();
      expect(g.code, 'TABLE_INTEGRITY');
      expect(g.passed, isTrue);
      // It blocks when it fails: a table that misses its own meeting point is
      // a transcription that cannot be used, not a warning beside a number.
      expect(g.blocks, isTrue);
    });
  });

  group('the arithmetic the condition rests on', () {
    test('sqrt(1/36) is 1/6, so d = 1 sits exactly on the limit', () {
      expect(math.sqrt(1 / 36), closeTo(1 / 6, 1e-15));
      expect(1 * math.sqrt(1 / 36) > 1 / 6, isFalse);
    });

    test('a d of 2 needs q over 1/144 to be over the limit', () {
      // 2 sqrt(q) > 1/6  <=>  q > 1/144 = 0.006944
      expect(DSqrtQCheck.of(dM: 2, qKnm2: 1 / 144).overLimit, isFalse);
      expect(DSqrtQCheck.of(dM: 2, qKnm2: 0.007).overLimit, isTrue);
    });
  });
}
