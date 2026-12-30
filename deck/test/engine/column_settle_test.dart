// The sizing loop says whether it settled, and a design that did not is refused.
//
// The loop grows a section, recomputes the weight on the grown section, and
// repeats, stopping on a fixed count. Until now it said nothing about why it
// stopped: a run that ended on the last pass while still moving published
// sections sized against the previous pass's load, short by their own last
// increment of self weight. The old app carried lastSettled and
// lastSettlePasses; the port lost them.
//
// The cap is an argument, not a constant, so the stop can be tested from
// outside. A column that needs two passes settles at a cap of six and does not
// settle at a cap of one - the same column, the same numbers, and the only
// difference is where the loop was told to stop.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import '../fixtures/cover_fixture.dart';

// The ends are stated, not assumed: table 6-2 (unbraced) reads H0/H from the
// pair, and (1,1) is the cell whose 1.20 is the constant this file used to be
// designed on. Stating it keeps every number below where it was.
ColumnsConfig _config({int cap = 6}) => ColumnsConfig(
  fcu: 30,
  fy: 400,
  brace: BraceState.unbraced,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
  // The fixture's building, stated: a config with no storeys and no cover is
  // refused before the loop runs, and this test is about the loop.
  coverMm: 25,
  barDiaMm: 16,  nFloors: 5,
  hGroundM: 3.5,
  hTypicalM: 3.0,
  beamMaxDepthMm: 700,
  // A heavy dead factor and a dense concrete: the correction the loop applies
  // to the load is large enough that the section it sized on the first pass has
  // to grow, which is what makes the second pass happen at all.
  deadFactor: 2.0,
  concreteDensity: 40,
  settlePassCap: cap,
);

ColumnsDesign _design({int cap = 6, double reactionKN = 2000}) => ColumnsDesign(
  _config(cap: cap),
  [
    ColumnLocation(
      id: 1,
        xIndex: 0,
        yIndex: 0,
      type: ColumnType.interior,
      reactionKN: reactionKN,
        deadKN: null,
        baseDeadKN: null,
      mxKNm: 300,
      myKNm: 150,
    ),
  ],
);

void main() {
  test('a column that needs two passes settles, and says how many it took', () {
    final d = _design();
    expect(d.groups, isNotEmpty);
    for (final g in d.groups) {
      expect(g.settled, isTrue);
      expect(g.settlePasses, 2);
      expect(g.convergenceCheck, startsWith('OK'));
      expect(g.convergenceCheck, contains('2 passes'));
    }
    expect(d.unsettled, isEmpty);
    expect(d.convergenceRefusal, isNull);
  });

  test('the same column stopped at one pass is refused, not designed', () {
    final d = _design(cap: 1);
    expect(d.groups, isNotEmpty);
    for (final g in d.groups) {
      expect(g.settled, isFalse);
      expect(g.settlePasses, 1);
      expect(g.convergenceCheck, startsWith('REVIEW'));
      expect(g.convergenceCheck, contains('not a design'));
    }
    expect(d.unsettled, hasLength(d.groups.length));
    final refusal = d.convergenceRefusal;
    expect(refusal, isNotNull);
    expect(refusal, contains('did not settle'));
    expect(refusal, contains(d.groups.first.code));
  });

  test('the cap is the loop\'s own count, and the default is six', () {
    const defaults = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, fcu: 30, fy: 400);
    expect(defaults.settlePassCap, 6);
    final d = _design(cap: 6);
    for (final g in d.groups) {
      expect(g.settlePasses, lessThanOrEqualTo(6));
    }
  });
}
