// The pile cap's crack block, held to the one module that computes it.
//
// The engine's header used to claim a parity test that did not exist. What the
// sheet and this engine share is the geometry and the flexure; what they do not
// share is the crack width, because the sheet's form drops the
// (M_cr/M)^2 bracket of [4-85] and this engine now applies it. Both facts are
// asserted here, so neither can drift silently.
import 'dart:math' as math;

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/tools/concrete_modulus.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:flutter_test/flutter_test.dart';

const _ninePiles = [
  (0.15, 0.15),
  (0.5, 0.15),
  (0.85, 0.15),
  (0.15, 0.5),
  (0.5, 0.5),
  (0.85, 0.5),
  (0.15, 0.85),
  (0.5, 0.85),
  (0.85, 0.85),
];

const _fourPiles = [
  (0.15, 0.15),
  (0.85, 0.15),
  (0.15, 0.85),
  (0.85, 0.85),
];

PileCapInput _cap({
  int columnType = 1,
  int pileCount = 9,
  double puKn = 6000,
  double thicknessMm = 1500,
  double bottomBarMm = 20,
}) => PileCapInput(
  fcu: 30,
  fy: 420,
  maxAggregateMm: 20,
  columnType: columnType,
  puKn: puKn,
  thicknessMm: thicknessMm,
  bottomBarMm: bottomBarMm,
  // The exposure section is an engineer's choice now, so a test of the crack
  // path names one: section 2 of table 4-11, w_kmax 0.20 mm.
  exposureWmaxMm: 0.20,
  pileCount: pileCount,
  pileFractions: pileCount == 4 ? _fourPiles : _ninePiles,
);

