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

ColumnsDesign _design({double reactionKN = 2000, double maxDimMm = 1000}) =>
    ColumnsDesign(
  ColumnsConfig(
    maxDimMm: maxDimMm,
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
      lambdaLimit: design.config.lambdaLimit!,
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
    // The dimension limit is lifted here, and that is the point: with the
    // fixture's default 1000 mm a reaction of 1e5 kN stops at the limit, and
    // `sizeSettled` goes false for a reason that has nothing to do with the
    // pass cap. Two exits, two tests. This one asks the pass cap alone.
    for (final double reaction in <double>[2e3, 1e5, 1e7, 4e8, 1e10]) {
      // Lifted past any section this fixture can reach: at 100000 mm the
      // 4e8 and 1e10 reactions hit the lifted limit instead, and that is the
      // dimension exit again, not the pass cap.
      final ColumnsDesign design =
          _design(reactionKN: reaction, maxDimMm: 1e7);
      final ColumnGroupResult g = design.groups.first;
      expect(g.sizeSettled, isTrue, reason: 'reaction $reaction');
      expect(g.sizeShortfallMm, 0, reason: 'reaction $reaction');
      expect(design.sizeRefusal, isNull, reason: 'reaction $reaction');
    }
  });

  test('the refusal names the cap the loop actually stops at', () {
    // It printed 44 while the loop stopped at 6: a user read a limit the code
    // never used. The number in the refusal and the number in the loop are the
    // same constant now, and this holds them together.
    final ColumnsDesign design = _design(reactionKN: 1e5);
    final Refused<ColumnGroupResult>? refusal = design.sizeRefusal;
    expect(refusal, isNotNull);
    expect(refusal!.numbers[RefusalKeys.limit], kSizeMaxPasses.toDouble());
    // Eight, and the number is measured rather than chosen: a ten-storey
    // building's sections stop changing at pass 6, so a cap of six never ran
    // the pass that would have seen it and reported a settled design as still
    // moving. Nothing oscillated in twelve passes.
    expect(kSizeMaxPasses, 8);
    expect(refusal.numbers[RefusalKeys.passes], greaterThan(0));
    expect(refusal.numbers[RefusalKeys.shortfall], greaterThan(0));
  });

  test('a design that stops at the entered dimension limit says so, and that '
      'is not the pass cap', () {
    // The other exit: the section the demand needs is larger than the limit the
    // engineer entered, so the design stops there. It is a deliberate stop, not
    // a loop that ran out of passes, and the row that carries it is `max_dim`.
    final ColumnsDesign design = _design(reactionKN: 1e5);
    final ColumnGroupResult g = design.groups.first;
    expect(g.cappedByMaxDimMm, isTrue);
    expect(g.sizeSettled, isFalse);
    expect(g.sizeShortfallMm, greaterThan(0));
    expect(design.sizeRefusal, isNotNull);
    final List<ColumnCheck> rows =
        columnChecks(g, lambdaLimit: design.config.lambdaLimit!);
    final ColumnCheck limit =
        rows.firstWhere((ColumnCheck r) => r.id == 'max_dim');
    // Both numbers with their names: the limit the engineer entered, and the
    // size the design needs. The row used to print the size it stopped on, so
    // its number said 1000 while its sentence said 6400.
    expect(limit.limit, 1000);
    expect(limit.value, 6400);
    // And the convergence row is there too, because the section did not meet
    // its demand - but the reason is the limit, which `max_dim` names.
    expect(rows.any((ColumnCheck r) => r.id == 'convergence'), isTrue);
  });
}
