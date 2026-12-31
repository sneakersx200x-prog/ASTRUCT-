// A reason cannot be printed unless its own test held.
//
// The shape this pins is the one that was fixed three times and rewritten a
// fourth: a sentence naming a cause, printed from a branch that tested
// something else. `gapIf` carries the test with the sentence, so the only way
// to print a reason is to have asked for it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/gaps.dart';

void main() {
  test('a gap exists only when its test held', () {
    final Gap? absent = gapIf(false, () => 'the bearing pressure is not entered');
    final Gap? present = gapIf(true, () => 'the bearing pressure is not entered');
    expect(absent, isNull);
    expect(present, isNotNull);
    expect(present!.message, contains('bearing pressure'));
  });

  test('every reason is printed, in the order it was written', () {
    final List<String> sentences = gapsOf(<Gap?>[
      gapIf(true, () => 'first'),
      gapIf(false, () => 'not this one'),
      gapIf(true, () => 'second'),
    ]);
    expect(sentences, <String>['first', 'second'],
        reason: 'no reader picks one: the list prints whole');
    expect(joinGaps(<Gap?>[gapIf(true, () => 'a'), gapIf(true, () => 'b')]), 'a · b');
    expect(joinGaps(<Gap?>[gapIf(false, () => 'a')]), isEmpty);
  });
}
