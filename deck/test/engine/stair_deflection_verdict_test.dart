// Deflection on a stair: which route was taken, and what is not calculated.
//
// The route that exempts a flight is table 4-10 on printed 4-65, read on the
// total depth: the clear span over the depth against the table's ratio, with
// Eq [4-81] for the steel grade. The row prints span/h, the ratio it is allowed,
// and the table's own number.
//
// The span/30 thickness minimum of 6-2-1-2-2 on printed 6-4 is a different rule
// and it is not what exempts a member: a waist can meet it and still sit above
// the table's ratio, and then the calculation cl. 3-4-1 asks for is required.
//
// These cases were written against the older row, which said EXEMPT whenever the
// thickness minimum was met and printed the thickness on the row. The row now
// prints the ratio, so the cases are re-based on it - the code is right and the
// expectations were stale. Re-based 2026-12-26.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

StairDetail _detail(StairInput base) => StairDetailer.detail(
  spaceInput: const StairSpaceInput(),
  base: base,
  space: StairSpaceSolver.solve(
    const StairSpaceInput(),
    project: stairProjectAtStoreyHeightMm(3000),
  ),
);

void main() {
  test('a waist at the minimum is EXEMPT, and the row says why', () {
    final d = _detail(
      const StairInput(landingSupport: LandingSupport.beam, 
        fy: 400,
        fcu: 30,
        coverMm: 20,
        thicknessMm: 120,
        thicknessMode: StairThicknessMode.manual,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Deflection');
    expect(row.passes, isTrue);
    expect(row.detail, contains('EXEMPT'));
    // The ratio the row is judged on, and the table's own number beside it.
    expect(row.detail, contains('span/h = 20.8'));
    expect(row.detail, contains('25.7'));
    expect(row.detail, contains('table 4-10'));
    expect(row.detail, contains('no deflection is calculated'));
  });

  test('a waist under the minimum is NOT CALCULATED, with both numbers', () {
    final d = _detail(
      const StairInput(landingSupport: LandingSupport.beam, 
        fy: 400,
        fcu: 30,
        coverMm: 20,
        thicknessMm: 60,
        thicknessMode: StairThicknessMode.manual,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Deflection');
    expect(row.passes, isFalse);
    expect(row.detail, contains('NOT CALCULATED'));
    expect(row.detail, contains('span/h = 41.5'));
    expect(row.detail, contains('25.7'));
    expect(row.detail, contains('L/250'));
    // The input it refuses without, named.
    expect(row.detail, contains('Sustained share of the live load'));
    expect(row.source, contains('4-10'));
  });

  test('the auto waist meets the thickness minimum and is still not exempt', () {
    // Auto mode raises the entered 60 mm to the span/30 minimum, and that is
    // where the old row stopped: it called the raised waist exempt. The table
    // does not: 29.7 is above 25.7, so the member needs the calculation and the
    // row says so. Meeting one rule is not meeting the other.
    final d = _detail(
      const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 30, coverMm: 20, thicknessMm: 60),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Deflection');
    expect(row.detail, contains('span/h = 29.7'));
    expect(row.detail, contains('NOT CALCULATED'));
    expect(row.detail, isNot(contains('EXEMPT')));
  });
}
