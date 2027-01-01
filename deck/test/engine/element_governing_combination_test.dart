// The governing combination of one element, by hand.
//
// The gravity-only design load is 1.40 D + 1.60 L on the reference building:
// 1.40 x 30 + 1.60 x 10 = 58.0. That is what the app designs on today. The
// question this file answers is which equation governs once the wind case is in
// the set, and the arithmetic is written out beside each assertion so it can be
// checked without running anything.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/element_combinations.dart';
import 'package:astruct/engine/input/project/case_contract.dart';

void main() {
  test('no wind case: the gravity equation governs, and the row says no lateral '
      'case was in it', () {
    // 3-1: 1.40 x 30 + 1.60 x 10 = 42 + 16 = 58.0
    // 3-2: 1.50 x (30 + 10) = 60.0, and it is out of force (inForce false)
    // 3-6: 0.90 x 30 = 27.0
    final g = governingElementCombination(dead: 30, live: 10)!;
    expect(g.value, closeTo(58.0, 1e-9));
    expect(g.combinationId, '3-1');
    expect(g.lateralIncluded, isFalse);
  });

  test('wind large enough to govern: the wind equation governs, and the row '
      'says a lateral case was in it', () {
    // 3-1: 58.0 as above.
    // 3-4: 0.80 (1.40 x 30 + 1.60 x 10 + 1.60 x 40) = 0.80 (42 + 16 + 64)
    //      = 0.80 x 122 = 97.6
    // 3-8: 0.90 x 30 + 1.30 x 40 = 27 + 52 = 79.0
    final g = governingElementCombination(dead: 30, live: 10, wind: 40)!;
    expect(g.value, closeTo(97.6, 1e-9));
    expect(g.combinationId, '3-4');
    expect(g.lateralIncluded, isTrue);
  });

  test('wind small enough to be beaten by gravity: the gravity equation still '
      'governs, and that is a measured answer, not an assumption', () {
    // 3-4: 0.80 (42 + 16 + 1.60 x 5) = 0.80 x 66 = 52.8, below 3-1's 58.0.
    final g = governingElementCombination(dead: 30, live: 10, wind: 5)!;
    expect(g.value, closeTo(58.0, 1e-9));
    expect(g.combinationId, '3-1');
    expect(g.lateralIncluded, isFalse);
  });

  test('an element with no dead or no live effect has no governing combination '
      '- it is not designed on half a case', () {
    expect(governingElementCombination(dead: null, live: 10), isNull);
    expect(governingElementCombination(dead: 30, live: null), isNull);
  });
}
