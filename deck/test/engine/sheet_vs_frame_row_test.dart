// The comparison row: the sheet's halved moment and the frame's whole one,
// side by side on the same row.
//
// The decision of 26 December kept the sheet's x0.5 as a comparison row rather
// than a design value, so that an engineer comparing the app with the sheet
// sees the difference and its cause. This is the guard that the row survives
// and keeps the two numbers it exists for.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

void main() {
  final ColumnsDesign d = workbookReferenceDesign(_config);
  final Map<String, ColumnGroupResult> byCode = <String, ColumnGroupResult>{
    for (final ColumnGroupResult g in d.groups) g.code: g,
  };

  test('C1-G1: 31.25 on the sheet, 62.51 from the frame', () {
    final ColumnGroupResult g = byCode['C1-G1']!;
    // Calc!B51 / Calc!B401 joint moments 62.508 and 100.329 kN·m; the sheet
    // halves every group but the top one.
    expect(g.sheetMxKNm, closeTo(31.254, 1e-3));
    expect(g.mxKNm, closeTo(62.508, 1e-3));
    expect(g.sheetMyKNm, closeTo(50.164, 1e-3));
    expect(g.myKNm, closeTo(100.329, 1e-3));
  });

  test('the row is the sheet, and nothing is sized on it', () {
    final ColumnGroupResult g = byCode['C1-G1']!;
    // The design moment is the frame's - raised by the minimum eccentricity
    // where that governs, never cut to the sheet's half.
    expect(g.mdXKNm, greaterThanOrEqualTo(g.mxKNm - 1e-9));
    expect(g.mdXKNm, greaterThan(g.sheetMxKNm));
    expect(g.sheetMxKNm * 2, closeTo(g.mxKNm, 1e-9));
  });

  test('every group whose two numbers differ is on the row', () {
    final List<ColumnGroupResult> differing = d.groups
        .where((ColumnGroupResult g) =>
            (g.sheetMxKNm - g.mxKNm).abs() > 1e-6 ||
            (g.sheetMyKNm - g.myKNm).abs() > 1e-6)
        .toList();
    expect(differing, isNotEmpty);
    for (final ColumnGroupResult g in differing) {
      // The top group is the one the sheet did not halve; it must not be here.
      expect(g.sheetMxKNm, closeTo(g.mxKNm / 2, 1e-6), reason: g.code);
    }
  });
}
