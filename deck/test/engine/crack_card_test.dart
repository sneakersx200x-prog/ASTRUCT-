// The crack width card: the width the engine computed, the limit the code sets,
// the state, and where each of the two numbers came from.
//
// Four states, not two. A width with no limit to compare it against is a review
// with the reason written; a member whose crack width was never computed says so
// with its reason and prints no number at all - not a zero, which compares as a
// number and reads as a member that passed.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_crack.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/crack_card.dart';

CrackWidthResult _width({
  required double wk,
  required double wMax,
  double epsSm = 0.0009,
}) =>
    CrackWidthResult(
      wkMm: wk,
      wMaxMm: wMax,
      sRmMm: 120,
      epsSm: epsSm,
      rhoR: 0.02,
      rhoRho: 0.02,
      beta: 1.70,
      k1: 0.80,
      k2: 0.50,
      notes: const [],
      assumedFromScan: false,
      fSMpa: 250,
      fSRawMpa: 250,
    );

void main() {
  _lineTests();

  // The card said «عدى» beside 0.000 / 0.30 mm: the section never cracked, so
  // the engine computed a zero, and the row printed that zero as if it were a
  // width. A reader takes it for a measurement and for a member that passed
  // one. The engine's own line already refuses to print it; the row now agrees.
  test('an uncracked section passes with no width printed, and says why', () {
    final c = crackCardChecks(
      BeamCrackResult(
        width: _width(wk: 0, wMax: 0.30, epsSm: 0),
        ecMpa: 24000,
        ecSource: BeamCrackEcSource.code,
      ),
    ).single;
    expect(c.verdict, CheckVerdict.pass);
    expect(c.value, isNull, reason: 'a zero width is not a width');
    expect(c.limit, 0.30);
    expect(c.noteEn, contains('no crack'));
    expect(c.noteEn, contains('0.30 mm'));
  });

  test('a width inside its limit passes, with both numbers and the clause', () {
    final c = crackCardChecks(
      BeamCrackResult(
        width: _width(wk: 0.22, wMax: 0.30),
        ecMpa: 24000,
        ecSource: BeamCrackEcSource.code,
      ),
    ).single;
    expect(c.verdict, CheckVerdict.pass);
    expect(c.value, closeTo(0.22, 1e-9));
    expect(c.limit, closeTo(0.30, 1e-9));
    expect(c.source.reference, '4-3-2');
    expect(c.source.page, '4-67');
    // The limit's own home is the table, not the clause: a reader who checks the
    // 0.30 finds it on p.4-69.
    expect(c.noteEn, contains('4-12'));
    expect(c.noteEn, contains('4-69'));
  });

  test('a width outside its limit fails, and says the two numbers', () {
    final c = crackCardChecks(
      BeamCrackResult(
        width: _width(wk: 0.35, wMax: 0.30),
        ecMpa: 24000,
        ecSource: BeamCrackEcSource.code,
      ),
    ).single;
    expect(c.verdict, CheckVerdict.fail);
    expect(c.value, closeTo(0.35, 1e-9));
    expect(c.limit, closeTo(0.30, 1e-9));
  });

  test('a width with no limit to compare is a review, not a pass', () {
    final c = crackCardChecks(
      BeamCrackResult(
        width: _width(wk: 0.15, wMax: 0),
        ecMpa: 24000,
        ecSource: BeamCrackEcSource.code,
      ),
    ).single;
    expect(c.verdict, CheckVerdict.review);
    expect(c.value, closeTo(0.15, 1e-9));
    expect(c.limit, isNull);
    expect(c.noteEn, isNotEmpty);
    expect(c.noteEn, contains('no limit'));
  });

  test('nothing computed: no number at all, and the reason is written', () {
    final c = crackCardChecks(
      const BeamCrackResult(
        width: null,
        ecMpa: null,
        ecSource: null,
        refusal: BeamCrackRefusal.exposure,
      ),
    ).single;
    expect(c.verdict, CheckVerdict.notComputed);
    expect(c.value, isNull);
    expect(c.limit, isNull);
    expect(c.noteEn, isNotEmpty);
    expect(c.source.reference, '4-3-2');
    expect(c.source.page, '4-67');
  });
}

// The shared sentence follows the same four states: the tables that print it
// are not the only place the verdict is read.
void _lineTests() {
  test('the shared crack line says REVIEW when the limit is missing', () {
    final line = crackLine(_width(wk: 0.15, wMax: 0));
    expect(line, contains('REVIEW'));
    expect(line, isNot(contains('PASS')));
    expect(line, contains('no limit'));
  });
}
