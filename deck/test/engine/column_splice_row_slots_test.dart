// The column splice row's sentence, filled and read back.
//
// The row is six numbers in one sentence, and a slot that points at the wrong
// argument prints a sentence that reads correctly and says three wrong things.
// It did: `is {1} mm, so the splice is {2} mm and the two laps are {3} mm`
// against `[phi, fcu, fy, L_d, splice, two laps]` printed "L_d at f16, fcu 30
// and fy 400 is 30 mm, so the splice is 30 mm and the two laps are 30 mm".
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/l10n/l10n.dart';

void main() {
  test('the six slots of the splice row land on the six numbers', () {
    // f16 at f_cu 30, f_y 400: L_d 800, the splice 1040, the two laps 2080.
    final String filled = trf(kColumnSpliceRule, <String>[
      '16',
      '30',
      '400',
      '800',
      '1040',
      '2080',
    ]);
    expect(filled, contains('own φ16'));
    expect(filled, contains('fcu 30'));
    expect(filled, contains('fy 400'));
    expect(filled, contains('is 800 mm'), reason: 'L_d, not the grade');
    expect(filled, contains('the splice is 1040 mm'), reason: 'the splice');
    expect(filled, contains('the two laps are 2080 mm'), reason: 'two laps');
    // No slot left unfilled, and no number printed where a slot should be.
    expect(filled, isNot(contains('{')));
  });
}
