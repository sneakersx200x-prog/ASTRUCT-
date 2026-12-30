// The shrinkage row takes the greatest of its limbs, and until this file no
// test made any limb but the percentage one the governing one.
//
// `slabShrinkageCheck` carries four limbs: the ratio 6-7-4-3 prints (0.15 % at
// f_cu <= 30, 0.18 % at f_cu >= 40, 0.25 % for mild steel, linear between), the
// 0.6/f_y of 6-2-1-2-6, the 0.3 f_ctr/f_y of Eq [6-61-b] on 6-7-4-4, and the
// five 10 mm bars a metre of 6-7-4-3. `shrinkage_steel_test.dart` tests
// `shrinkageRatio` alone, so a row that dropped any of the other three would
// still have passed every test in the suite - and the row's own comment
// records what that costs: 210 mm2 a metre where the code asks 329 on the same
// section.
//
// Each case below is built so that ONE limb governs, and the expected number is
// worked out here from the printed rule rather than read back off the function.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/shrinkage/shrinkage_steel.dart';
import 'package:astruct/engine/results/check.dart';

/// f_ctr as 6-7-4-4 uses it: 0.6 sqrt(f_cu) for f_y <= 500.
double _fctr(double fcu) => 0.6 * math.sqrt(fcu);

/// A metre of slab, in mm2: the gross section the ratios are taken on.
double _gross(double thicknessMm) => thicknessMm * 1000;

Check _row({
  SlabShrinkage which = SlabShrinkage.onGround,
  double? fcu = 30,
  double? thicknessMm = 200,
  double? providedMm2PerMetre = 0,
  double? fy = 400,
  bool mildSteel = false,
}) =>
    slabShrinkageCheck(
      elementId: 'S1',
      which: which,
      fcu: fcu,
      thicknessMm: thicknessMm,
      placed: providedMm2PerMetre == null
          ? const PlacedSteel.none(kNoExtentNote)
          : PlacedSteel.area(providedMm2PerMetre),
      fy: fy,
      mildSteel: mildSteel,
    );

