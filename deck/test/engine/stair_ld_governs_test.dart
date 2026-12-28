// Which of the three rules sets L_d moves with the grade, and the row says so.
//
// L_d is the greater of Eq 4-66, table 4-9 and the floor of item ج on 4-51. At
// fcu 30 and 35 the floor of 40 phi governs (480 mm on a 12 mm bar); at fcu 25
// table 4-9 governs (520 mm). A row that printed only the total would be a
// number a reader cannot check against his own page, and the number behind it
// changes with a grade he can change on the screen.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

StairCheck _anchorageCheck(double fcu) {
  const input = StairSpaceInput(openingLengthMm: 4800);
  final space = StairSpaceSolver.solve(
    input,
    project: stairProjectAtStoreyHeightMm(3000),
  );
  final d = StairDetailer.detail(
    spaceInput: input,
    base: StairInput(landingSupport: LandingSupport.beam, fy: 420, fcu: fcu, coverMm: 25, supportWidthMm: 250),
    space: space,
  );
  return d.checks.firstWhere((c) => c.name.contains('Landing bars anchored'));
}

void main() {
  test('at fcu 30 the floor of 40 phi governs, and the row names it', () {
    final row = _anchorageCheck(30);
    // The English row names the item by the letter the Latin sheet prints,
    // c: the page's ج inside an English sentence is the leak the row guard
    // refuses, and the Arabic row says بند ج.
    expect(row.detail, contains('floor of item c'));
    expect(row.detail, contains('40 phi = 480 mm'));
    // The other two rules are printed beside it, with their own numbers.
    expect(row.detail, contains('Eq 4-66 459 mm'));
    expect(row.detail, contains('table 4-9 450 mm'));
    expect(row.detail, contains('fcu 30'));
  });

  test('at fcu 25 Eq 4-66 governs instead', () {
    final row = _anchorageCheck(25);
    // Table 4-9's multiple at f_cu 25 is 55 phi, and its own footnote on hooks
    // takes 0.75 of that: 495 mm on a 12 mm bar, read at printed 4-53. The
    // equation gives 503.2, so the equation governs - not the table, which is
    // what this row said while the table carried a 5% f_y scaling the page does
    // not have.
    expect(row.detail, contains('Eq 4-66 governs'));
    expect(row.detail, contains('table 4-9 495 mm'));
    expect(row.detail, contains('fcu 25'));
    // The governing rule changed, so the total changed with it: 503, not 480.
    expect(row.detail, contains('450 mm available against 503 mm'));
  });
}
