import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';

import '../fixtures/cover_fixture.dart';

// A column's place on the plan is its identity: the 3D, the drawing and the
// design have to name the same column. The order a design lists its columns in
// is not that identity - one column the frame never reaches and every later
// column is named wrongly - so the position is stated on the location itself
// and checked here against the model's own grid.
void main() {
  BuildingModel model() => BuildingModel.forTests(
        xSpans: const [5, 5, 5],
        ySpans: const [6, 6],
        floors: 5,
      );

  const ColumnsConfig config = ColumnsConfig(
    brace: BraceState.unbraced,
    coverMm: testCoverMm,
    fcu: 30,
    fy: 400,
    nFloors: 5,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  );

  test('every designed column states the crossing it stands on', () {
    final BuildingModel m = model();
    final ColumnsDesign design = modelColumnDesign(m, const [], config);
    expect(design.locations, isNotEmpty);

    for (final ColumnLocation loc in design.locations) {
      final String name = 'C${loc.id}';
      expect(loc.xIndex, inInclusiveRange(0, m.xLines.length - 1),
          reason: '$name names no X line of the grid');
      expect(loc.yIndex, inInclusiveRange(0, m.yLines.length - 1),
          reason: '$name names no Y line of the grid');
      final ColumnNode node =
          m.columns.firstWhere((ColumnNode c) => c.id == name);
      expect(loc.xIndex, node.i, reason: '$name is designed off its own X line');
      expect(loc.yIndex, node.j, reason: '$name is designed off its own Y line');
    }
  });

  test('no two columns of the reference building stand on the same crossing',
      () {
    final BuildingModel m = model();
    final ColumnsDesign design = modelColumnDesign(m, const [], config);
    final Set<String> seen = <String>{};
    for (final ColumnLocation loc in design.locations) {
      expect(seen.add('${loc.xIndex},${loc.yIndex}'), isTrue,
          reason: 'C${loc.id} stands where another column already stands');
    }
  });

  test('the workbook reference takes its crossings from the sheet, not an order',
      () {
    // The sheet names its four X lines B, C, D, E and its three Y lines by the
    // row of the cell: 51, 101, 151. The first cell of a column's pair names
    // both, and the second cell is the moment it takes from the other line -
    // a force, not a position. The position is read off the sheet, never
    // counted from the order the twelve are listed in.
    const Map<String, int> letters = <String, int>{
      'B': 0,
      'C': 1,
      'D': 2,
      'E': 3,
    };
    const Map<int, int> rows = <int, int>{51: 0, 101: 1, 151: 2};

    final ColumnsDesign design = workbookReferenceDesign(config);
    expect(design.locations, hasLength(12));

    for (final ColumnLocation loc in design.locations) {
      final String xCell = loc.sourceCells
          .split('+')
          .first
          .replaceAll('Calc!', '');
      final int x = letters[xCell.substring(0, 1)]!;
      final int y = rows[int.parse(xCell.substring(1))]!;
      expect(loc.xIndex, x,
          reason: 'C${loc.id} says X index ${loc.xIndex} but its cells name $xCell');
      expect(loc.yIndex, y,
          reason: 'C${loc.id} says Y index ${loc.yIndex} but its cell names $xCell');
    }
  });
}
