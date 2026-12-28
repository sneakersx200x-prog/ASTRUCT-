// C1-G1 before and after Eq [6-33a].
//
// As the project states it (case 1 at both ends) C1-G1 has a cell in both
// tables and 6-33a never runs. The column the change is about is the one with a
// case-4 end, which had no cell and therefore no design at all.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

ColumnsDesign _design({required ColumnEndCase bottom, double? alphaTop, double? alphaBottom}) =>
    ColumnsDesign(
      ColumnsConfig(
        fcu: 30,
        fy: 420,
        nFloors: 5,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: bottom,
        alphaTop: alphaTop,
        alphaBottom: alphaBottom,
      ),
      <ColumnLocation>[
        ColumnLocation(
          id: 1,
          type: ColumnType.corner,
          reactionKN: 190.040735711,
          deadKN: null,
          mxKNm: 62.508229167,
          myKNm: 100.328672917,
        ),
      ],
    );

void main() {
  test('C1-G1: the stated ends, and the case-4 end with the general route', () {
    final ColumnsDesign stated = _design(bottom: ColumnEndCase.one);
    final ColumnGroupResult g1 = stated.groups.first;
    // ignore: avoid_print
    print('stated (1/1): H0/H ${stated.config.effectiveLength.ratio}, '
        '${g1.bMm.toInt()}x${g1.hMm.toInt()}, steel ${g1.steelKg.toStringAsFixed(0)} kg');

    final ColumnsDesign refused = _design(bottom: ColumnEndCase.four);
    // ignore: avoid_print
    print('case-4 bottom, no alpha: ${refused.groups.isEmpty ? "no design" : "designed"} '
        '— ${refused.config.effectiveLength.refusalKey}');

    final ColumnsDesign general = _design(
      bottom: ColumnEndCase.four,
      alphaTop: 2,
      alphaBottom: 3,
    );
    expect(general.groups, isNotEmpty);
    final ColumnGroupResult g2 = general.groups.first;
    // ignore: avoid_print
    print('case-4 bottom, alpha 2/3: H0/H '
        '${general.config.effectiveLength.ratio}, '
        '${g2.bMm.toInt()}x${g2.hMm.toInt()}, steel ${g2.steelKg.toStringAsFixed(0)} kg');
    // Unbraced, so the route is 6-34: 1.0 + 0.15 (alpha_1 + alpha_2) with
    // alpha = 10 at the case-1 top end and the stated 3 at the case-4 bottom
    // gives 2.95, and 2.0 + 0.3 (alpha_min = 3) gives 2.90. The smaller wins.
    expect(general.config.effectiveLength.ratio, closeTo(2.90, 1e-12));
  });
}
