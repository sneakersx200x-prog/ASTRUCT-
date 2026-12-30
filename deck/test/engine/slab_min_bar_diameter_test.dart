// Item 8 of cl. 6-2-1-2-3, printed p.6-7: «أصغر قطر للأسياخ الرئيسية هو ٦ مم
// للأسياخ المستقيمة و٨ مم للأسياخ المكمسة», with welded mesh and precast units
// exempt.
//
// The row had tests for the two floors and for the mesh exemption, and none for
// precast: the exemption the clause grants a precast unit was a branch nobody
// had ever taken. A row that dropped it would fail a 5 mm precast bar as if it
// were cast in place, and every test in the suite would still pass.
//
// The boundary is the number the clause sets, so the boundary is what is
// tested: 6 mm exactly is a straight bar at the floor and passes, 5.9 mm is
// under it and fails naming both numbers, and the same pair runs on the 8 mm
// floor a bent-up bar is held to.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  test('6 mm exactly is the straight bar floor, and it passes', () {
    final Check c = slabMinBarDiameterCheck(barMm: 6, elementId: 'S1');
    expect(c.id, 'min_bar_diameter');
    expect(c.verdict, CheckVerdict.pass);
    expect(c.limit, 6, reason: 'the floor is the clause number, not a guess');
    expect(c.value, 6);
    expect(c.unit, 'mm');
  });

  test('5.9 mm is under the floor, and the note carries both numbers', () {
    final Check c = slabMinBarDiameterCheck(barMm: 5.9);
    expect(c.verdict, CheckVerdict.fail,
        reason: 'a bar under the printed floor is a failure, not a rounding');
    expect(c.noteEn, contains('5.9'), reason: 'the bar that was placed');
    expect(c.noteEn, contains('6'), reason: 'and the floor it missed');
  });

  test('bent-up bars sit on 8 mm, so a 7.9 mm one fails where 8 passes', () {
    final Check at = slabMinBarDiameterCheck(barMm: 8, bentUp: true);
    expect(at.verdict, CheckVerdict.pass);
    expect(at.limit, 8);

    final Check under = slabMinBarDiameterCheck(barMm: 7.9, bentUp: true);
    expect(under.verdict, CheckVerdict.fail);
    expect(under.limit, 8);
  });

  test('a precast unit is exempt, and the row says why', () {
    // Field moved: `precast`, true. The clause exempts precast units, so a
    // 5 mm bar that fails as a cast-in-place one does not reach this one.
    final Check cast = slabMinBarDiameterCheck(barMm: 5);
    expect(cast.verdict, CheckVerdict.fail,
        reason: 'cast in place, 5 mm is under the floor');

    final Check precast = slabMinBarDiameterCheck(barMm: 5, precast: true);
    expect(precast.verdict, CheckVerdict.notApplicable,
        reason: 'the item exempts precast units, so there is no floor to miss');
    expect(precast.noteEn.toLowerCase(), contains('precast'),
        reason: 'the row names the exemption that let it through');
    expect(precast.value, isNull,
        reason: 'not applicable is not a number that passed');
  });

  test('the row cites its clause and the page it was read on', () {
    final Check c = slabMinBarDiameterCheck(barMm: 12);
    expect(c.source.reference, contains('6-2-1-2-3'));
    expect(c.source.reference, contains('8'),
        reason: 'item 8 of the clause, which is the diameter floor');
    expect(c.source.page, '6-7');
    expect(c.evidence, CheckEvidence.code);
  });
}
