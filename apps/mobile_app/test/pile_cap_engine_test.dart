// Parity against the "كاب خوازيق Pile Cap" sheet of build311
// (sha256 28718e2cb740cd227f16c52ce693b3411db707fed2100665847ada485a4337fa).
// Expected values are the sheet's own cached results, read cell by cell; the
// cell address is named beside each one so the next build can be checked in
// minutes rather than by argument.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/pile_cap_engine.dart';

import 'pile_cap_fixture.dart';

/// A check by its name, not by its place in the list.
///
/// The list grew at its head - PILE CAPACITY and PILE IN UPLIFT were added
/// before the punching rows - so every index after them moved by two, and a
/// test that asked for `checks[9]` was handed the clear-spacing row while its
/// comment still said bearing. The numbers it compares are the sheet's and
/// they did not change; only the position did. A name is what a reader checks
/// anyway.
CapCheck _check(PileCapResult r, String name) =>
    r.checks.firstWhere((c) => c.name.contains(name));

void main() {
  final input = samplePileCapInput();
  final r = designPileCap(input)!;

  test('reactions are rigid and sum to Pu (cells C64..C70)', () {
    expect(r.centroidX, closeTo(2600, 1e-9));
    expect(r.centroidY, closeTo(2600, 1e-9));
    expect(r.sumX2, closeTo(19874400, 1e-3));
    expect(r.sumY2, closeTo(19874400, 1e-3));
    expect(r.pileLoadMaxKn, closeTo(666.666666666667, 1e-9));
    expect(r.pileLoadMinKn, closeTo(666.666666666667, 1e-9));
    expect(r.sumQ, closeTo(6000, 1e-9));
  });

  test('punching at the column (cells C77..C89)', () {
    expect(r.dPunch, closeTo(1405, 1e-9));
    expect(r.boColumn, closeTo(8020.0, 1e-9));
    expect(r.pilesDeducted, closeTo(1.01072197351843, 1e-12));
    expect(r.qUpColumn, closeTo(0.4726782111436463, 1e-12));
    expect(r.lambdaS, closeTo(0.918503718674669, 1e-12));
    // The sheet's C88 is 1.298025, and it is the sheet's because C87
    // (qcup_cap) was written as 0.316 lambda_s sqrt(fcu/gamma_c), which is
    // 4-46-b at a/b = 0.5 rather than the 1.70 N/mm2 ceiling of 4-46-c. It sat
    // below both printed equations, so the cap was under-stated by 31 per cent
    // at fcu 30. The engine now uses the printed ceiling, and the ratio falls
    // with it; both are pinned so neither drifts.
    expect(
      r.qCupColumn,
      closeTo(1.70, 1e-12),
      reason: 'the 1.70 ceiling of 4-46-c, not the sheet\'s C87',
    );
    expect(_check(r, 'PUNCHING AT COLUMN').ratio!, closeTo(0.27804600655508577, 1e-12));
  });

  test('punching at the pile (cells C95..C101)', () {
    expect(r.boPile, closeTo(6298.89327044754, 1e-9));
    expect(r.qUpPile, closeTo(0.0753300346248946, 1e-12));
    expect(
      r.qCupPile,
      closeTo(1.70, 1e-12),
      reason: 'the same 4-46-c ceiling applies at the pile',
    );
    expect(_check(r, 'PUNCHING AT PILE').ratio!, closeTo(0.04431178507346742, 1e-12));
  });

  test('one-way shear both directions (cells C106..C123)', () {
    expect(r.shearSectionX, closeTo(3205, 1e-9));
    expect(r.shearSectionY, closeTo(3205, 1e-9));
    expect(r.vX, closeTo(2000, 1e-9));
    expect(r.vY, closeTo(2000, 1e-9));
    expect(r.qUx, closeTo(0.273747604708459, 1e-12));
    expect(r.qUy, closeTo(0.273747604708459, 1e-12));
    expect(r.qCu, closeTo(0.715541752799933, 1e-12));
    expect(_check(r, 'ONE-WAY SHEAR X').ratio!, closeTo(0.38257390800366, 1e-12));
  });

  test('flexure at the column faces (cells C129..C144)', () {
    expect(r.mX, closeTo(6840, 1e-9));
    expect(r.mY, closeTo(6840, 1e-9));
    expect(r.dFlex, closeTo(1415, 1e-9));
    expect(r.asFlexure, closeTo(14256.0051216342, 1e-6));
    expect(r.muMax, closeTo(39355.7346, 1e-4));
  });

  test(
    'crack requirement governs the steel, cl 4-3-2-2 (cells C265, C142)',
    () {
      expect(r.wMax, closeTo(0.2, 1e-12));
      expect(r.asCrack, closeTo(23491.522637760143, 1e-6));
      expect(r.asCrack, greaterThan(r.asFlexure));
      expect(r.barCount, 75);
      expect(r.barSpacing, closeTo(68.24324324324324, 1e-9));
      expect(r.asProvidedPerM, closeTo(4531.143250369894, 1e-6));
    },
  );

  test(
    'at the sheet\'s service moment the cap is uncracked, and the width is 0 '
    '(cells C181..C190)',
    () {
      // The sheet prints 0.199 mm against 0.20 here, and that number is the
      // sheet's because its strain carried no (1 - b1 b2 (M_cr/M)^2) bracket
      // of Eq [4-83] - the note at the head of pile_cap_crack_test says the
      // same thing from the other side. With the bracket:
      //   M_cr = f_ctr I_g / y_t = 0.6 sqrt(30) x 5200 x 1500^3 / 12 / 750
      //        = 6408 kN.m
      // against the sheet's own service moment, 6840 / 1.4 = 4886 kN.m, so
      // M_cr/M > 1, the bracket is negative and no crack is computed. A width
      // printed there would be a number the clause does not produce.
      //
      // What the sheet sized is untouched: the crack steel is sized on the
      // service stress, not on the width, so the 23491 mm2 and the 75 bars
      // stand, and only the printed width changes.
      expect(r.sRm, closeTo(143.79531312882364, 1e-9));
      expect(r.fs, closeTo(162.8238354364334, 1e-9));
      expect(r.wk, 0);
      expect(_check(r, 'CRACK WIDTH').verdict, CapVerdict.withinLimit);
      expect(r.crackLine, startsWith('PASS'));
    },
  );

  test('sized on flexure alone the same cap fails at 0.458 (cell C271)', () {
    expect(r.wkFlexureOnly, closeTo(0.457910365695295, 1e-12));
    expect(r.wkFlexureOnly / r.wMax, greaterThan(2.2));
  });

  // cl. 6-7-1 has no numbered sub-clauses: its contents are five numbered
  // items, and the two this test reads are items 3 and 5, p.6-69. The name used
  // to cite 6-7-1-3, which is a clause number the print does not carry.
  test('minimum and top steel, cl 6-7-1 items 3 and 5 (cells C237, C238)', () {
    expect(r.asMin, closeTo(2250, 1e-9));
    expect(r.asTop, closeTo(1500, 1e-9));
    expect(r.asProvidedPerM, greaterThan(r.asMin));
  });

  test('clear spacing follows cl 7-3-3-1 with no code maximum (cell C270)', () {
    expect(r.clearSpacing, closeTo(48.24324324324324, 1e-9));
    expect(clearSpacingOk(r, input), isTrue);
  });

  test('bearing and anchorage (cells C161..C175)', () {
    expect(r.bearingCapacity, closeTo(9648, 1e-9));
    expect(r.ld, closeTo(972.203468478169, 1e-9));
    expect(r.ldAvailable, closeTo(1125, 1e-9));
    expect(_check(r, 'BEARING').ratio!, closeTo(0.621890547263682, 1e-12));
    expect(_check(r, 'ANCHORAGE').ratio!, closeTo(0.864180860869484, 1e-12));
  });

  test('strut geometry, and the stress limit stays uncomputed (cells C150..C158)', () {
    expect(r.strutArm, closeTo(2620, 1e-9));
    expect(r.strutTan, closeTo(0.540076335877863, 1e-12));
    expect(r.strutTension, closeTo(1234.39340400471, 1e-9));
    final strut = r.checks.firstWhere((c) => c.name.contains('الشديلة'));
    expect(strut.verdict, CapVerdict.notComputed);
    // The clause that permits the model is 6-7-2-4 (item 3), printed p.6-73:
    // "يمكن استخدام طريقة الضاغط والشداد في تصميم الأساسات والهامات طبقاً
    // لبند (١-٦)". It is not 4-2-7-2: section 4-2-7 is punching shear, read on
    // printed p.4-27 and p.4-28 (Eq [4-46-a/b/c], Eq [4-47-a/b]), and it says
    // nothing about a strut. The note cited 6-7-4-4 until now, which is the
    // same four digits with the last two groups the wrong way round - the
    // print is Arabic and its clause numbers render right to left.
    expect(strut.note, contains('6-7-2-4'));
    expect(strut.note, contains('6-73'));
    expect(strut.note, isNot(contains('4-2-7-2')));
  });

  test('geometry: edge distance 780, pile spacing 1820 against 3 phi 1800 (C51, C53)', () {
    expect(r.minEdge, closeTo(780, 1e-9));
    expect(r.minSpacing, closeTo(1820, 1e-9));
    expect(_check(r, 'PILE SPACING').ratio!, closeTo(0.989010989010989, 1e-12));
  });

  test(
    'overall is REVIEW because one check is uncomputed, and nothing is over',
    () {
      expect(r.overLimit, 0);
      // Three not computed, not one. The strut-and-tie stress limit was the
      // only one before; now the pile capacity row and the uplift row are also
      // uncomputed, because this input carries no service load and the
      // allowable capacity is a service value. The capacity row used to pass on
      // the ultimate load with no conversion at all.
      expect(r.notComputed, 3);
      expect(r.overall, startsWith('REVIEW'));
    },
  );

  test(
    'a cap that computes every check would report PASS, which the sheet cannot',
    () {
      final full = designPileCap(input)!;
      final checks = full.checks
          .where((c) => c.verdict != CapVerdict.notComputed)
          .toList();
      expect(checks.every((c) => c.verdict != CapVerdict.overLimit), isTrue);
      // The engine's own status function can reach PASS; the sheet's cannot.
      final allWithin = PileCapResult(
        centroidX: full.centroidX,
        centroidY: full.centroidY,
        sumX2: full.sumX2,
        sumY2: full.sumY2,
        pileLoads: full.pileLoads,
        pileLoadMaxKn: full.pileLoadMaxKn,
        pileLoadMinKn: full.pileLoadMinKn,
        pileLoadMaxServiceKn: full.pileLoadMaxServiceKn,
        pileLoadMinServiceKn: full.pileLoadMinServiceKn,
        pileRatio: full.pileRatio,
        sumQ: full.sumQ,
        dPunch: full.dPunch,
        boColumn: full.boColumn,
        pilesDeducted: full.pilesDeducted,
        qUpColumn: full.qUpColumn,
        lambdaS: full.lambdaS,
        qCupColumn: full.qCupColumn,
        qUpPile: full.qUpPile,
        boPile: full.boPile,
        qCupPile: full.qCupPile,
        shearSectionX: full.shearSectionX,
        shearSectionY: full.shearSectionY,
        vX: full.vX,
        vY: full.vY,
        qUx: full.qUx,
        qUy: full.qUy,
        qCu: full.qCu,
        mX: full.mX,
        mY: full.mY,
        dFlex: full.dFlex,
        asFlexure: full.asFlexure,
        muMax: full.muMax,
        asCrack: full.asCrack,
        asMin: full.asMin,
        asTop: full.asTop,
        barCount: full.barCount,
        barSpacing: full.barSpacing,
        asProvidedPerM: full.asProvidedPerM,
        clearSpacing: full.clearSpacing,
        sRm: full.sRm,
        fs: full.fs,
        wk: full.wk,
        wMax: full.wMax,
        wkFlexureOnly: full.wkFlexureOnly,
        bearingCapacity: full.bearingCapacity,
        ld: full.ld,
        ldAvailable: full.ldAvailable,
        strutArm: full.strutArm,
        strutTan: full.strutTan,
        strutTension: full.strutTension,
        minEdge: full.minEdge,
        minSpacing: full.minSpacing,
        checks: checks,
      );
      expect(allWithin.overall, startsWith('PASS'));
    },
  );

  test('the thickness check is 400 mm or the smaller column side', () {
    // cl. 6-7-1 item 5, p. 6-69. It was 250 mm here, which passed a cap the
    // code refuses: 150 mm under the minimum, and the default cap is thinner
    // than the code's floor.
    // The column's smaller side sets the floor when it is over 400.
    final square = input.copyWith(columnXMm: 600, columnYMm: 600);
    expect(square.minThicknessMm, 600);
    expect(
      PileCapDesign.tryFrom(square.copyWith(thicknessMm: 600))!.thicknessOk,
      isTrue,
    );

    final wide = input.copyWith(columnXMm: 500, columnYMm: 900);
    expect(wide.minThicknessMm, 500);

    // A column under 400 in both directions is floored at 400, not at the
    // column, and not at the 250 this check used to compare against.
    final small = input.copyWith(columnXMm: 300, columnYMm: 350);
    expect(small.minThicknessMm, 400);
  });
  group('a refusal names itself, it is not a sentence a caller invents', () {
    test('no grades is missingInput', () {
      expect(
        PileCapDesign.refusalFor(const PileCapInput()),
        PileCapRefusal.missingInput,
      );
    });

    test('a pile with no position is missingInput, and the name says which', () {
      // Six piles on the nine-position default layout: the loads divide by six
      // and the coordinates come from nine, which is an input error the engine
      // refuses - and the row used to call it "the grades are not entered".
      const i = PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20, pileCount: 6);
      expect(PileCapDesign.refusalFor(i), PileCapRefusal.missingInput);
      expect(i.missing.join(' '), contains('position for every pile'));
    });

    test('a complete cap has no refusal, and it designs', () {
      const i = PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20);
      expect(PileCapDesign.refusalFor(i), isNull);
      expect(PileCapDesign.tryFrom(i), isNotNull);
    });
  });

}
