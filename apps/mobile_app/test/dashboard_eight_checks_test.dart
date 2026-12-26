import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/aggregate_engine.dart';
import 'package:astruct/cover_inputs.dart' show AggregateType;
import 'package:astruct/design/results_board.dart';
import 'package:astruct/results_board_feed.dart';

void main() {
  test('a project with no fire period gets the engine\'s own row, not a limit',
      () {
    final check = columnDimensionCheck(
      leastMm: 500,
      kind: AggregateType.siliceous,
      fireHours: null,
    );
    final rows = eightCheckRows({
      'column dimension': boardRowsFromColumnDimensions([check]),
    });
    final column = rows.firstWhere((r) => r.label.contains('العمود') ||
        r.label.contains('column'));
    expect(column.state, BoardState.notComputed);
    expect(column.reason, isNotNull);
    // The reason names the missing input; it does not print a limit nobody read.
    expect(column.reason!, contains('حريق'));
    expect(column.minLimit, isNull);
  });

  test('a project with a fire period computes the column against the table',
      () {
    final check = columnDimensionCheck(
      leastMm: 500,
      kind: AggregateType.siliceous,
      fireHours: 2,
    );
    final rows = eightCheckRows({
      'column dimension': boardRowsFromColumnDimensions([check]),
    });
    final column = rows.firstWhere((r) => r.label.contains('العمود') ||
        r.label.contains('column'));
    expect(column.state, BoardState.ok);
    expect(column.minLimit, isNotNull);
    expect(column.utilisation, isNotNull);
  });

  test('a family with no input prints one row that names its field', () {
    final rows = eightCheckRows(const {});
    expect(rows.length, 8);
    for (final r in rows) {
      expect(r.state, BoardState.notComputed);
      expect(r.reason!, contains('محتاج'));
    }
  });

  test('the card never prints a family it was not given as a pass', () {
    final rows = eightCheckRows({
      'deflection': const [
        BoardCheck(label: 'deflection', value: '1 mm', state: BoardState.ok),
      ],
    });
    expect(rows.where((r) => r.state == BoardState.ok).length, 1);
    expect(rows.where((r) => r.state == BoardState.notComputed).length, 7);
  });
}
