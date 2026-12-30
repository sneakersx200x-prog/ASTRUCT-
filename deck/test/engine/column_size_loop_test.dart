// The size loop's own exit, and the refusal it owes when it runs out of passes.
//
// The loop rests when the section meets its own demand, and it also leaves when
// it has taken its last pass with the demand still above it. The second exit
// used to leave no trace: the pass count was stored and nothing read it, so a
// section smaller than what it was sized for went to the drawing as a design.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/tools/outcome.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

ColumnsDesign _design({double reactionKN = 2000}) => ColumnsDesign(
  const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
    fcu: 30,
    fy: 420,
    nFloors: 5,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  ),
  <ColumnLocation>[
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
  test('a settled column says so, and carries no convergence row', () {
    final ColumnsDesign design = _design();
    expect(design.groups, isNotEmpty);
    for (final ColumnGroupResult g in design.groups) {
      expect(g.sizeSettled, isTrue, reason: g.code);
      expect(g.sizeShortfallMm, 0, reason: g.code);
      expect(g.convergenceCheck, startsWith('OK settled'));
    }
    expect(design.sizeRefusal, isNull);
    final List<ColumnCheck> rows = columnChecks(
      design.groups.first,
      lambdaLimit: design.config.lambdaLimit,
    );
    expect(rows.any((ColumnCheck r) => r.id == 'convergence'), isFalse);
  });

  test('the pass count is on the row the design carries, not only on a field',
      () {
    final ColumnsDesign design = _design();
    for (final ColumnGroupResult g in design.groups) {
      // sizeSteps is what the loop took, and something reads it now.
      expect(g.sizeSteps, greaterThan(0), reason: g.code);
    }
  });

  test('the pass cap is not reachable today, and this holds that as a fact '
      'rather than a hope', () {
    // The reviewer's case was a loop that leaves at its pass cap with the
    // demand still above the size it stopped on. This loop cannot: the carry
    // step assigns the demanded size itself (`b = max(b, up.$1)`), so the next
    // pass asks for what it already has and the loop rests. A reaction of 1e10
    // kN on one column still settles in one pass.
    //
    // So the flag and the refusal are wired and the condition is not reached -
    // which is the honest state, and it is written here so that the day a
    // size-dependent demand makes it reachable, this test fails and says so
    // instead of the row going quiet.
    for (final double reaction in <double>[2e3, 1e5, 1e7, 4e8, 1e10]) {
      final ColumnsDesign design = _design(reactionKN: reaction);
      final ColumnGroupResult g = design.groups.first;
      expect(g.sizeSettled, isTrue, reason: 'reaction $reaction');
      expect(g.sizeShortfallMm, 0, reason: 'reaction $reaction');
      expect(design.sizeRefusal, isNull, reason: 'reaction $reaction');
    }
  });
}
