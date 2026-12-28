// Every member the model has is counted, or the bill says why not.
//
// The stair was in the model and absent from the board for a whole round: the
// total looked like a total and nothing on the page said a member was missing.
// A member with no line is the same defect as a writer with no reader.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';

QuantityLine line(String id, {double? amount}) => QuantityLine(
  id: id,
  label: id,
  unit: 'm3',
  amount: amount,
  source: 'test',
);

void main() {
  test('a member with a counted line is not reported', () {
    expect(
      QuantityBoard.uncountedAmong(
        families: <String>{'stair', 'columns'},
        lines: <QuantityLine>[
          line('concrete_stair', amount: 1.986),
          line('columns', amount: 12.4),
        ],
      ),
      isEmpty,
    );
  });

  test('a member with no line at all is reported', () {
    expect(
      QuantityBoard.uncountedAmong(
        families: <String>{'stair', 'columns'},
        lines: <QuantityLine>[line('columns', amount: 12.4)],
      ),
      <String>['stair'],
    );
  });

  test('a line with no amount is not a count', () {
    // A stated gap is a gap: the line is on the page and the member is still
    // not counted, so the board must say so.
    expect(
      QuantityBoard.uncountedAmong(
        families: <String>{'stair'},
        lines: <QuantityLine>[line('concrete_stair')],
      ),
      <String>['stair'],
    );
  });
}
