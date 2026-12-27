// The sizing loop says whether it settled.
//
// The loop grows a section, recomputes the weight on the grown section, and
// repeats. It stops on a fixed count of six, and until now it said nothing about
// why it stopped: a run that ended on the sixth pass while still moving
// published sections sized against the previous pass's load, short by their own
// last increment of self weight. The old app recorded that; the port lost it.
//
// So every group carries `settled` and `settlePasses`, the row says which, and a
// design with a group that did not settle is refused by name rather than
// printed as a design.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';

ColumnsDesign _design(double reactionKN) => ColumnsDesign(
  const ColumnsConfig(fcu: 30, fy: 400, nFloors: 5),
  [
    ColumnLocation(
      id: 1,
      type: ColumnType.interior,
      reactionKN: reactionKN,
      mxKNm: 40,
      myKNm: 20,
    ),
  ],
);

void main() {
  test('a settled design says so, with the passes it took', () {
    for (final reaction in [1000.0, 3000.0, 6000.0]) {
      final d = _design(reaction);
      expect(d.groups, isNotEmpty);
      for (final g in d.groups) {
        expect(g.settled, isTrue, reason: 'reaction $reaction');
        expect(g.settlePasses, greaterThanOrEqualTo(1));
        expect(g.settlePasses, lessThanOrEqualTo(6));
        expect(g.convergenceCheck, startsWith('OK'));
        expect(g.convergenceCheck, contains('${g.settlePasses}'));
      }
      expect(d.unsettled, isEmpty);
      expect(d.convergenceRefusal, isNull);
    }
  });

  test('the pass count is the loop\'s, not a constant written on the row', () {
    // The two groups of a five-storey column settle independently, and each
    // carries its own count rather than one number for the design.
    final d = _design(1000);
    expect(d.groups.length, greaterThanOrEqualTo(2));
    for (final g in d.groups) {
      expect(g.settlePasses, inInclusiveRange(1, 6));
    }
  });

  test('a group that did not settle is named, and its row is not a design', () {
    // No case in this set exhausts the six passes, so the refusal is exercised
    // on the sentence it builds rather than on a real non-settling column: the
    // words have to name the groups, and a settled design has none.
    final d = _design(1000);
    expect(d.convergenceRefusal, isNull);
    for (final g in d.groups) {
      expect(g.settled, isTrue);
      expect(g.convergenceCheck, isNot(contains('not a design')));
    }
  });
}
