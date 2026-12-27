// The ribbed slab against 6-2-2 and the two α/β tables, by hand.
//
// This is the file the user asked about by name: the α/β table for a complete
// flange with a live load above 5 kN/m² is **not in the scanned copy**, and the
// engine's answer is a refusal rather than a borrowed table. That refusal is
// the first thing asserted below.
//
// The moments are eq [6-7a/b] p.6-8: M1 = alpha w a^2 / 8 and
// M2 = beta w b^2 / 8, with alpha and beta **independent coefficients per
// direction**, not shares of one number. Table (6-2-a) p.6-9 gives 0.543 and
// 0.262 at r = 1.2; table (6-2-b) p.6-15 gives 0.672 and 0.328 at the same r.
//
//   a = 4.0 m, b = 4.8 m, r = 1.2, w = 10 kN/m2, simply supported (1/8):
//     complete flange:   M1 = 0.543 * 10 * 16 / 8   = 10.86 kNm/m
//                        M2 = 0.262 * 10 * 23.04 / 8 = 7.5456 kNm/m
//     incomplete flange: M1 = 0.672 * 10 * 16 / 8   = 13.44 kNm/m
//                        M2 = 0.328 * 10 * 23.04 / 8 = 9.4464 kNm/m
//
// The dimensional limits are 6-2-2-1 p.6-14 (ribbed) and 6-2-3 p.6-15
// (waffle): e <= 700 or S <= 1500; b >= max(100, t/3) or max(100, t/4);
// ts >= max(50, e/10) or max(50, e/12).
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/input/tools/slab_ribbed_two_way_tables.dart';

RibbedDimensions dims({
  RibbedKind kind = RibbedKind.ribbed,
  double spacing = 400,
  double width = 120,
  double topping = 60,
  double depth = 300,
}) =>
    RibbedDimensions(
      kind: kind,
      ribSpacingMm: spacing,
      ribWidthMm: width,
      toppingMm: topping,
      depthMm: depth,
    );

