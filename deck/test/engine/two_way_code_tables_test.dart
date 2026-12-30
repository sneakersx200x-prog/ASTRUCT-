// The printed two-way coefficient tables, the concentrated load of
// cl. 6-2-1-5-2, and the two conditions of cl. 6-2-1-4.
//
// Every expected number here is either read off the printed page or computed
// from the equation the page prints, and each group says which. Nothing is
// recorded from this engine's own output: a test that compares the code with
// itself passes when both are wrong.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_concentrated_load.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/design/slab/slab_yield_line.dart';
import 'package:astruct/engine/design/slab/two_way_code_coefficients.dart';

void main() {
  group('table (6-1), p.6-8, at every printed ratio', () {
    // Read off the page right to left: r 1.0 .. 2.0.
    const printedAlpha = <double>[
      0.35,
      0.40,
      0.45,
      0.50,
      0.55,
      0.60,
      0.65,
      0.70,
      0.75,
      0.80,
      0.85,
    ];
    const printedBeta = <double>[
      0.35,
      0.29,
      0.25,
      0.21,
      0.18,
      0.16,
      0.14,
      0.12,
      0.11,
      0.09,
      0.08,
    ];

    test('alpha and beta are the printed values, column by column', () {
      for (var i = 0; i < kTwoWayPrintedRatios.length; i++) {
        final r = kTwoWayPrintedRatios[i];
        final c = twoWayCodeCoefficients(ratio: r, liveLoadKnm2: 2);
        expect(c.table, TwoWayCoefficientTable.table61);
        expect(
          c.alpha,
          closeTo(printedAlpha[i], 1e-12),
          reason: 'alpha at r $r',
        );
        expect(
          c.beta,
          closeTo(printedBeta[i], 1e-12),
          reason: 'beta at r $r',
        );
      }
    });

    test('the engine reads the table, not Eq 6-8', () {
      // Eq 6-8 would give 0.0875 at r = 2.0; the printed table gives 0.08.
      final d = designTwoWaySolid(
        shortSpan: 3,
        longSpan: 6,
        wuKnm2: 1.4 * 6 + 1.6 * 2,
        wDeadKnm2: 6,
        wLiveKnm2: 2,
        fcu: 25,
        fy: 400,
        coverMm: 20,
        barMm: 12,
        shortContinuity: 1,
        longContinuity: 1,
        thicknessOverrideMm: 200,
      );
      expect(d, isNotNull);
      expect(d!.codeTable, TwoWayCoefficientTable.table61);
      expect(d.beta, closeTo(0.08, 1e-12));
      expect(d.mPosLongCode, closeTo(0.08 * 11.6 * 36 / 10, 1e-9));
    });
  });

  group('table (6-2-b), p.6-15', () {
    test('alpha + beta is exactly 1 at every printed column', () {
      for (final r in kTwoWayPrintedRatios) {
        final c = twoWayCodeCoefficients(ratio: r, liveLoadKnm2: 6);
        expect(c.table, TwoWayCoefficientTable.table62b);
        expect(
          c.alpha + c.beta,
          closeTo(1.0, 1e-12),
          reason: 'alpha + beta at r $r',
        );
      }
    });

    test('the switch is the entered live load, at the printed 5', () {
      expect(
        twoWayCoefficientTableFor(5.0),
        TwoWayCoefficientTable.table61,
        reason: 'the clause says "does not exceed 5" for table (6-1)',
      );
      expect(
        twoWayCoefficientTableFor(5.0001),
        TwoWayCoefficientTable.table62b,
      );
    });

    // 1.15 sits between the printed columns 1.1 and 1.2, so the row is read
    // between alpha 0.40 and 0.45 and between beta 0.29 and 0.25 - not between
    // 1.0 and 1.1, which is where 0.375 would come from. 1.05 is the ratio
    // that lands halfway between 1.0 and 1.1, and it is checked beside it so a
    // bracket that slipped by one column cannot pass as interpolation.
    test('between two printed columns the row is interpolated, not stepped',
        () {
      final mid = twoWayCodeCoefficients(ratio: 1.15, liveLoadKnm2: 2);
      expect(mid.alpha, closeTo((0.40 + 0.45) / 2, 1e-12));
      expect(mid.beta, closeTo((0.29 + 0.25) / 2, 1e-12));
      final low = twoWayCodeCoefficients(ratio: 1.05, liveLoadKnm2: 2);
      expect(low.alpha, closeTo((0.35 + 0.40) / 2, 1e-12));
      expect(low.beta, closeTo((0.35 + 0.29) / 2, 1e-12));
      // A quarter of the way, so a step or a rounding to the nearest column
      // would give 0.40 rather than 0.4125.
      final quarter = twoWayCodeCoefficients(ratio: 1.125, liveLoadKnm2: 2);
      expect(quarter.alpha, closeTo(0.40 + 0.25 * (0.45 - 0.40), 1e-12));
      expect(quarter.beta, closeTo(0.29 + 0.25 * (0.25 - 0.29), 1e-12));
    });

    test('the interpolated value is never outside the two printed columns', () {
      for (var r = 1.0; r <= 2.0; r += 0.01) {
        final c = twoWayCodeCoefficients(ratio: r, liveLoadKnm2: 2);
        for (var i = 0; i < kTwoWayPrintedRatios.length - 1; i++) {
          if (r >= kTwoWayPrintedRatios[i] && r <= kTwoWayPrintedRatios[i + 1]) {
            final lo = kTable61Alpha[i], hi = kTable61Alpha[i + 1];
            expect(c.alpha, greaterThanOrEqualTo(lo - 1e-12));
            expect(c.alpha, lessThanOrEqualTo(hi + 1e-12));
            break;
          }
        }
      }
    });

    test('outside the printed range the last column is held, not extended', () {
      final c = twoWayCodeCoefficients(ratio: 2.4, liveLoadKnm2: 2);
      expect(c.beta, closeTo(0.08, 1e-12));
    });
  });

  group('concentrated load, cl. 6-2-1-5-2 p.6-13', () {
    // A 5 m by 6 m panel, 140 mm, cover 20: S1 = S2 = 300 + 40 + 140 = 480 mm.
    SlabConcentratedLoadResult run({bool line = false}) =>
        designConcentratedLoad(
          load: SlabConcentratedLoadInput(
            pKnm: 20,
            t1Mm: 300,
            t2Mm: 300,
            isLineLoad: line,
          ),
          shortSpanM: 5,
          longSpanM: 6,
          coverMm: 20,
          thicknessMm: 140,
          denominatorShort: 10,
          denominatorLong: 10,
          distributedShortKnmPerM: 15.913125,
          distributedLongKnmPerM: 11.569688,
        );

    test('the shares are Eq 6-13a and 6-13b', () {
      final r = run();
      expect(r.refused, isFalse);
      expect(r.pShortKnm, closeTo(20 * 6 / 11, 1e-12));
      expect(r.pLongKnm, closeTo(20 * 5 / 11, 1e-12));
      expect(r.pShortKnm + r.pLongKnm, closeTo(20, 1e-12));
    });

    test('the widths are Eq 6-14 and 6-15 on the figure 6-3 contact spread',
        () {
      final r = run();
      expect(r.s1Mm, closeTo(480, 1e-12));
      expect(r.s2Mm, closeTo(480, 1e-12));
      expect(r.widthShortMm, closeTo(480 + 0.4 * 5000, 1e-9));
      expect(
        r.widthLongMm,
        closeTo(480 + 0.4 * 5000 * (2 - 5 / 6), 1e-9),
      );
    });

    test('the extra moment is the share over the printed width', () {
      final r = run();
      expect(r.extraShortKnmPerM, closeTo(2.199413, 1e-6));
      expect(r.extraLongKnmPerM, closeTo(1.938819, 1e-6));
    });

    test('the two are shown apart and only their sum is designed on', () {
      final r = run();
      expect(r.distributedShortKnmPerM, closeTo(15.913125, 1e-9));
      expect(
        r.totalShortKnmPerM,
        closeTo(15.913125 + 2.199413, 1e-5),
      );
      expect(r.totalLongKnmPerM, closeTo(11.569688 + 1.938819, 1e-5));
    });

    test('a ratio above 1.5 is refused with the ratio in the line', () {
      final r = designConcentratedLoad(
        load: const SlabConcentratedLoadInput(
          pKnm: 20,
          t1Mm: 300,
          t2Mm: 300,
        ),
        shortSpanM: 3,
        longSpanM: 6,
        coverMm: 20,
        thicknessMm: 200,
        denominatorShort: 10,
        denominatorLong: 10,
      );
      expect(r.refused, isTrue);
      expect(r.refusal, ConcentratedLoadRefusal.ratioAboveLimit);
      expect(r.refusalLine, contains('2.00'));
      expect(r.refusalLine, contains('above 1.5'));
    });

    test('a line load is refused by name to cl. 6-2-1-5-1', () {
      final r = run(line: true);
      expect(r.refused, isTrue);
      expect(r.refusal, ConcentratedLoadRefusal.lineLoad);
      expect(r.refusalLine, contains('6-2-1-5-1'));
    });
  });

  group('yield-line conditions, cl. 6-2-1-4 p.6-10', () {
    test('k 0.18 is c/d 0.25, and the ordinary limit is 0.32', () {
      expect(kFromCOverD(0.25), closeTo(0.18, 1e-12));
      expect(cOverDFromK(0.18), closeTo(0.25, 1e-12));
      expect(cOverDFromK(0.223232), closeTo(0.32, 1e-5));
    });

    test('not used means not applicable, not a pass', () {
      final rows = yieldLineConditions(
        methodUsed: false,
        hoggingMomentKnmPerM: 10,
        saggingMomentKnmPerM: 10,
        kOfSection: 0.2,
      );
      expect(rows.length, 2);
      for (final row in rows) {
        expect(row.applicable, isFalse);
        expect(row.holds, isFalse);
        expect(row.line, contains('not applicable'));
      }
    });

    test('a section that passes the ordinary limit can fail c/d 0.25', () {
      // k 0.20 is below the ordinary 0.223232 and above the yield-line 0.18.
      final rows = yieldLineConditions(
        methodUsed: true,
        hoggingMomentKnmPerM: 12,
        saggingMomentKnmPerM: 10,
        kOfSection: 0.20,
      );
      final cd = rows.firstWhere((r) => r.name == 'c/d');
      expect(cd.value, closeTo(0.28175, 1e-5));
      expect(cd.holds, isFalse);
      final ratio = rows.firstWhere((r) => r.name == "M'u / Mu");
      expect(ratio.value, closeTo(1.2, 1e-12));
      expect(ratio.holds, isTrue);
    });

    test('the ratio condition holds inside 0.75 to 1.5 and not outside', () {
      YieldLineCondition row(double hog) => yieldLineConditions(
        methodUsed: true,
        hoggingMomentKnmPerM: hog,
        saggingMomentKnmPerM: 10,
        kOfSection: 0.15,
      ).firstWhere((r) => r.name == "M'u / Mu");

      expect(row(7.5).holds, isTrue);
      expect(row(15).holds, isTrue);
      expect(row(7.4).holds, isFalse);
      expect(row(15.1).holds, isFalse);
    });
  });
}
