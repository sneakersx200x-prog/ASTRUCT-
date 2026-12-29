// One column, two axes, two effective lengths.
//
// A building braced in X and not in Y holds its column about one axis and not
// the other: 0.75 about the braced one, 1.20 about the other. The engine read
// one ratio and used it about both axes, so the direction the engineer answered
// for was thrown away - and the axis nothing was holding was sized on the
// shorter length.
//
// The proof is a section that moves: the same column, the same loads, braced in
// X only against unbraced in both, comes out smaller about X and the same about
// Y.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import '../fixtures/cover_fixture.dart';

ColumnsConfig _config({required BraceState x, required BraceState y}) =>
    ColumnsConfig(coverMm: testCoverMm, 
      fcu: 30,
      fy: 420,
      // A tall storey, so the slenderness about each axis is past the cap and
      // the second-order term is what the section is decided on.
      hGroundM: 6.0,
      hTypicalM: 6.0,
      beamMaxDepthMm: 300,
      braceX: x,
      braceY: y,
      braceWallsConcrete: true,
      braceSymmetric: true,
      braceNoLargeOpenings: true,
      braceNoSuddenStiffness: true,
      braceUniformLoads: true,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );

ColumnsDesign _design(ColumnsConfig c, {double reactionKN = 900}) =>
    ColumnsDesign(c, <ColumnLocation>[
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
    ]);

void main() {
  test('the two axes carry their own ratio', () {
    final ColumnsConfig c = _config(
      x: BraceState.braced,
      y: BraceState.unbraced,
    );
    expect(c.effectiveLengthX.ratio, 0.75);
    expect(c.effectiveLengthY.ratio, 1.20);
    // The governing one is the longer, for the callers that print one number.
    expect(c.effectiveLength.ratio, 1.20);
  });

  test('braced in X only comes out smaller about X than unbraced in both', () {
    final ColumnGroupResult bracedX =
        _design(_config(x: BraceState.braced, y: BraceState.unbraced))
            .groups
            .last;
    final ColumnGroupResult both =
        _design(_config(x: BraceState.unbraced, y: BraceState.unbraced))
            .groups
            .last;
    expect(bracedX.bMm, lessThan(both.bMm),
        reason: 'the braced direction was not read: ${bracedX.bMm} against '
            '${both.bMm}');
    // h follows b at an area ratio of 1, so it moves with it: the proof is the
    // side the braced direction sizes, and the side the other one does not
    // reach past.
    expect(bracedX.hMm, lessThan(both.hMm));
  });

  test('braced in both directions is smaller about both axes than unbraced in '
      'both', () {
    final ColumnGroupResult bothBraced =
        _design(_config(x: BraceState.braced, y: BraceState.braced)).groups.last;
    final ColumnGroupResult bothUnbraced =
        _design(_config(x: BraceState.unbraced, y: BraceState.unbraced))
            .groups
            .last;
    expect(bothBraced.bMm, lessThanOrEqualTo(bothUnbraced.bMm));
    expect(bothBraced.hMm, lessThanOrEqualTo(bothUnbraced.hMm));
  });

  test('the tall-storey case the report quotes, pinned by its numbers', () {
    final ColumnsConfig before = _config(
      x: BraceState.unbraced,
      y: BraceState.unbraced,
    );
    final ColumnsConfig after = _config(
      x: BraceState.braced,
      y: BraceState.unbraced,
    );
    expect(after.effectiveLengthX.ratio, 0.75);
    expect(after.effectiveLengthY.ratio, 1.20);
    final ColumnGroupResult b = _design(before).groups.last;
    final ColumnGroupResult a = _design(after).groups.last;
    expect(b.bMm, 700);
    expect(b.hMm, 700);
    expect(a.bMm, 650);
    expect(a.hMm, 650);
    expect(a.steelKg, greaterThan(b.steelKg));
    expect(a.axialUtil, lessThanOrEqualTo(1.0));
  });
}
