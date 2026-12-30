// A ke stated below the table's lowest cell.
//
// The table is the route the page allows for an ordinary building; a lower
// factor shortens the effective length and usually comes from a frame analysis.
// That is allowed - the analysis is the sharper number - but it is not a pass:
// the row is a review, the card says the factor needs the analysis that
// produced it, and no ratio turns it green.
import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:flutter_test/flutter_test.dart';

const ColumnsConfig _base = ColumnsConfig(
    brace: BraceState.unbraced,
  fcu: 30,
  fy: 420,
  coverMm: 40,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

SectionCheck _check(ColumnsConfig c) => checkSection(
      bMm: 450,
      hMm: 450,
      config: c,
      designWith: (Map<String, double> ov) => workbookReferenceDesign(c, ov),
    );

void main() {
  test('a ke below the table marks the column and says what would support it',
      () {
    const ColumnsConfig low = ColumnsConfig(
    brace: BraceState.unbraced,
      fcu: 30,
      fy: 420,
      coverMm: 40,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      keManual: 0.60,
    );
    final SectionCheck s = _check(low);
    final ColumnGroupResult g =
        s.groups.firstWhere((ColumnGroupResult r) => r.active);
    expect(g.keMarkTemplate, isNotNull, reason: '0.60 is under the unbraced table');
    expect('${g.keMarkTemplate} ${g.keMarkArgs!.join(' ')}',
        contains('frame analysis'),
        reason: 'the card names what would support the number');
  });

  test('the slenderness row is a review, not a pass, with a ke below the table',
      () {
    const ColumnsConfig low = ColumnsConfig(
    brace: BraceState.unbraced,
      fcu: 30,
      fy: 420,
      coverMm: 40,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      keManual: 0.60,
    );
    final SectionCheck s = _check(low);
    final ColumnGroupResult g =
        s.groups.firstWhere((ColumnGroupResult r) => r.active);
    final ColumnCheck row = columnChecks(g, lambdaLimit: low.lambdaLimit!)
        .firstWhere((ColumnCheck r) => r.id == 'slenderness');
    // The ratio itself is comfortable: the review is the factor, not the
    // slenderness.
    expect(row.value! / row.limit!, lessThan(0.95));
    expect(row.verdict, CheckVerdict.review,
        reason: 'a lower ke is a claim about the frame, and the engineer signs '
            'it however comfortable the ratio looks');
  });

  test('the table route is still a pass when nothing was stated by hand', () {
    final SectionCheck s = _check(_base);
    final ColumnGroupResult g =
        s.groups.firstWhere((ColumnGroupResult r) => r.active);
    expect(g.keMarkTemplate, isNull);
    final ColumnCheck row =
        columnChecks(g, lambdaLimit: _base.lambdaLimit!)
            .firstWhere((ColumnCheck r) => r.id == 'slenderness');
    expect(row.verdict, CheckVerdict.pass);
  });
}
