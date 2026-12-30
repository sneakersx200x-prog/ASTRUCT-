// The convergence row, which only appears when the size did not settle.
//
// It is the one row that reaches a user in his worst moment - the section he
// was given is smaller than what it was sized for - and it carried a finished
// English sentence built in the engine. On an Arabic page that is one language
// inside another: the row now carries a dictionary key and its slots, like the
// ke mark does.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/l10n/l10n.dart';
import '../fixtures/cover_fixture.dart';

ColumnsDesign _design({double reactionKN = 1e5}) => ColumnsDesign(
  const ColumnsConfig(
    brace: BraceState.unbraced,
    coverMm: testCoverMm,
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
  test('the row appears only when the size did not settle', () {
    final ColumnsDesign settling = _design(reactionKN: 2000);
    final ColumnGroupResult a = settling.groups.first;
    expect(a.sizeSettled, isTrue);
    expect(
      columnChecks(a, lambdaLimit: settling.config.lambdaLimit!)
          .map((ColumnCheck r) => r.id),
      isNot(contains('convergence')),
    );

    final ColumnsDesign short = _design();
    final ColumnGroupResult b = short.groups.first;
    expect(b.sizeSettled, isFalse);
    expect(
      columnChecks(b, lambdaLimit: short.config.lambdaLimit!)
          .map((ColumnCheck r) => r.id),
      contains('convergence'),
    );
  });

  test('the row carries a key the dictionary holds, not a finished sentence',
      () {
    final ColumnsDesign design = _design();
    final ColumnGroupResult g = design.groups.first;
    final ColumnCheck row = columnChecks(g, lambdaLimit: design.config.lambdaLimit!)
        .firstWhere((ColumnCheck r) => r.id == 'convergence');
    expect(row.noteText, isEmpty);
    expect(row.noteKey, kConvergenceShortfall);
    expect(row.noteArgs, <String>['5400']);
    expect(row.verdict.name, 'review');
    expect(row.value, 5400);
    // The page resolves the key, and the slots land in the sentence: the
    // numbers are part of the note, not a second copy of it.
    final String note = trf(row.noteKey, row.noteArgs);
    expect(note, contains('5400'));
    expect(note, isNot(contains('{')));
  });
}
