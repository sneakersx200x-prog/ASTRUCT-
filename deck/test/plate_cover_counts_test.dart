import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cover's tally is the number a reader trusts, so the test asserts the
/// rule - the printed count follows the set the cover is handed - and never a
/// value copied out of the code. Change the set, and the number has to move.
void main() {
  String tallyOf(Set<String> drawn) {
    final BridgeResult r = const PlateBridge().coverSheet(
      project: referenceProject(),
      sheetNo: PlateRegister.cover,
      drawn: drawn,
    );
    expect(r.plates, isNotEmpty, reason: 'the cover refused: ${r.refusals}');
    return r.plates.first.notes.last;
  }

  test('a cover given nothing says so instead of counting', () {
    final String line = tallyOf(const <String>{});
    expect(
      line,
      contains('${PlateRegister.plates.length} plates in the register'),
    );
    expect(line, contains('not handed to the index'));
  });

  test('the drawn count moves with the set it is handed', () {
    final int total = PlateRegister.plates.length;
    final String two = tallyOf(<String>{
      PlateRegister.plates[0].number,
      PlateRegister.plates[1].number,
    });
    expect(two, contains('2 in this issue'));
    expect(two, contains('${total - 2} not drawn'));
    final String three = tallyOf(<String>{
      PlateRegister.plates[0].number,
      PlateRegister.plates[1].number,
      PlateRegister.plates[2].number,
    });
    expect(three, contains('3 in this issue'));
    expect(
      three,
      isNot(two),
      reason: 'the cover printed the same number for two different sets',
    );
  });

  test('a number the register does not hold is not counted as drawn', () {
    expect(tallyOf(<String>{'S-99'}), contains('0 in this issue'));
  });
}