void main() {
  test('the cap\'s crack width is the module\'s number, not a copy', () {
    final input = _cap();
    final d = PileCapDesign.tryFrom(input)!;
    final module = crackCheckForRectangularSection(
      section: ExposureSection.second,
      bMm: input.widthMm,
      hMm: input.thicknessMm,
      coverMm: input.coverMm,
      barDiaMm: input.bottomBarMm,
      barCount: d.barsX,
      fcu: input.fcu!,
      fy: input.fy!,
      serviceMomentKnm: d.momentService,
      ecMpa: ecMpaFromCode(fcu: input.fcu!),
    );
    expect(d.wk, closeTo(module.wkMm, 1e-9));
    expect(d.leverArmMm, closeTo(module.leverArmMm, 1e-9));
    expect(d.crackingMomentKnm, closeTo(module.crackingMomentKnm, 1e-9));
    // The lever arm is the cracked section's, not the sheet's fixed 0.9 d:
    // this is the whole reason the two methods give different steel.
    expect(d.leverArmMm, isNot(closeTo(0.9 * d.flexureDepth, 0.01)));
  });

  test('a 1500 mm cap under 6000 kN is below its cracking moment', () {
    final d = PileCapDesign.tryFrom(_cap())!;
    expect(d.crackingMomentKnm, greaterThan(d.momentService),
        reason: 'M_cr above the service moment is what makes the width zero');
    expect(d.wk, 0);
    expect(d.asCrackX, 0,
        reason: 'no steel is required for a crack that does not open');
  });

  test('a limit that is not one of the four sections computes nothing', () {
    final input = PileCapInput(
      fcu: 30,
      fy: 420,
      maxAggregateMm: 20,
      puKn: 6000,
      pileCount: 9,
      pileFractions: _ninePiles,
      exposureWmaxMm: 0.25,
    );
    final d = PileCapDesign.tryFrom(input)!;
    expect(d.exposureSection, isNull);
    expect(d.wk.isNaN, isTrue);
  });

  test('no exposure section means no width, not the mildest section', () {
    final input = PileCapInput(
      fcu: 30,
      fy: 420,
      maxAggregateMm: 20,
      puKn: 6000,
      pileCount: 9,
      pileFractions: _ninePiles,
    );
    final d = PileCapDesign.tryFrom(input)!;
    expect(d.exposureSection, isNull);
    expect(d.wk.isNaN, isTrue);
    final result = designPileCap(input)!;
    final crack = result.checks.firstWhere((c) => c.name.contains('CRACK'));
    expect(crack.verdict, CapVerdict.notComputed);
    expect(crack.note, contains('No exposure section is set'));
  });

  group('4-46-c on p.4-28 is a limit of its own', () {
    test('a square column cannot reach 1.70: 0.316 ls sqrt(fcu/gc) governs', () {
      final input = _cap();
      final d = PileCapDesign.tryFrom(input)!;
      final lambdaS = d.lambdaS;
      final plain = 0.316 * lambdaS * (30 / 1.5).clamp(0, 1e9) == 0
          ? 0
          : 0.316 * lambdaS * math.sqrt(30 / 1.5);
      // a/b = 1, so 4-46-b's bracket is 1.5 and its value is above the plain
      // expression: 4-46-c is what governs.
      expect(d.qCupB, greaterThan(plain));
      expect(d.qCup, closeTo(plain, 1e-9));
      expect(d.qCup, closeTo(1.298, 0.001));
      expect(d.qCup, lessThan(1.70));
    });

    test('a narrow loaded area keeps the bracket, which is the smaller', () {
      // a/b = 1/6: the bracket is 0.667, below the plain expression.
      final input = PileCapInput(
        fcu: 30,
        fy: 420,
        maxAggregateMm: 20,
        puKn: 6000,
        pileCount: 9,
        pileFractions: _ninePiles,
        exposureWmaxMm: 0.2,
        columnXMm: 100,
        columnYMm: 600,
      );
      final d = PileCapDesign.tryFrom(input)!;
      expect(d.qCup, closeTo(d.qCupB, 1e-9));
      expect(d.qCup, lessThan(0.316 * d.lambdaS * math.sqrt(20)));
    });

    test('the pile perimeter takes the same three limits', () {
      final d = PileCapDesign.tryFrom(_cap())!;
      final plain = 0.316 * d.lambdaS * math.sqrt(30 / 1.5);
      expect(d.qCupPile, closeTo(plain, 1e-9));
    });

    test('the 1.70 ceiling still holds when the expressions are above it', () {
      // fcu 60: 0.316 lambda_s sqrt(40) is above 1.70, so the printed ceiling
      // is what the check uses.
      final d = PileCapDesign.tryFrom(
        PileCapInput(
          fcu: 60,
          fy: 420,
          maxAggregateMm: 20,
          puKn: 6000,
          pileCount: 9,
          pileFractions: _ninePiles,
          exposureWmaxMm: 0.2,
        ),
      )!;
      expect(d.qCupC, greaterThan(1.70));
      expect(d.qCup, 1.70);
      expect(d.qCupCap, 1.70);
    });

    test('a cap that passed at 1.70 no longer passes at the printed limit', () {
      // Pu 9000 on a 1000 mm cap: 1.619 N/mm2 demand. The old resistance was
      // 1.70 and the ratio 0.952; 4-46-c gives 1.413 and the ratio 1.145.
      final d = PileCapDesign.tryFrom(
        _cap(puKn: 9000, thicknessMm: 1000),
      )!;
      expect(d.qCup, closeTo(1.413, 0.001));
      expect(d.punchingRatio, closeTo(1.145, 0.001));
      expect(d.punchingOk, isFalse);
    });
  });

  test('the shear stress ceiling carries the 4.4 the beam engine has', () {
    final d = PileCapDesign.tryFrom(_cap())!;
    expect(d.qUMax, closeTo(math.min(0.70 * math.sqrt(30 / 1.5), 4.4), 1e-9));
    final hot = PileCapDesign.tryFrom(
      PileCapInput(
        fcu: 100,
        fy: 420,
        maxAggregateMm: 20,
        puKn: 6000,
        pileCount: 9,
        pileFractions: _ninePiles,
        exposureWmaxMm: 0.2,
      ),
    )!;
    expect(hot.qUMax, 4.4);
  });

  group('a cap that is not square', () {
    PileCapInput rect() => PileCapInput(
      fcu: 30,
      fy: 420,
      maxAggregateMm: 20,
      puKn: 6000,
      pileCount: 9,
      pileFractions: _ninePiles,
      exposureWmaxMm: 0.2,
      lengthMm: 6000,
      widthMm: 5200,
    );

    test('the shear row judges both directions and takes the larger', () {
      final d = PileCapDesign.tryFrom(rect())!;
      final r = designPileCap(rect())!;
      final row = r.checks.firstWhere((c) => c.name.contains('ONE-WAY'));
      expect(row.demand, closeTo(math.max(d.shearStressX, d.shearStressY), 1e-9));
      expect(row.verdict,
          d.shearOk ? CapVerdict.withinLimit : CapVerdict.overLimit);
      expect(row.note, contains('The cap is not square'));
      expect(row.note, contains('x: section'));
      expect(row.note, contains('y: section'));
    });

    test('the two directions are not the same figure', () {
      // The sections are both measured from the column's centre, so they are
      // equal; what differs is how much pile load stands beyond each of them,
      // and that is what the row has to judge.
      final d = PileCapDesign.tryFrom(rect())!;
      expect(d.shearStressX, isNot(closeTo(d.shearStressY, 1e-6)));
    });

    test('formwork is 2 (L + W) t, not 4 L t', () {
      final d = PileCapDesign.tryFrom(rect())!;
      expect(d.formworkM2, closeTo(2 * (6.0 + 5.2) * 1.5, 1e-9));
      expect(d.formworkM2, isNot(closeTo(4 * 6.0 * 1.5, 1e-9)));
    });

    test('a square cap still gets the same formwork either way', () {
      final d = PileCapDesign.tryFrom(_cap())!;
      expect(d.formworkM2, closeTo(4 * 5.2 * 1.5, 1e-9));
    });

    test('bottom steel counts each direction at its own length', () {
      final d = PileCapDesign.tryFrom(rect())!;
      final perM = 3.141592653589793 * 20 * 20 / 4 / 1e6 * 7850;
      final expected =
          (d.barsX * (6000 - 150) + d.barsY * (5200 - 150)) / 1000 * perM;
      expect(d.steelBottomKg, closeTo(expected, 1e-6));
      // and the old form, one count twice and the short side twice, is not it
      expect(
        d.steelBottomKg,
        isNot(closeTo(d.barsX * 2 * (5200 - 150) / 1000 * perM, 1e-6)),
      );
    });
  });

  test('a row that is not computed carries no numbers', () {
    final input = PileCapInput(
      fcu: 30,
      fy: 420,
      maxAggregateMm: 20,
      puKn: 6000,
      pileCount: 9,
      pileFractions: _ninePiles,
      exposureWmaxMm: 0.2,
    );
    final r = designPileCap(input)!;
    for (final c in r.checks) {
      if (c.verdict != CapVerdict.notComputed) continue;
      expect(c.demand, isNull, reason: '${c.name} is not computed but carries a demand');
      expect(c.capacity, isNull, reason: '${c.name} is not computed but carries a capacity');
    }
  });

  test('the spacing row names the requirement and the provision', () {
    final r = designPileCap(_cap())!;
    final row = r.checks.firstWhere((c) => c.name.contains('PILE SPACING'));
    // 3 phi = 1800 is the requirement; the spacing provided is the capacity.
    expect(row.demand, 1800);
    expect(row.capacity, greaterThan(1800));
    expect(row.verdict, CapVerdict.withinLimit);
    expect(row.note, contains('Required: a centre spacing of at least 3 φ'));
    expect(row.note, contains('Provided:'));
    expect(row.note, contains('a larger spacing is not a failure'));
  });

  test('the sweep the sheet difference was measured on', () {
    // Bars and width per cap, as recorded in
    // deck/specs/findings-pile-cap-crack.md. A change here is a change to a
    // number a reader was given, so it has to be a deliberate edit.
    final cases = <(String, PileCapInput, int, double)>[
      ('col1/9/Pu4000', _cap(puKn: 4000), 29, 0),
      ('col1/9/Pu6000', _cap(puKn: 6000), 44, 0),
      ('col1/9/Pu9000', _cap(puKn: 9000), 66, 0.138),
      ('col1/4/Pu3000', _cap(pileCount: 4, puKn: 3000), 25, 0),
      ('col1/4/Pu4500', _cap(pileCount: 4, puKn: 4500), 38, 0),
      ('col1/9/Pu6000/t1800', _cap(thicknessMm: 1800), 36, 0),
      ('col1/9/Pu6000/phi25', _cap(bottomBarMm: 25), 28, 0),
    ];
    for (final (label, input, bars, wk) in cases) {
      final d = PileCapDesign.tryFrom(input)!;
      expect(d.barsX, bars, reason: '$label: bottom bars in x');
      expect(d.wk, closeTo(wk, 0.0005), reason: '$label: crack width');
    }
  });
}
