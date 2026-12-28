// What the sheet's x0.5 costs on the workbook's own 24 columns.
//
// The decision of 26 December took the halving out of the design path and kept
// it as the comparison row. This measures the price on the sheet's own building:
// the 24 locations of `workbookReferenceDesign`, designed on the frame's whole
// moment and again on half of it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

import 'measurement_log.dart';

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

ColumnLocation _halved(ColumnLocation l) => ColumnLocation(
      id: l.id,
      type: l.type,
      reactionKN: l.reactionKN,
      deadKN: l.deadKN,
      mxKNm: l.mxKNm / 2,
      myKNm: l.myKNm / 2,
      mxByStoreyKNm: <double>[for (final double m in l.mxByStoreyKNm) m / 2],
      myByStoreyKNm: <double>[for (final double m in l.myByStoreyKNm) m / 2],
      sourceCells: l.sourceCells,
      floors: l.floors,
      fromFloor: l.fromFloor,
    );

void main() {
  test('the 24 sheet columns: what the half changes', () {
    final ColumnsDesign whole = workbookReferenceDesign(_config);
    final List<ColumnLocation> halfLocations =
        <ColumnLocation>[for (final ColumnLocation l in whole.locations) _halved(l)];
    final ColumnsDesign half = ColumnsDesign(_config, halfLocations);

    final Map<String, ColumnGroupResult> halfByCode = <String, ColumnGroupResult>{
      for (final ColumnGroupResult g in half.groups) g.code: g,
    };
    var rows = 0;
    var changed = 0;
    var grew = 0;
    var worstStep = 0;
    String worstCode = '';
    double steelWhole = 0;
    double steelHalf = 0;
    for (final ColumnGroupResult g in whole.groups) {
      if (!g.active) continue;
      rows++;
      steelWhole += g.steelKg;
      final ColumnGroupResult? h = halfByCode[g.code];
      if (h == null) continue;
      steelHalf += h.steelKg;
      if (h.bMm != g.bMm || h.hMm != g.hMm) {
        changed++;
        final int step = (g.bMm - h.bMm).round().abs() +
            (g.hMm - h.hMm).round().abs();
        if (g.hMm > h.hMm) grew++;
        if (step > worstStep) {
          worstStep = step;
          worstCode = '${g.code}: ${h.bMm.toInt()}x${h.hMm.toInt()} -> '
              '${g.bMm.toInt()}x${g.hMm.toInt()}';
        }
      }
    }
    // ignore: avoid_print
    print('rows $rows: section changed in $changed, grew in $grew; '
        'steel ${steelHalf.toStringAsFixed(0)} -> ${steelWhole.toStringAsFixed(0)} kg '
        '(${((steelWhole - steelHalf) / steelHalf * 100).toStringAsFixed(1)}%)');
    // ignore: avoid_print
    print('largest step $worstCode');
    // ignore: avoid_print
    print('concrete ${half.concreteM3.toStringAsFixed(2)} -> '
        '${whole.concreteM3.toStringAsFixed(2)} m3 '
        '(${((whole.concreteM3 - half.concreteM3) / half.concreteM3 * 100).toStringAsFixed(1)}%)');
    final ColumnGroupResult c1 = whole.groups.firstWhere(
        (ColumnGroupResult g) => g.code == 'C1-G1');
    // ignore: avoid_print
    print('C1-G1 sheet ${c1.sheetMxKNm.toStringAsFixed(2)} -> frame '
        '${c1.mxKNm.toStringAsFixed(2)} kNm, mdX ${c1.mdXKNm.toStringAsFixed(2)}, '
        '${c1.bMm.toInt()}x${c1.hMm.toInt()}, steel ${c1.steelKg.toStringAsFixed(0)} kg');
    recordMeasurement('columns-halving', 'The sheet x0.5 against the frame', <String>[
      'Rows: $rows, section changed in $changed, grew in $grew.',
      'Steel: ${steelHalf.toStringAsFixed(0)} -> '
          '${steelWhole.toStringAsFixed(0)} kg '
          '(${((steelWhole - steelHalf) / steelHalf * 100).toStringAsFixed(1)}%).',
      'Concrete: ${half.concreteM3.toStringAsFixed(2)} -> '
          '${whole.concreteM3.toStringAsFixed(2)} m3 '
          '(${((whole.concreteM3 - half.concreteM3) / half.concreteM3 * 100).toStringAsFixed(1)}%).',
      'Largest step: $worstCode.',
      'C1-G1: sheet ${c1.sheetMxKNm.toStringAsFixed(2)} -> frame '
          '${c1.mxKNm.toStringAsFixed(2)} kNm, mdX ${c1.mdXKNm.toStringAsFixed(2)}, '
          '${c1.bMm.toInt()}x${c1.hMm.toInt()}, steel '
          '${c1.steelKg.toStringAsFixed(0)} kg.',
    ]);
    // The numbers this test exists for.
    expect(rows, 24);
    expect(changed, 18);
    expect(steelHalf, closeTo(3215, 1));
    expect(steelWhole, closeTo(4580, 1));
  });
}