void main() {
  group('the α/β branch of 6-2-2-3, and the case the code does not print', () {
    test('a complete flange with 3 kN/m2 goes to table (6-2-a)', () {
      final b = ribbedTwoWayBranch(liveLoadKnm2: 3, flangeComplete: true);
      expect(b.hasTable, isTrue);
      expect(b.table, RibbedTwoWayTable.completeFlange);
      expect(b.clause, contains('6-2-2-3'));
      expect(b.refusal, isNull);
    });

    test('a complete flange with 6 kN/m2 is REFUSED: table (6-3) is not an '
        'α/β table and is not in the copy', () {
      final b = ribbedTwoWayBranch(liveLoadKnm2: 6, flangeComplete: true);
      expect(b.hasTable, isFalse);
      expect(b.table, isNull);
      expect(b.refusal, isNotNull);
      expect(b.refusal, contains('6-3'));
      expect(b.refusal, contains('5 kN/m'));
      // And the arithmetic refuses with it, rather than borrowing (6-2-a).
      expect(
        ribbedTwoWayAlphaBeta(r: 1.2, liveLoadKnm2: 6, flangeComplete: true),
        isNull,
      );
      expect(
        ribbedTwoWayMoments(
          shortSpanM: 4.0,
          longSpanM: 4.8,
          wuKnm2: 10,
          liveLoadKnm2: 6,
          flangeComplete: true,
          momentCase: SlabMomentCase.simplySupported,
        ),
        isNull,
      );
    });

    test('5.0 kN/m2 exactly is still on table (6-2-a): the clause says above',
        () {
      final b = ribbedTwoWayBranch(liveLoadKnm2: 5.0, flangeComplete: true);
      expect(b.table, RibbedTwoWayTable.completeFlange);
    });

    test('an incomplete flange takes table (6-2-b) at any live load', () {
      for (final live in [2.0, 6.0, 20.0]) {
        final b = ribbedTwoWayBranch(liveLoadKnm2: live, flangeComplete: false);
        expect(b.table, RibbedTwoWayTable.incompleteFlange);
      }
    });
  });

  group('the two printed tables', () {
    test('r = 1.2: (6-2-a) 0.543 and 0.262, (6-2-b) 0.672 and 0.328', () {
      final a = twoWayAlphaBeta(1.2, flange: CompressionFlange.complete)!;
      expect(a.alpha, 0.543);
      expect(a.beta, 0.262);
      expect(a.interpolated, isFalse);
      expect(a.basis, contains('6-2-a'));

      final b = twoWayAlphaBeta(1.2, flange: CompressionFlange.incomplete)!;
      expect(b.alpha, 0.672);
      expect(b.beta, 0.328);
      expect(b.sum, closeTo(1.0, 1e-12));
    });

    test('an r between printed rows is interpolated, and says so', () {
      // Halfway between 1.2 and 1.3: (0.543 + 0.606)/2 = 0.5745 and
      // (0.262 + 0.212)/2 = 0.237.
      final v = twoWayAlphaBeta(1.25, flange: CompressionFlange.complete)!;
      expect(v.alpha, closeTo(0.5745, 1e-12));
      expect(v.beta, closeTo(0.237, 1e-12));
      expect(v.interpolated, isTrue);
    });

    test('an r outside 1.0 to 2.0 is refused, never clamped or invented', () {
      expect(twoWayAlphaBeta(2.5, flange: CompressionFlange.complete), isNull);
      expect(twoWayAlphaBeta(0.9, flange: CompressionFlange.complete), isNull);
      expect(twoWayAlphaBeta(1.0, flange: CompressionFlange.complete), isNotNull);
      expect(twoWayAlphaBeta(2.0, flange: CompressionFlange.complete), isNotNull);
    });
  });

  group('the two-way moments, eq [6-7]', () {
    test('complete flange, r = 1.2: 10.86 and 7.5456 kNm/m', () {
      final m = ribbedTwoWayMoments(
        shortSpanM: 4.0,
        longSpanM: 4.8,
        wuKnm2: 10,
        liveLoadKnm2: 3,
        flangeComplete: true,
        momentCase: SlabMomentCase.simplySupported,
      )!;
      expect(m.alpha, 0.543);
      expect(m.beta, 0.262);
      expect(m.factor, closeTo(1 / 8, 1e-12));
      expect(m.mShortKNmPerM, closeTo(10.86, 1e-12));
      expect(m.mLongKNmPerM, closeTo(7.5456, 1e-12));
    });

    test('incomplete flange, same panel: 13.44 and 9.4464 kNm/m', () {
      final m = ribbedTwoWayMoments(
        shortSpanM: 4.0,
        longSpanM: 4.8,
        wuKnm2: 10,
        liveLoadKnm2: 3,
        flangeComplete: false,
        momentCase: SlabMomentCase.simplySupported,
      )!;
      expect(m.mShortKNmPerM, closeTo(13.44, 1e-12));
      expect(m.mLongKNmPerM, closeTo(9.4464, 1e-12));
    });

    test('a continuous support takes the hogging coefficient -1/16', () {
      final m = ribbedTwoWayMoments(
        shortSpanM: 4.0,
        longSpanM: 4.8,
        wuKnm2: 10,
        liveLoadKnm2: 3,
        flangeComplete: true,
        momentCase: SlabMomentCase.continuousSupportHogging,
      )!;
      expect(m.factor, closeTo(-1 / 16, 1e-12));
      // 0.543 * 10 * 16 * (-1/16) = -5.43
      expect(m.mShortKNmPerM, closeTo(-5.43, 1e-12));
    });
  });

  group('the dimensional limits of 6-2-2-1 and 6-2-3', () {
    test('a compliant ribbed panel has no failure', () {
      expect(dims().failures(), isEmpty);
    });

    test('a clear space over 700 mm fails, and the clause is named', () {
      final f = dims(spacing: 800).failures();
      // Two rows, not one: at e = 800 the topping floor is e/10 = 80 mm and
      // the 60 mm topping is short as well. The spacing row is the one asked
      // for here.
      final spacingRow = f.firstWhere((x) => x.required.contains('700'));
      expect(spacingRow.clause, contains('6-2-2-1'));
      expect(spacingRow.given, 800);
      expect(f.length, 2);
    });

    test('a rib narrower than t/3 fails: 90 mm against 100 at t = 300', () {
      // max(100, 300/3) = 100, so 90 is short by 10 mm.
      final f = dims(width: 90).failures();
      expect(f.any((x) => x.what.contains('rib')), isTrue);
    });

    test('a topping thinner than max(50, e/10) fails: 45 against 50', () {
      // e = 400 -> e/10 = 40, so the 50 mm floor governs.
      final f = dims(topping: 45).failures();
      expect(f.any((x) => x.what.contains('topping') || x.what.contains('t_s')),
          isTrue);
    });

    test('a topping of 60 passes at e = 400 and fails at e = 700', () {
      expect(dims(spacing: 400, topping: 60).failures(), isEmpty);
      // e = 700 -> e/10 = 70 > 60.
      expect(dims(spacing: 700, topping: 60).failures(), isNotEmpty);
    });

    test('a waffle uses t/4 and S/12, and 1500 mm between centres', () {
      // 1200 mm centres with a 150 mm rib: clear space 1050, and the waffle
      // clause measures its e between centres, so the topping floor is
      // 1200/12 = 100 mm, not 1050/12.
      final ok = dims(
        kind: RibbedKind.waffle,
        spacing: 1200,
        width: 150,
        topping: 110,
        depth: 300,
      );
      expect(ok.clearSpaceMm, closeTo(1050, 1e-9));
      expect(ok.centreSpacingMm, closeTo(1200, 1e-9));
      expect(ok.failures(), isEmpty);

      // 90 mm is short of the 100 mm the same panel asks for.
      final thin = dims(
        kind: RibbedKind.waffle,
        spacing: 1200,
        width: 150,
        topping: 90,
        depth: 300,
      );
      expect(thin.failures().any((x) => x.required.contains('100')), isTrue);

      final wide = dims(kind: RibbedKind.waffle, spacing: 1600, width: 150,
          topping: 140, depth: 300);
      expect(wide.failures().first.clause, contains('6-2-3'));
    });

    test('the ribbed panel reads its spacing as clear space, the waffle as '
        'centres: one field, two meanings, both named', () {
      final ribbed = dims(spacing: 400, width: 120);
      expect(ribbed.clearSpaceMm, closeTo(400, 1e-9));
      expect(ribbed.centreSpacingMm, closeTo(520, 1e-9));

      final waffle = dims(kind: RibbedKind.waffle, spacing: 520, width: 120);
      expect(waffle.clearSpaceMm, closeTo(400, 1e-9));
      expect(waffle.centreSpacingMm, closeTo(520, 1e-9));
    });
  });
}