void main() {
  test('Eq [6-61-b] governs a thick slab on the ground', () {
    // 200 mm at f_cu 30, f_y 400: the percentage limb is 300 mm2/m and the
    // five-bar floor 392.7, and 0.3 f_ctr/f_y is 493.0 - the one that governs.
    final double expected = 0.3 * _fctr(30) / 400 * _gross(200);
    final Check c = _row(providedMm2PerMetre: 1.2 * expected);
    expect(c.limit, closeTo(expected, 1e-6));
    expect(c.limit, greaterThan(kFiveBars10PerMetreMm2),
        reason: 'the f_ctr limb has to be the greatest, or the case proves '
            'nothing about it');
    expect(c.noteEn, contains('0.3 f_ctr/f_y'));
    expect(c.noteEn, contains('6-61-b'));
    expect(c.verdict, CheckVerdict.pass,
        reason: 'steel a fifth above the requirement passes');
  });

  test('0.6/f_y governs a suspended slab on 240 steel', () {
    // 6-2-1-2-6 prints 0.6/f_y and no five-bar floor. 140 mm, f_cu 30,
    // f_y 240: the percentage limb is 210 mm2/m and 0.6/f_y is 350.0.
    const double expected = 0.6 / 240 * 140 * 1000;
    final Check c = _row(
      which: SlabShrinkage.suspended,
      thicknessMm: 140,
      fy: 240,
      providedMm2PerMetre: expected - 1,
    );
    expect(c.limit, closeTo(expected, 1e-6));
    expect(c.noteEn, contains('0.6/f_y'));
    expect(c.verdict, CheckVerdict.fail,
        reason: 'one mm2 under the governing limb is under the clause');
  });

  test('the five 10 mm bars govern a thin slab', () {
    // 100 mm on the ground at f_cu 30, f_y 400: the percentage limb is 150,
    // 0.3 f_ctr/f_y is 246.5, and five 10 mm bars are 392.7.
    final Check c = _row(thicknessMm: 100, providedMm2PerMetre: 1.2 * 392.7);
    expect(c.limit, closeTo(kFiveBars10PerMetreMm2, 1e-6));
    expect(c.limit, closeTo(5 * 78.53981633974483, 1e-6),
        reason: 'five bars of 10 mm, 78.54 mm2 each');
    expect(c.noteEn, contains('five 10 mm bars'));
    expect(c.verdict, CheckVerdict.pass);
  });

  test('the percentage governs when it is the greatest of the limbs', () {
    // Suspended, f_cu 30, f_y 500: 0.6/500 is 0.12 %, under the printed 0.15 %,
    // and 6-2-1-2-6 prints no f_ctr floor and no five-bar floor.
    const double expected = 0.0015 * 140 * 1000;
    final Check c = _row(
      which: SlabShrinkage.suspended,
      thicknessMm: 140,
      fy: 500,
      providedMm2PerMetre: 209,
    );
    expect(c.limit, closeTo(expected, 1e-6));
    expect(c.verdict, CheckVerdict.fail);
  });

  test('mild steel is 0.25 % whatever the grade of concrete', () {
    final double at30 = _row(
      which: SlabShrinkage.suspended,
      thicknessMm: 140,
      fy: 500,
      mildSteel: true,
    ).limit!;
    final double at45 = _row(
      which: SlabShrinkage.suspended,
      fcu: 45,
      thicknessMm: 140,
      fy: 500,
      mildSteel: true,
    ).limit!;
    expect(at30, closeTo(0.0025 * 140000, 1e-6));
    expect(at45, closeTo(at30, 1e-6),
        reason: 'the mild-steel row is 0.25 % at every f_cu');
  });

  test('at the requirement the row passes, a tenth under it fails', () {
    // Exactly at the limit is inside the clause: «لا تقل عن» includes the equal
    // value, so a slab carrying the requirement is compliant and the row is
    // green. The band below the limit still reads as a review - a value within
    // 5 % is worth a second look - and this pins both sides of that line.
    final double required = _row(thicknessMm: 200).limit!;
    expect(_row(thicknessMm: 200, providedMm2PerMetre: required).verdict,
        CheckVerdict.pass,
        reason: 'steel exactly at the requirement meets the clause');
    expect(_row(thicknessMm: 200, providedMm2PerMetre: 1.1 * required).verdict,
        CheckVerdict.pass);
    expect(_row(thicknessMm: 200, providedMm2PerMetre: 0.9 * required).verdict,
        CheckVerdict.fail,
        reason: 'under the requirement is a failure, not a review');
    // Inside the limit but inside the 5 % band: the row asks for a look.
    expect(_row(thicknessMm: 200, providedMm2PerMetre: 1.02 * required).verdict,
        CheckVerdict.review);
  });

  test('nothing placed is not a pass, and the requirement still prints', () {
    // The reader came for the number the clause asks for. Two dashes would hide
    // it, and the gap is the app's, not his.
    final Check c = _row(thicknessMm: 200, providedMm2PerMetre: null);
    expect(c.verdict, CheckVerdict.notComputed);
    expect(c.value, isNull);
    expect(c.limit, isNotNull, reason: 'the requirement is known and printed');
  });

  test('a missing input names itself instead of inventing a number', () {
    final Check noGrade = _row(fcu: null);
    expect(noGrade.verdict, CheckVerdict.notComputed);
    expect(noGrade.noteEn, contains('grade'));

    final Check noThickness = _row(thicknessMm: null);
    expect(noThickness.verdict, CheckVerdict.notComputed);

    // The 0.6/f_y limb needs the grade of steel, and says so when it is absent.
    final Check noSteel = _row(
      which: SlabShrinkage.suspended,
      thicknessMm: 140,
      fy: null,
    );
    expect(noSteel.verdict, CheckVerdict.notComputed);
    expect(noSteel.noteEn, contains('steel'));
  });

  test('the row cites the clause of the element it is on', () {
    expect(_row(which: SlabShrinkage.onGround).source.reference,
        contains('6-7-4-3'));
    expect(_row(which: SlabShrinkage.onGround).source.page, '6-75/76');
    expect(_row(which: SlabShrinkage.suspended).source.reference,
        contains('6-2-1-2-6'));
    expect(_row(which: SlabShrinkage.suspended).source.page, '6-6');
    // The area is worked out from the clause's ratios rather than read off a
    // page, and the row says so: calculation, not code.
    expect(_row().evidence, CheckEvidence.calculation);
  });
}
