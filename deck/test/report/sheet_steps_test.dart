// The step of a drawing loop, checked once.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/sheet_steps.dart';

void main() {
  test('a zero step is an exception, not a loop with no end', () {
    // The defect this file exists for: `x += 0` never advances, so the loop
    // never ends and the isolate dies on the way to the page. It has to fail
    // here, at once, with the number in the message.
    expect(
      () => stepsAcross(from: 0, to: 100, step: 0),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('a negative or non-finite step is refused the same way', () {
    expect(() => stepsAcross(from: 0, to: 100, step: -5), throwsA(isA<ArgumentError>()));
    expect(
      () => stepsAcross(from: 0, to: 100, step: double.nan),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => stepsAcross(from: 0, to: double.infinity, step: 5),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('a step that would draw more marks than a sheet can hold is refused', () {
    expect(
      () => stepsAcross(from: 0, to: 1000, step: 0.0001),
      throwsA(isA<StateError>()),
    );
  });

  test('the ordinary walk is the walk it always was', () {
    expect(stepsAcross(from: 0, to: 10, step: 5), <double>[0, 5]);
    expect(stepsAcross(from: 2.5, to: 10, step: 5), <double>[2.5, 7.5]);
    expect(stepsAcross(from: 0, to: 0, step: 5), isEmpty);
  });

  test('no spacing is no loop, not a loop of zero', () {
    // A stair whose grades were never entered has no marks, and a section of it
    // draws no bar circles. That is the legitimate absence, and it returns
    // nothing rather than throwing.
    expect(stepsAcrossOrNone(from: 0, to: 300, step: 0), isEmpty);
    expect(stepsAcrossOrNone(from: 0, to: 300, step: 150), <double>[0, 150]);
  });
}
