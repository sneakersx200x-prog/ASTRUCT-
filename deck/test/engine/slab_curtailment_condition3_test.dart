// Item 3 of 6-2-1-2-3 permits a cut only while the two spans differ by no more
// than 20 %. The row said NOT APPLICABLE on every slab, which reads the same
// whether the clause forbids the cut or merely allows one nobody drew.
//
// The two states are different answers and the row now carries the one it is in:
// inside the 20 % the cut is permitted and none is drawn; outside it the cut is
// not permitted at all, and the row says so with the number that put it outside.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/results/check.dart';

Check _row({required double clearMm, required double adjacentMm}) =>
    slabCurtailmentCheck(
      clearSpanMm: clearMm,
      adjacentSpanMm: adjacentMm,
      cutFromSupportFaceMm: 0,
      extensionIntoAdjacentMm: 0,
      curtailedFraction: 0,
    );

void main() {
  test('inside the 20 %: permitted, and none is drawn', () {
    final Check c = _row(clearMm: 5000, adjacentMm: 6000);
    expect(c.verdict, CheckVerdict.notApplicable);
    expect(c.noteEn, contains('would permit'));
    expect(c.noteEn, contains('20.0 %'));
    expect(c.noteEn, contains('inside the 20 %'));
    expect(c.noteEn, isNot(contains('none may be')));
  });

  test('outside the 20 %: not permitted, and the row names the gap', () {
    // 5 m against 7 m is 40 %, twice the limit the item allows.
    final Check c = _row(clearMm: 5000, adjacentMm: 7000);
    expect(c.verdict, CheckVerdict.notApplicable);
    expect(c.noteEn, contains('none may be'));
    expect(c.noteEn, contains('40.0 %'));
    expect(c.noteEn, contains('not permitted'));
    // No value and no limit on this row: the check's unit is millimetres and
    // this branch has no length. The 20 % is named in the sentence, not in the
    // value column where it would read as a 0.4 mm length against a 0.2 mm limit.
    expect(c.value, isNull);
    expect(c.limit, isNull);
    // And the Arabic says the same thing, not a different one.
    expect(c.noteAr, contains('مينفعش'));
    expect(c.noteAr, contains('40.0'));
  });

  test('exactly 20 % is inside the limit, as the item words it', () {
    final Check c = _row(clearMm: 5000, adjacentMm: 6000);
    expect(c.noteEn, contains('inside the 20 %'));
  });
}
