// A NaN is not a verdict.
//
// Every comparison against NaN is false, in both directions: `v <= l` and
// `v >= l` are both false when either side is NaN, so a row built the usual way
// - `v <= l ? pass : fail` - reads as a failure, and the same two cells written
// the other way round read as a pass. Either one is a decision printed on a
// number that was never computed, and a reader acts on a decision.
//
// So the row carries notComputed, its mark is the em dash, it has no ratio, and
// nothing calls it a failure.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/check_text.dart';
import 'package:astruct/engine/results/source_ref.dart';

Check _row({
  required double? value,
  required double? limit,
  required CheckVerdict verdict,
  bool atMost = true,
}) => Check(
  nameKey: 'Maximum soil pressure',
  verdict: verdict,
  source: const SourceRef.code('6-7-3-2', page: '6-74'),
  value: value,
  limit: limit,
  unit: 'kPa',
  atMost: atMost,
);

void main() {
  test('a NaN on the value side does not become a failure', () {
    final Check row = _row(
      value: double.nan,
      limit: 150,
      verdict: CheckVerdict.fail,
    );
    expect(row.verdict, CheckVerdict.notComputed);
    expect(row.verdict.isFailure, isFalse);
    expect(row.verdict.mark, '\u2014');
    expect(row.ratio, isNull);
    expect(row.isComparable, isFalse);
    expect(CheckText.of(row).verdict, 'NOT COMPUTED');
    expect(CheckText.of(row).value, 'NOT COMPUTED');
    expect(CheckText.of(row).limit, kNoCell);
  });

  test('a NaN on the limit side does not become a pass', () {
    final Check row = _row(
      value: 120,
      limit: double.nan,
      verdict: CheckVerdict.pass,
    );
    expect(row.verdict, CheckVerdict.notComputed);
    expect(row.ratio, isNull);
  });

  test('a row with no NaN keeps the verdict its family built', () {
    expect(
      _row(value: 120, limit: 150, verdict: CheckVerdict.pass).verdict,
      CheckVerdict.pass,
    );
    expect(
      _row(value: 180, limit: 150, verdict: CheckVerdict.fail).verdict,
      CheckVerdict.fail,
    );
  });

  test('a missing number is still the family\'s own verdict', () {
    // Null is not NaN: a row that never had a number is a state the family
    // decided, and this guard does not overwrite it.
    final Check row = _row(
      value: null,
      limit: null,
      verdict: CheckVerdict.silent,
    );
    expect(row.verdict, CheckVerdict.silent);
  });
}
