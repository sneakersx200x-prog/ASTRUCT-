// The bar is a design output, not an input.
//
// The engine designed every column at the one diameter the config carried, and
// where that bar did not fit the section the loop had already sized it printed
// the failing row - a row about a bar nobody chose. The diameter is now tried:
// the configured bar first, then the candidates, and the location keeps the
// first bar its own rows pass at.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import '../fixtures/cover_fixture.dart';

const ColumnsConfig _config = ColumnsConfig(
    brace: BraceState.unbraced,
  coverMm: testCoverMm,
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

void main() {
  test('a design that passes keeps the bar the config carries', () {
    // The reference building passes every row at the configured bar, so this
    // is the no-change half: the diameter the engineer set is the diameter the
    // drawing gets. A switch here would be the engine rewriting a column that
    // had nothing wrong with it.
    final ColumnsDesign d = workbookReferenceDesign(_config);
    final List<ColumnGroupResult> live =
        d.groups.where((ColumnGroupResult g) => g.active).toList();
    expect(live, isNotEmpty);
    for (final ColumnGroupResult g in live) {
      expect(g.barDiaMm, _config.barDiaMm, reason: '${g.code} came out at another bar');
    }
  });

  test('another bar is the same config with one number changed', () {
    final ColumnsConfig c = _config.withBarDiameter(20);
    expect(c.barDiaMm, 20);
    expect(c.fcu, _config.fcu);
    expect(c.fy, _config.fy);
    expect(c.coverMm, _config.coverMm);
    expect(c.stirrupDiaMm, _config.stirrupDiaMm);
    expect(c.minDimMm, _config.minDimMm);
    expect(c.maxDimMm, _config.maxDimMm);
    expect(c.topEndCase, _config.topEndCase);
    expect(c.bottomEndCase, _config.bottomEndCase);
    expect(c.lambdaLimit, _config.lambdaLimit);
    expect(c.missing, _config.missing);
  });

  test('the candidates are the four bars, smallest first', () {
    expect(kColumnBarCandidates, <double>[12, 16, 20, 25]);
  });
}
