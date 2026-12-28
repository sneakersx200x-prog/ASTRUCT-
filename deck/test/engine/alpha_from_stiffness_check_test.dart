// Does anything compute alpha from Eq [6-35]?
//
// The equation is alpha = sum(E_c I_c / H_o) / sum(E_c I_b / L_b) over the
// members meeting a joint. The engine now computes it from the members
// (joint_stiffness.dart) and takes the general route whenever both ends have an
// alpha; the tables stay as the comparison. This test measures what the three
// routes give on a corner column and an interior one.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

ColumnsDesign _design({
  required ColumnType type,
  required double reactionKN,
  required double mxKNm,
  required double myKNm,
  required ColumnEndCase bottom,
  ColumnEndCase top = ColumnEndCase.one,
  double? alphaTop,
  double? alphaBottom,
}) =>
    ColumnsDesign(
      ColumnsConfig(
        fcu: 30,
        fy: 420,
        nFloors: 5,
        topEndCase: top,
        bottomEndCase: bottom,
        alphaTop: alphaTop,
        alphaBottom: alphaBottom,
      ),
      <ColumnLocation>[
        ColumnLocation(
          id: 1,
          type: type,
          reactionKN: reactionKN,
          deadKN: null,
          mxKNm: mxKNm,
          myKNm: myKNm,
        ),
      ],
    );

void _report(String label, ColumnsDesign d) {
  final EffectiveLength e = d.config.effectiveLength;
  if (d.groups.isEmpty) {
    // ignore: avoid_print
    print('$label: no design — ${e.refusalKey}');
    return;
  }
  final ColumnGroupResult g = d.groups.first;
  // ignore: avoid_print
  print('$label: H0/H ${e.ratio?.toStringAsFixed(3)} '
      '(${e.source}) · ${g.bMm.toInt()}x${g.hMm.toInt()} · '
      'steel ${g.steelKg.toStringAsFixed(0)} kg');
}

void main() {
  test('corner and interior: the table route and the general route', () {
    // Corner C1 and interior C5 of the sheet's own 24 columns.
    for (final (String name, ColumnType type, double n, double mx, double my)
        in <(String, ColumnType, double, double, double)>[
      ('C1 corner', ColumnType.corner, 190.040735711, 62.508229167,
          100.328672917),
      ('C5 interior', ColumnType.interior, 363.047676201, 72.548177083, 0),
    ]) {
      // The table: bottom case 1, cell (top 1, bottom 1) of table 6-10-1-ب.
      _report('$name · table (1,1)',
          _design(type: type, reactionKN: n, mxKNm: mx, myKNm: my,
              bottom: ColumnEndCase.one));
      // The general route: bottom case 4, alpha stated at both ends.
      _report('$name · 6-34 alpha 2/3',
          _design(type: type, reactionKN: n, mxKNm: mx, myKNm: my,
              bottom: ColumnEndCase.four, alphaTop: 2, alphaBottom: 3));
      // A case-4 TOP with bottom 1: the table prints 2.20 for that pair.
      _report('$name · table (4,1) = 2.20',
          _design(type: type, reactionKN: n, mxKNm: mx, myKNm: my,
              bottom: ColumnEndCase.one, top: ColumnEndCase.four));
    }
  });
}
