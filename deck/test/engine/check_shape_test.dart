// The one shape a check takes, and the one rule its ratio follows.
//
// Every screen reads this type, so the arithmetic here is the arithmetic of
// every row in the app: a floor is met by a value at or above the limit, a
// ceiling by a value at or below it, and both read 1.0 at the limit.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';

Check _row({
  double? value,
  double? limit,
  bool atMost = false,
  bool qualitative = false,
  CheckVerdict verdict = CheckVerdict.pass,
}) =>
    Check(
      id: 'test.shape',
      nameKey: 'a check',
      verdict: verdict,
      source: const SourceRef.code('4-1', page: '4-4'),
      value: value,
      limit: limit,
      atMost: atMost,
      qualitative: qualitative,
    );

void main() {
  test('a floor reads 1.0 at the limit and above 1.0 when it is short', () {
    expect(_row(value: 250, limit: 250).ratio, 1.0);
    expect(_row(value: 300, limit: 250).ratio, closeTo(0.833, 0.001));
    expect(_row(value: 200, limit: 250).ratio, closeTo(1.25, 0.001));
  });

  test('a ceiling reads 1.0 at the limit and above 1.0 when it is over', () {
    expect(_row(value: 250, limit: 250, atMost: true).ratio, 1.0);
    expect(_row(value: 200, limit: 250, atMost: true).ratio, 0.8);
    expect(_row(value: 300, limit: 250, atMost: true).ratio, 1.2);
  });

  test('a spacing against a minimum is not read backwards', () {
    // 200 mm of spacing against a 75 mm minimum: met, and comfortably. Read as
    // value over limit it would have been 267 % of a limit and looked wrong.
    final spacing = _row(value: 200, limit: 75);
    expect(spacing.ratio, closeTo(0.375, 0.001));
    expect(spacing.ratio! <= 1.0, isTrue);
  });

  test('no value, no limit or a qualitative row has no ratio at all', () {
    expect(_row(value: null, limit: 250).ratio, isNull);
    expect(_row(value: 250, limit: null).ratio, isNull);
    expect(_row(value: 250, limit: 250, qualitative: true).ratio, isNull);
    expect(_row(value: 0, limit: 250).ratio, isNull);
    expect(_row(value: 250, limit: 0).ratio, isNull);
  });

  test('the verdict says which kind of no it is', () {
    expect(CheckVerdict.fail.isFailure, isTrue);
    for (final v in CheckVerdict.values.where((v) => v != CheckVerdict.fail)) {
      expect(v.isFailure, isFalse, reason: '$v is not a verdict on the element');
    }
    expect(CheckVerdict.values, hasLength(7));
  });
}
