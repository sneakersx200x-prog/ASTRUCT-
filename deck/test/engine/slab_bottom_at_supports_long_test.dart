// Item 5 of cl. 6-2-1-2-3 on the LONG direction: the bottom steel that reaches
// the support is at least a third of the positive steel at midspan.
//
// This row had no test at all. The measurement that found it: the reference
// building produces 109 element checks, 60 of them slab checks, over ten ids -
// and `bottom_at_supports_long` appeared in no test file while its short
// counterpart appeared in one. A check nobody reads is a check nobody can say
// is wrong, and this one decides whether a curtailed bar may leave the support.
//
// The boundary is the whole clause, so the boundary is what is tested: exactly
// a third passes, a hair below it fails, and the failure names both numbers -
// the steel that arrives and the floor it had to clear.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  test('exactly a third reaches the support: the row passes', () {
    final Check c = slabBottomAtSupportsCheck(
      direction: 'long',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 200,
      elementId: 'S1',
    );
    expect(c.id, 'bottom_at_supports_long',
        reason: 'the direction is in the id, so the two rows cannot be confused');
    expect(c.verdict, CheckVerdict.pass);
    expect(c.limit, closeTo(200, 1e-9),
        reason: 'the floor is a third of the 600 mm2/m positive steel');
    expect(c.value, closeTo(200, 1e-9));
    expect(c.elementId, 'S1');
  });

  test('a hair below a third fails, and the note carries both numbers', () {
    final Check c = slabBottomAtSupportsCheck(
      direction: 'long',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 199.9,
      elementId: 'S1',
    );
    expect(c.verdict, CheckVerdict.fail,
        reason: '199.9 is below the 200 floor; a pass here would let a '
            'curtailment leave less than the clause allows');
    expect(c.noteEn, contains('199.9'),
        reason: 'the failure names the steel that arrives');
    expect(c.noteEn, contains('200'),
        reason: 'and the floor it had to clear');
  });

  test('above a third passes, and the row cites its clause and page', () {
    final Check c = slabBottomAtSupportsCheck(
      direction: 'long',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 450,
    );
    expect(c.verdict, CheckVerdict.pass);
    expect(c.source.reference, contains('6-2-1-2-3'),
        reason: 'the row says which clause it is: item 5 of 6-2-1-2-3');
    expect(c.source.page, '6-7',
        reason: 'and the printed page it was read from');
  });

  test('the two directions are two rows, not one', () {
    final Check short = slabBottomAtSupportsCheck(
      direction: 'short',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 200,
    );
    final Check long = slabBottomAtSupportsCheck(
      direction: 'long',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 200,
    );
    expect(short.id, isNot(long.id));
    expect(short.id, 'bottom_at_supports_short');
    expect(long.id, 'bottom_at_supports_long');
  });
}
