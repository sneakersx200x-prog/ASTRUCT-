// Item 5 of cl. 6-2-1-2-3 on the SHORT direction: the bottom steel that reaches
// the support is at least a third of the positive steel at midspan.
//
// The row is the twin of `bottom_at_supports_long`, and its test is the twin of
// that one's: the long row had a case at the whole positive area and a case a
// millimetre under a third, and never at the third itself. The boundary is the
// number the clause draws the line at, and a comparison that slipped by a
// millimetre, or a limit taken off the long direction's steel, would pass every
// test there was.
//
// So the third is tried from both sides here, and the limit is pinned to the
// short direction's own positive steel: move that steel and the limit moves.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  test('exactly a third reaches the support: the row passes', () {
    final Check c = slabBottomAtSupportsCheck(
      direction: 'short',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 200,
      elementId: 'S1',
    );
    expect(c.id, 'bottom_at_supports_short');
    expect(c.verdict, CheckVerdict.pass,
        reason: 'the boundary is inside the rule: a third is a third');
    expect(c.limit, closeTo(200, 1e-9),
        reason: 'a third of the 600 mm2/m positive steel');
    expect(c.value, closeTo(200, 1e-9));
  });

  test('one millimetre under a third fails, and the note names both numbers',
      () {
    final Check c = slabBottomAtSupportsCheck(
      direction: 'short',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 199,
    );
    expect(c.verdict, CheckVerdict.fail,
        reason: '199 is under the 200 floor; a pass here would let a '
            'curtailment leave less steel at the support than the clause allows');
    expect(c.noteEn, contains('199'), reason: 'the steel that arrives');
    expect(c.noteEn, contains('200'), reason: 'and the floor it had to clear');
  });

  test('the limit follows the short direction\'s steel, not a typed number',
      () {
    // Field moved: the positive area, from 600 to 900. A limit typed as 200
    // would still pass a 250 mm2/m mat under the heavier steel.
    final Check light = slabBottomAtSupportsCheck(
      direction: 'short',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 250,
    );
    final Check heavy = slabBottomAtSupportsCheck(
      direction: 'short',
      positiveMm2PerM: 900,
      atSupportsMm2PerM: 250,
    );
    expect(light.verdict, CheckVerdict.pass);
    expect(heavy.verdict, CheckVerdict.fail,
        reason: 'a third of 900 is 300, and 250 is under it');
    expect(heavy.limit, closeTo(300, 1e-9));
  });

  test('the row cites item 5 and the page it was read on', () {
    final Check c = slabBottomAtSupportsCheck(
      direction: 'short',
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 200,
    );
    expect(c.source.reference, contains('6-2-1-2-3'));
    expect(c.source.reference, contains('5'));
    expect(c.source.page, '6-7');
    expect(c.evidence, CheckEvidence.code);
  });
}
