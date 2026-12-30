// Item 3 of cl. 6-2-1-2-3, printed p.6-7: half the main steel may be cut, and
// only where the cut is past the fifth of the clear span, the bar runs a
// quarter of the larger span into the adjacent one, the two spans are within
// 20 %, and the loading is ordinary.
//
// Four conditions, and the tests that existed moved one of them: the cut's
// distance from the support face. The quarter into the adjacent span was
// always passed exactly at the quarter, so the limb that refuses a bar that
// stops short of it had never refused anything - a row that dropped the
// quarter, or compared it with the fifth, would pass every test in the suite.
//
// So each of the four is moved on its own, from a case that passes to a case
// that fails, and the failure has to name the number it broke.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/results/check.dart';

// A 4.0 m clear span next to a 4.5 m one: 11.1 % apart, inside the 20 % the
// item allows, so a failure below is the limb that was moved and nothing else.
const double _clear = 4000;
const double _adjacent = 4500;
const double _fifth = _clear / 5; // 800 mm
const double _quarter = _adjacent / 4; // 1125 mm

Check _cut({
  double cutFromSupportFaceMm = _fifth,
  double extensionIntoAdjacentMm = _quarter,
  double curtailedFraction = 0.5,
  bool ordinaryLoading = true,
  double clearSpanMm = _clear,
  double adjacentSpanMm = _adjacent,
}) =>
    slabCurtailmentCheck(
      clearSpanMm: clearSpanMm,
      adjacentSpanMm: adjacentSpanMm,
      cutFromSupportFaceMm: cutFromSupportFaceMm,
      extensionIntoAdjacentMm: extensionIntoAdjacentMm,
      curtailedFraction: curtailedFraction,
      ordinaryLoading: ordinaryLoading,
      elementId: 'S1',
    );

void main() {
  test('nothing curtailed is not applicable, not a pass', () {
    final Check c = _cut(curtailedFraction: 0);
    expect(c.id, 'curtailment');
    expect(c.verdict, CheckVerdict.notApplicable,
        reason: 'the schedule draws the whole bottom mat, so there is no cut '
            'for the item to permit - a pass would claim a cut was judged');
    expect(c.value, isNull, reason: 'not applicable is not a number');
  });

  test('a cut at all four limits passes, and the limit is the fifth', () {
    final Check c = _cut();
    expect(c.verdict, CheckVerdict.pass);
    expect(c.limit, closeTo(_fifth, 1e-9));
    expect(c.value, closeTo(_fifth, 1e-9));
    expect(c.unit, 'mm');
  });

  test('one millimetre inside the fifth fails, and the note names the fifth',
      () {
    final Check c = _cut(cutFromSupportFaceMm: _fifth - 1);
    expect(c.verdict, CheckVerdict.fail);
    expect(c.noteEn, contains('800'),
        reason: 'the fifth of the 4000 mm clear span');
    expect(c.noteEn, contains('799'),
        reason: 'and the cut that came up short of it');
  });

  test('a bar that stops one millimetre short of the quarter fails', () {
    // The limb no test had moved. Everything else here is inside the item.
    final Check c = _cut(extensionIntoAdjacentMm: _quarter - 1);
    expect(c.verdict, CheckVerdict.fail,
        reason: 'the quarter into the adjacent span is a condition, not a note');
    expect(c.noteEn, contains('1125'),
        reason: 'the quarter of the larger, 4500 mm span');
    expect(c.noteEn, contains('1124'),
        reason: 'and the run that stopped short of it');
  });

  test('the quarter is the larger span\'s, not the clear one\'s', () {
    // Field moved: the adjacent span, out to 6000. A quarter of the clear span
    // would be 1000 and this run would pass; the quarter of the larger is 1500
    // and it fails. That is the difference between reading the item and
    // assuming it.
    final Check c = _cut(adjacentSpanMm: 6000, extensionIntoAdjacentMm: 1200);
    expect(c.verdict, CheckVerdict.fail);
    expect(c.noteEn, contains('1500'),
        reason: 'a quarter of the larger span, 6000 mm');
  });

  test('spans more than 20 % apart refuse the cut outright', () {
    final Check c = _cut(adjacentSpanMm: 5000);
    expect(c.verdict, CheckVerdict.fail);
    expect(c.noteEn, contains('25.0'),
        reason: '4000 against 5000 is 25 % apart, and the note prints it');
    expect(c.noteEn, contains('20 %'));
  });

  test('a load that is not ordinary refuses the cut', () {
    final Check c = _cut(ordinaryLoading: false);
    expect(c.verdict, CheckVerdict.fail);
    expect(c.noteEn, contains('not ordinary'));
  });

  test('the row cites item 3 and the page it was read on', () {
    final Check c = _cut();
    expect(c.source.reference, contains('6-2-1-2-3'));
    expect(c.source.reference, contains('3'));
    expect(c.source.page, '6-7');
    expect(c.evidence, CheckEvidence.code);
  });
}
