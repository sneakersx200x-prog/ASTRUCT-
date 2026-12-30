// The engineer's section limit is a decision, not a suggestion.
//
// The engine grew a column past the limit entered on the card and said nothing:
// `maxDimMm` was copied by every config constructor and read by nothing in the
// sizing loop. A 3000 kN column came out 1150 mm with the limit at 1000.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

ColumnsConfig _config({double maxDimMm = 1000}) => ColumnsConfig(
    brace: BraceState.unbraced,
  coverMm: testCoverMm,
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
  maxDimMm: maxDimMm,
);

ColumnsDesign _oneColumn(double reactionKN, ColumnsConfig c) => ColumnsDesign(
  c,
  <ColumnLocation>[
    ColumnLocation(
      id: 1,
      xIndex: 0,
      yIndex: 0,
      type: ColumnType.of(1),
      reactionKN: reactionKN,
      deadKN: null,
      baseDeadKN: null,
      mxKNm: reactionKN * 0.15,
      myKNm: reactionKN * 0.15,
    ),
  ],
);

void main() {
  test('a section inside the limit is not capped and says nothing', () {
    final ColumnsDesign d = _oneColumn(500, _config(maxDimMm: 1000));
    final ColumnGroupResult g = d.groups.firstWhere((r) => r.active);
    expect(g.cappedByMaxDimMm, isFalse);
    expect(g.bMm, lessThanOrEqualTo(1000));
    expect(
      // Not null here: this fixture states the bracing, and a design with
      // no stated bracing carries no groups at all - so a group in hand is
      // a group whose cap was read.
      columnChecks(g, lambdaLimit: d.config.lambdaLimit!)
          .where((ColumnCheck r) => r.id == 'max_dim'),
      isEmpty,
    );
  });

  test('a section that would pass the limit stops at it and names it', () {
    // 3000 kN asks for 1150 mm on an unlimited config; with the limit at 900
    // the design stops at 900 and the row is the engineer's own number.
    final ColumnsDesign d = _oneColumn(3000, _config(maxDimMm: 900));
    final ColumnGroupResult g = d.groups.firstWhere((r) => r.active);
    expect(g.cappedByMaxDimMm, isTrue, reason: 'the limit was passed in silence');
    expect(g.bMm, lessThanOrEqualTo(900));
    expect(g.hMm, lessThanOrEqualTo(900));
    final ColumnCheck row = columnChecks(
      g,
      lambdaLimit: d.config.lambdaLimit!,
    ).firstWhere((ColumnCheck r) => r.id == 'max_dim');
    expect(row.verdict, CheckVerdict.fail);
    expect(row.limit, 900);
    expect(row.value, greaterThan(0));
    expect(row.noteArgs, contains('900'));
  });
}
