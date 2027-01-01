// The beam's verdict card: one sentence, derived from the rows it counts.
//
// The card printed the fixed claim "All checks pass" as its name over the count
// of rows that did not pass, so a member with three such rows printed the claim
// directly above the number three. A man reads the big sentence and stops.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/beams/beams_screen.dart';

Check _row(String id, CheckVerdict v) => Check(
  nameKey: 'row $id',
  verdict: v,
  source: const SourceRef.code('4-2-1-2-4'),
  id: id,
);

void main() {
  setUp(() => useLanguageForSession('ar'));

  test('every row a pass: the sentence says so', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(<Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.pass),
    ]);
    expect(v.verdict, CheckVerdict.pass);
    expect(v.name, 'كل الفحوصات عدّت');
    expect(v.value, contains('2'));
  });

  test('a review and two fails: the sentence counts them by kind', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(<Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.fail),
      _row('c', CheckVerdict.fail),
      _row('d', CheckVerdict.review),
    ]);
    expect(v.verdict, CheckVerdict.fail);
    expect(v.name, isNot('كل الفحوصات عدّت'),
        reason: 'the claim may only appear when every row is a pass');
    expect(v.name, contains('3'));
    expect(v.name, contains('4'));
    expect(v.value, contains('2 ${tr(CheckVerdict.fail.en)}'));
    expect(v.value, contains('1 مراجعة'));
  });

  test('a review on its own is not a pass', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(<Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.review),
    ]);
    expect(v.verdict, CheckVerdict.fail);
    expect(v.name, isNot('كل الفحوصات عدّت'));
    expect(v.value, contains('1 مراجعة'));
    expect(v.value, isNot(contains(tr(CheckVerdict.fail.en))));
  });

  test('the count the card prints is the count the rows produce', () {
    final List<Check> rows = <Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.review),
      _row('c', CheckVerdict.fail),
      _row('d', CheckVerdict.notComputed),
    ];
    final int counted = beamRowsNotPassing(rows);
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(rows);
    expect(counted, 3);
    expect(v.name, contains('$counted'));
    final int printed = int.parse(RegExp(r'\d+').firstMatch(v.name)!.group(0)!);
    expect(printed, counted);
  });

  test('no rows at all is not a pass', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(const <Check>[]);
    expect(v.verdict, CheckVerdict.notComputed);
    expect(v.name, isNot('كل الفحوصات عدّت'));
  });
}
