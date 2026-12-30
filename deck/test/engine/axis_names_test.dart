import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_grid.dart';
import 'package:astruct/engine/design/model/axis_names.dart';
import 'package:astruct/engine/design/model/building_model.dart';

// A plan's axes are named once: the numbers along X, the letters along Y. The
// sheet, the card that opens on a column and the 3D all have to say the same
// name for the same axis, so the names are made in one place and this test
// holds the sheet and the model to it.
void main() {
  BuildingModel model() => BuildingModel.forTests(
        xSpans: const [5, 5, 5],
        ySpans: const [6, 6],
        floors: 5,
      );

  test('X is numbered and Y is lettered, as the plates print them', () {
    expect([for (var i = 0; i < 4; i++) xAxisName(i)], <String>['1', '2', '3', '4']);
    expect([for (var j = 0; j < 3; j++) yAxisName(j)], <String>['A', 'B', 'C']);
    expect(yAxisName(25), 'Z');
    expect(yAxisName(26), 'AA', reason: 'the twenty-seventh axis is AA, not A1');
  });

  test('a crossing is written Y then X: B-2, not 2-B', () {
    expect(axisCrossing(1, 1), 'B-2');
    expect(axisCrossing(0, 0), 'A-1');
  });

  test('the sheet and the model print the same name for the same axis', () {
    final BuildingModel m = model();
    for (var i = 0; i < m.xLines.length; i++) {
      expect(m.xLabel(i), SheetGrid.numberAt(i),
          reason: 'X axis $i is two names: one on the sheet, one on the card');
    }
    for (var j = 0; j < m.yLines.length; j++) {
      expect(m.yLabel(j), SheetGrid.letterAt(j),
          reason: 'Y axis $j is two names: one on the sheet, one on the card');
    }
  });

  test('every column of the reference building has its own crossing', () {
    final BuildingModel m = model();
    final Set<String> seen = <String>{};
    for (final ColumnNode c in m.columns) {
      final String crossing = m.crossingAt(c.i, c.j);
      expect(crossing, m.crossingAt(c.i, c.j));
      expect(seen.add(crossing), isTrue,
          reason: '${c.id} and another column both stand on $crossing');
      expect(crossing, '${m.yLabel(c.j)}-${m.xLabel(c.i)}',
          reason: '${c.id} is not named at the crossing it stands on');
    }
    expect(seen, hasLength(m.columns.length));
  });
}
