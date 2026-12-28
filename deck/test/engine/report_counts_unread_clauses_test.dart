// The debt is on the sheet, not only in a file nobody opens.
//
// A clause the code cites and nobody has verified against the 2025 print is a
// number the sheet carries on trust. The count is what makes a reader ask which
// ones; a count stored in a tsv and printed nowhere is the hidden debt the
// count exists to end.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/pending_clauses.dart';

void main() {
  test('the pending set is not empty and is counted from one place', () {
    expect(kPendingClauses, isNotEmpty);
    // The sheet prints kPendingClauses.length, so this number is the sheet's.
    // If it moves, the sheet moves with it - and this test says the number is
    // meant to be seen rather than kept.
    // ignore: avoid_print
    print('clauses cited and not verified: ${kPendingClauses.length}');
    expect(kPendingClauses.length, greaterThan(0));
  });
}
