import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/input/tools/development_length.dart';
import 'package:astruct/engine/input/tools/spacing_requirement.dart';

// The clause-citing notes in the bar schedule, held to their clauses.
//
// The harness in clause_promises_test counts a promise and cannot check it: it
// reads the source, not the arithmetic. These are the ones that carry a number,
// each against the arithmetic done here by hand, so a note that cites a clause
// and prints a number has been read once by somebody who did not write it.
//
// The two notes that carry no number - the record of what his own sheet cites,
// and the gap the app leaves open - are not here. They are written in
// specs/findings.md under "Bar schedule: the notes with no number", with the
// reason each is procedural, because a test that asserts a sentence exists
// proves nothing about the clause.
void main() {
  const fy = 400.0, fcu = 30.0;

  double ld(double phi) => developmentLengthMm(
    phiMm: phi,
    fy: fy,
    fcu: fcu,
    surface: BarSurface.deformed,
  );

  test('cl. 7-3-3-1: the clear gap is the greater of the bar and 1.5 aggregate',
      () {
    // Item ب on printed 7-6: the greater of the bar's own diameter and one and
    // a half times the nominal maximum aggregate.
    final cases = <(double bar, double agg, double expected)>[
      (16, 20, 30), // 1.5 x 20 = 30, the aggregate governs
      (25, 10, 25), // 1.5 x 10 = 15, the bar governs
      (12, 20, 30), // 1.5 x 20 = 30
      (20, 10, 20), // 1.5 x 10 = 15, the bar governs
    ];
    for (final (bar, agg, expected) in cases) {
      final r = spacingRequirement(barDiaMm: bar, nominalMaxAggMm: agg);
      expect(r.requiredMm, expected,
          reason: 'Ø$bar against a $agg mm aggregate: the clause asks for '
              '${math.max(bar, 1.5 * agg)} mm, the schedule says '
              '${r.requiredMm} mm');
    }
  });

  test('4-2-5-1: the bond floor is 40 phi or 300 mm, and it governs no row',
      () {
    for (final phi in <double>[8, 10, 12, 16, 20, 25]) {
      final floor = math.max(40 * phi, 300.0);
      final length = ld(phi);
      expect(length, greaterThanOrEqualTo(floor - 1e-9),
          reason: 'Ø$phi: L_d is ${length.toStringAsFixed(0)} mm and the floor '
              'is ${floor.toStringAsFixed(0)} mm - the note says the floor '
              'governs no row, so L_d has to be above it');
    }
    // The floor itself, as the note prints it: 40 phi at the bar that carries
    // it, and 300 mm under Ø8.
    expect(math.max(40 * 16, 300), 640);
    expect(math.max(40 * 8, 300), 320);
    expect(math.max(40 * 6, 300), 300);
  });

  test('4-2-5-3-أ: L_d is 50 phi at fcu 30 and fy 400', () {
    // The number the "L_d + 0.30 d" note stands on, read off the transcribed
    // table (4-9): 500 mm at Ø10 and 800 mm at Ø16, which is 50 phi.
    for (final (phi, expected) in <(double, double)>[
      (10, 500),
      (12, 600),
      (16, 800),
      (20, 1000),
      (25, 1250),
    ]) {
      expect(ld(phi), expected,
          reason: 'Ø$phi: the table gives 50 phi = $expected mm, the engine '
              'gives ${ld(phi)} mm');
    }
  });

  test('4-2-5-4-1 item c: the splice is 1.3 L_d at the bar own diameter', () {
    for (final phi in <double>[10, 12, 16, 20, 25]) {
      final splice = columnSpliceMm(phi, fcu: 30, fy: 400)!;
      expect(splice, closeTo(1.3 * ld(phi), 1e-9),
          reason: 'Ø$phi: 1.3 x L_d is ${(1.3 * ld(phi)).toStringAsFixed(0)} mm, '
              'the schedule says ${splice.toStringAsFixed(0)} mm');
    }
    // The note's own claim: his sheet carries one 1040 mm for every diameter,
    // and 1040 is this rule at Ø16 only.
    expect(columnSpliceMm(16, fcu: 30, fy: 400)!, 1040);
    expect(columnSpliceMm(10, fcu: 30, fy: 400)!, 650);
    expect(columnSpliceMm(16, fcu: 30, fy: 400)!, isNot(closeTo(columnSpliceMm(20, fcu: 30, fy: 400)!, 1e-9)),
        reason: 'a fixed length for every diameter is the defect the note '
            'describes; the rule has to move with the bar');
  });
}
