// Item 6 of cl. 6-2-1-2-3, printed p.6-7: «في حالة استعمال شبك التسليح فإنه
// يجب الالتزام بالشرط الوارد في الفقرة السابقة» - a mesh is held to item 5's
// third, not to a second rule invented beside it.
//
// The row had a passing case and a failing one, and the failing case was a
// third minus a millimetre. The boundary itself - a mesh carrying exactly a
// third of the positive steel - was never tried, and that is the number the
// clause draws the line at: a comparison that shifted by one millimetre, or a
// limit that took the positive area instead of a third of it, would pass every
// test in the suite.
//
// So this file pins the boundary from both sides, and pins the limit to item
// 5's third rather than to any number of its own.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  test('bars are not a mesh: the item does not reach the slab', () {
    final Check c = slabMeshRouteCheck(
      usesMesh: false,
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 0,
      elementId: 'S1',
    );
    expect(c.id, 'mesh_route');
    expect(c.verdict, CheckVerdict.notApplicable,
        reason: 'the item is about welded mesh; a bar-reinforced slab is not '
            'held to it, and a pass here would claim a check nobody made');
    expect(c.value, isNull, reason: 'not applicable is not a number');
  });

  test('a mesh carrying exactly a third passes, and one under it fails', () {
    const double positive = 600;
    const double third = positive / 3; // 200 mm2/m, computed not typed

    final Check at = slabMeshRouteCheck(
      usesMesh: true,
      positiveMm2PerM: positive,
      atSupportsMm2PerM: third,
    );
    expect(at.verdict, CheckVerdict.pass,
        reason: 'exactly a third is the clause boundary, and the boundary is '
            'inside the rule, not outside it');
    expect(at.limit, closeTo(third, 1e-9));
    expect(at.value, closeTo(third, 1e-9));

    final Check under = slabMeshRouteCheck(
      usesMesh: true,
      positiveMm2PerM: positive,
      atSupportsMm2PerM: third - 1,
    );
    expect(under.verdict, CheckVerdict.fail);
    expect(under.noteEn, contains('200'),
        reason: 'the failure names the third it had to reach');
    expect(under.noteEn, contains('600'),
        reason: 'and the positive steel the third was taken of');
  });

  test('the limit follows the positive steel, so it cannot be a constant', () {
    // Field moved: the positive area, from 600 to 900. If the limit were a
    // typed 200 the second row would still pass a mesh at 250.
    final Check small = slabMeshRouteCheck(
      usesMesh: true,
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 250,
    );
    final Check large = slabMeshRouteCheck(
      usesMesh: true,
      positiveMm2PerM: 900,
      atSupportsMm2PerM: 250,
    );
    expect(small.verdict, CheckVerdict.pass);
    expect(large.verdict, CheckVerdict.fail,
        reason: 'a third of 900 is 300, and 250 is under it');
    expect(large.limit, closeTo(300, 1e-9));
  });

  test('the row cites item 6 and the page it was read on', () {
    final Check c = slabMeshRouteCheck(
      usesMesh: true,
      positiveMm2PerM: 600,
      atSupportsMm2PerM: 200,
    );
    expect(c.source.reference, contains('6-2-1-2-3'));
    expect(c.source.reference, contains('6'), reason: 'item 6');
    expect(c.source.page, '6-7');
    expect(c.evidence, CheckEvidence.code);
  });
}
