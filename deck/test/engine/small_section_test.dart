// A section that cannot hold what the design put in it.
//
// The card printed four failures and drew the bars anyway: a 300 x 300 column
// carrying 2963 kN came out with 66 bars, a clear gap of -2.8 mm and 14.74 %
// steel against a 6 % ceiling. The gap row said PASS, because a floor compared
// by dividing its limit by a negative number gives a negative ratio.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

const ColumnsConfig _config = ColumnsConfig(
    brace: BraceState.unbraced,
  coverMm: testCoverMm,
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

SectionCheck _check(double bMm, double hMm, double pu) => checkSection(
  bMm: bMm,
  hMm: hMm,
  config: _config,
  designWith: (Map<String, double> ov) => workbookReferenceDesign(
    _config,
    <String, double>{...ov, 'C1-G1:pu': pu},
  ),
);

void main() {
  test('a 300 square under 2963 kN is a section that is too small', () {
    final SectionCheck s = _check(300, 300, 2963.25);
    final ColumnGroupResult g =
        s.groups.firstWhere((ColumnGroupResult r) => r.active);
    expect(g.sectionTooSmall, isTrue);
    expect(g.barCount, greaterThan(g.barsThePerimeterHolds));
    expect(g.steelPct, greaterThan(g.steelMaxPct));
    expect(g.clearBarSpacingMm, lessThan(0),
        reason: 'the case does not reproduce the impossible geometry');
  });

  test('the row says it in one sentence, and the gap row stops passing', () {
    final SectionCheck s = _check(300, 300, 2963.25);
    final ColumnGroupResult g =
        s.groups.firstWhere((ColumnGroupResult r) => r.active);
    final List<ColumnCheck> rows = columnChecks(
      g,
      // Not null here: this fixture states the bracing, and a design with
      // no stated bracing carries no groups at all - so a group in hand is
      // a group whose cap was read.
      lambdaLimit: s.design.config.lambdaLimit!,
    );
    final ColumnCheck small = rows.firstWhere((ColumnCheck r) => r.id == 'small_section');
    expect(small.verdict, CheckVerdict.fail);
    expect(small.value, g.barCount.toDouble());
    expect(small.limit, g.barsThePerimeterHolds);
    // The defect inside the defect: a gap of minus three millimetres passed a
    // floor of sixteen. It cannot.
    final ColumnCheck gap = rows.firstWhere((ColumnCheck r) => r.id == 'bar_spacing');
    expect(gap.verdict, CheckVerdict.fail);
  });

  test('the section the engine designs has no such row', () {
    final SectionCheck s = _check(450, 450, 403.6);
    for (final ColumnGroupResult g in s.groups.where((ColumnGroupResult r) => r.active)) {
      expect(g.sectionTooSmall, isFalse);
      expect(
        columnChecks(g, lambdaLimit: s.design.config.lambdaLimit!)
            .where((ColumnCheck r) => r.id == 'small_section'),
        isEmpty,
      );
    }
  });
}
