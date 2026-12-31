import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/seismic/seismic_detailing.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';

/// The count the seismic page prints is out of the clause's own printed items.
///
/// Read from the print: 6-8-2-3-1 prints six items on p.6-86 and p.6-87, and
/// 6-8-2-3-2 prints eleven on p.6-87, p.6-88 and p.6-89. This build carries five
/// and three of them. A count that says "8 of 9" tells the engineer the gap is
/// one item smaller than it is, twice over.
void main() {
  test('the adequate grade is counted out of the clause, not out of the rows',
      () {
    final ({int applied, int all}) c = detailingCount(DuctilityLevel.adequate);
    expect(c.all, 17);
    expect(detailingNotTranscribed(DuctilityLevel.adequate), 8);
    // One row of the nine is applied, so the page prints sixteen open.
    expect(c.applied, 1);
    expect(c.all - c.applied, 16);
  });

  test('no clause counts fewer items than it carries', () {
    for (final DetailingClause c in detailingClauses(DuctilityLevel.adequate)) {
      expect(c.printed, greaterThanOrEqualTo(c.items.length), reason: c.clause);
    }
    for (final DetailingClause c in detailingClauses(DuctilityLevel.limited)) {
      expect(c.printed, greaterThanOrEqualTo(c.items.length), reason: c.clause);
    }
  });
}
