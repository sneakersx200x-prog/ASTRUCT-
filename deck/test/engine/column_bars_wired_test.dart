// The clause's bar count reaches the engine, and the ceiling is counted beside
// it.
//
// cl 6-4-7 item و, p.6-55: a side over 300 mm may not be detailed with corner
// bars alone, and intermediate bars sit no more than 250 mm apart. The rule was
// written and tested and called from nowhere, so no column in a building
// carried it. These tests hold the wiring: the engine's count is the larger of
// the area's and the clause's, the mass follows the count that is drawn, and
// the ceiling of item ب is a row of its own rather than a replacement.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/tools/column_bars.dart';
import '../fixtures/cover_fixture.dart';

ColumnsConfig _config() => ColumnsConfig(coverMm: testCoverMm, 
      fcu: 30,
      fy: 420,
      hGroundM: 3.1,
      hTypicalM: 3.1,
      beamMaxDepthMm: 300,
      braceX: BraceState.braced,
      braceY: BraceState.braced,
      braceWallsConcrete: true,
      braceSymmetric: true,
      braceNoLargeOpenings: true,
      braceNoSuddenStiffness: true,
      braceUniformLoads: true,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      minDimMm: 600,
    );

ColumnGroupResult _group() => ColumnsDesign(_config(), <ColumnLocation>[
      ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: 200,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 10,
        myKNm: 10,
      ),
    ]).groups.last;

void main() {
  test('a 600 square carries the bars the clause puts on its faces, not four '
      'corner bars', () {
    final ColumnGroupResult g = _group();
    final ({int bars, double spacingMm, bool cornerOnly}) layout =
        columnLongitudinalLayout(bMm: g.bMm, hMm: g.hMm);
    expect(layout.cornerOnly, isFalse, reason: 'a 600 side is over 300 mm');
    expect(g.barCount, greaterThanOrEqualTo(layout.bars));
    expect(g.barCount, greaterThan(4));
  });

  test('the mass follows the count that is drawn', () {
    final ColumnGroupResult g = _group();
    final double perBar =
        g.groupHeightM * g.barDiaMm * g.barDiaMm / 162.2;
    expect(g.mainSteelKg, greaterThanOrEqualTo(g.barCount * perBar - 1e-6),
        reason: 'the mass still divided a count the section does not carry');
  });

  test('the ceiling is counted beside the steel, not in place of the count', () {
    final ColumnGroupResult g = _group();
    expect(g.steelClauseCeilingPct, closeTo(4.0, 1e-9),
        reason: 'an interior column: 4 % of the gross section');
    expect(g.steelPct, greaterThan(0));
    expect(g.steelOverClauseCeiling, isFalse);
    // And the count the clause forced is still the count on the row.
    expect(g.barCount, greaterThan(4));
  });
}
