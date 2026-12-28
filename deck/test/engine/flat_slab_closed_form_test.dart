// The flat slab against the code's own tables and equations, by hand.
//
// ECP 203-2025 cl. 6-2-5, printed pp.6-16 to 6-24. Three things in this file
// are table lookups rather than formulas, and each one is checked against the
// table it comes from, named:
//
//   table 6-3, p.6-18   the divisor of the clear span for the minimum thickness
//   table 6-5, p.6-24   the share of the static moment each strip takes
//   eq 6-18, p.6-24     the static moment itself
//
// The panel: 6.0 x 5.0 m centre to centre, 200 mm thick, 400 x 400 column,
// f_cu 30, f_y 420, dead 2.0 and live 3.0 kN/m2 (the slab weighs itself at
// 25 * 0.2 = 5.0), three panels each way, adjacent spans within 5 %, bays
// within 10 %, an edge bay 5.0 m against an interior 6.0 m.
//
//   W = 1.40 * 2.0 + 1.60 * 3.0 + 1.40 * 5.0 = 14.60 kN/m2
//   L1x = 6.0 - 2 * 0.4 / 3 = 5.733333 m
//   M0x = W L2 / 8 * L1x^2 = 14.60 * 5.0 / 8 * 32.871111 = 299.9489 kNm
//   L1y = 5.0 - 2 * 0.4 / 3 = 4.733333 m
//   M0y = 14.60 * 6.0 / 8 * 22.404444 = 245.3287 kNm
//
//   column strip, interior negative: 45 % of M0x = 134.977 kNm over 2.5 m
//                                    = 53.991 kNm per metre
//   middle strip, interior negative: 15 % of M0x = 44.992 kNm over 2.5 m
//                                    = 17.997 kNm per metre
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/engine/results/check.dart';

const panel = FlatSlabInput(
  spanXM: 6.0,
  spanYM: 5.0,
  thicknessMm: 200,
  coverMm: 25,
  barDiaMm: 12,
  columnXmm: 400,
  columnYmm: 400,
  columnReactionKn: 800,
  fcu: 30,
  fy: 420,
  liveLoadKnm2: 3.0,
  deadLoadKnm2: 2.0,
  panelsX: 3,
  panelsY: 3,
  adjacentSpanDiff: 0.05,
  nonAdjacentSpanDiff: 0.10,
  edgeBayM: 5.0,
  interiorBayM: 6.0,
);

Check row(FlatSlabResult r, String id) =>
    r.checks.firstWhere((c) => c.id == id);

void main() {
  group('table 6-3, the minimum thickness divisor', () {
    test('f_y 420 is 33 interior, 30 exterior without a beam, 33 with one', () {
      // The row of the table for 420 N/mm2, read as printed.
      expect(
        flatSlabThicknessDivisor(
            fy: 420, edge: FlatSlabEdge.interior, hasDropPanel: false),
        33,
      );
      expect(
        flatSlabThicknessDivisor(
            fy: 420,
            edge: FlatSlabEdge.exteriorWithoutBeam,
            hasDropPanel: false),
        30,
      );
      expect(
        flatSlabThicknessDivisor(
            fy: 420, edge: FlatSlabEdge.exteriorWithBeam, hasDropPanel: false),
        33,
      );
    });

    test('a drop panel takes the drop-panel block: 36 interior at f_y 420', () {
      expect(
        flatSlabThicknessDivisor(
            fy: 420, edge: FlatSlabEdge.interior, hasDropPanel: true),
        36,
      );
    });

    test('a grade the table does not print is null, never interpolated', () {
      expect(
        flatSlabThicknessDivisor(
            fy: 460, edge: FlatSlabEdge.interior, hasDropPanel: false),
        isNull,
      );
    });
  });

  group('table 6-5, the share of the static moment', () {
    test('an interior panel: 25 % positive and 45 % interior negative on the '
        'column strip, 15 % and 15 % on the middle strip', () {
      final column = flatSlabMomentShare(
        panel: FlatSlabPanel.interior,
        support: FlatSlabSupport.a,
        columnStrip: true,
      );
      expect(column.exteriorNegative, 0);
      expect(column.positive, 25);
      expect(column.interiorNegative, 45);

      final middle = flatSlabMomentShare(
        panel: FlatSlabPanel.interior,
        support: FlatSlabSupport.a,
        columnStrip: false,
      );
      expect(middle.exteriorNegative, 0);
      expect(middle.positive, 15);
      expect(middle.interiorNegative, 15);
    });

    test('an edge panel: 25/30/50 on the column strip, 5/20/20 on the middle',
        () {
      final column = flatSlabMomentShare(
        panel: FlatSlabPanel.edge,
        support: FlatSlabSupport.a,
        columnStrip: true,
      );
      expect(column.exteriorNegative, 25);
      expect(column.positive, 30);
      expect(column.interiorNegative, 50);

      final middle = flatSlabMomentShare(
        panel: FlatSlabPanel.edge,
        support: FlatSlabSupport.a,
        columnStrip: false,
      );
      expect(middle.exteriorNegative, 5);
      expect(middle.positive, 20);
      expect(middle.interiorNegative, 20);
    });

    test('the table\'s two edge types are the caller\'s choice, not the '
        'engine\'s: type b differs on the exterior negative only', () {
      final a = flatSlabMomentShare(
        panel: FlatSlabPanel.edge,
        support: FlatSlabSupport.a,
        columnStrip: true,
      );
      final b = flatSlabMomentShare(
        panel: FlatSlabPanel.edge,
        support: FlatSlabSupport.b,
        columnStrip: true,
      );
      expect(a.exteriorNegative, 25);
      expect(b.exteriorNegative, 20);
      expect(a.positive, b.positive);
      expect(a.interiorNegative, b.interiorNegative);
    });
  });

  group('eq 6-18 and the strip moments it feeds', () {
    final r = flatSlabDesign(panel);

    test('the static moment is W L2/8 [L1 - 2D/3]^2: 299.9489 and 245.3287',
        () {
      expect(r.staticMomentXKnm, closeTo(299.9488889, 1e-6));
      expect(r.staticMomentYKnm, closeTo(245.3286667, 1e-6));
      expect(row(r, 'static-moment').source.reference, contains('6-18'));
    });

    test('the column strip is half the smaller panel dimension, 2500 mm', () {
      expect(r.columnStripWidthMm, closeTo(2500, 1e-9));
    });

    test('the column strip carries 45 % of M0x: 134.977 kNm, 53.991 per metre',
        () {
      final m = r.stripMoments.firstWhere((s) =>
          s.direction == 'X' &&
          s.strip == 'column strip' &&
          s.kind == 'interior negative');
      expect(m.share, 45);
      expect(m.momentKnm, closeTo(0.45 * 299.9488889, 1e-6));
      expect(m.momentKnm, closeTo(134.977, 1e-3));
      expect(m.stripWidthM, closeTo(2.5, 1e-9));
      expect(m.momentPerMetreKnm, closeTo(53.9908, 1e-3));
    });

    test('the middle strip carries 15 %: 44.992 kNm, 17.997 per metre', () {
      final m = r.stripMoments.firstWhere((s) =>
          s.direction == 'X' &&
          s.strip == 'middle strip' &&
          s.kind == 'interior negative');
      expect(m.share, 15);
      expect(m.momentKnm, closeTo(44.9923, 1e-3));
      expect(m.momentPerMetreKnm, closeTo(17.9969, 1e-3));
    });

    test('the shares of one direction add up to the static moment', () {
      // 25 + 45 on the column strip and 15 + 15 on the middle = 100 % of M0x.
      final x = r.stripMoments.where((s) => s.direction == 'X').toList();
      final sum = x.fold<double>(0, (a, s) => a + s.share);
      expect(sum, closeTo(100, 1e-9));
    });

    test('every strip moment carries a bar call, and the call carries its area',
        () {
      expect(r.steel.length, r.stripMoments.length);
      for (final s in r.steel) {
        expect(s.asRequiredMm2, greaterThan(0));
        expect(s.asProvidedMm2, greaterThanOrEqualTo(s.asRequiredMm2 - 1e-9));
      }
    });
  });

  group('the other two checks of 6-2-5-2', () {
    final r = flatSlabDesign(panel);

    test('the minimum thickness is Ln/33 = 139.39 mm on the clear short span',
        () {
      // clear short span = 5000 - 400 = 4600 mm; 4600 / 33 = 139.394 mm.
      expect(row(r, 'minimum-thickness').limit, closeTo(139.393939, 1e-5));
      expect(row(r, 'minimum-thickness').value, closeTo(200, 1e-9));
      expect(row(r, 'minimum-thickness').verdict, CheckVerdict.pass);
      expect(row(r, 'minimum-thickness').noteEn, contains('table 6-3'));
    });

    test('the minimum column is max(L/20, h/15, 200) = 300 mm', () {
      expect(row(r, 'column-dimension').limit, closeTo(300, 1e-9));
      expect(row(r, 'column-dimension').value, closeTo(400, 1e-9));
      expect(row(r, 'column-dimension').verdict, CheckVerdict.pass);
    });

    test('the punching check is the shared engine and it can fail', () {
      final p = row(r, 'punching');
      // 800 kN into a 400 mm column on a 169 mm effective depth: 543.58 kN.
      expect(p.limit, closeTo(543.5769629, 1e-4));
      expect(p.value, closeTo(800, 1e-9));
      expect(p.verdict, CheckVerdict.fail);
    });

    test('a reaction the column can take passes the same check', () {
      const lighter = FlatSlabInput(
        spanXM: 6.0,
        spanYM: 5.0,
        thicknessMm: 200,
        coverMm: 25,
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: 500,
        fcu: 30,
        fy: 420,
        liveLoadKnm2: 3.0,
        deadLoadKnm2: 2.0,
        panelsX: 3,
        panelsY: 3,
        adjacentSpanDiff: 0.05,
        nonAdjacentSpanDiff: 0.10,
        edgeBayM: 5.0,
        interiorBayM: 6.0,
      );
      expect(
        row(flatSlabDesign(lighter), 'punching').verdict,
        CheckVerdict.pass,
      );
    });
  });

  group('the method refuses a panel it does not cover', () {
    test('two rows of panels is outside 6-2-5-6, so no moment is computed',
        () {
      const two = FlatSlabInput(
        spanXM: 6.0,
        spanYM: 5.0,
        thicknessMm: 200,
        coverMm: 25,
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: 800,
        fcu: 30,
        fy: 420,
        liveLoadKnm2: 3.0,
        deadLoadKnm2: 2.0,
        panelsX: 2,
        panelsY: 3,
        adjacentSpanDiff: 0.05,
        nonAdjacentSpanDiff: 0.10,
        edgeBayM: 5.0,
        interiorBayM: 6.0,
      );
      final r = flatSlabDesign(two);
      expect(r.staticMomentXKnm, isNull);
      expect(row(r, 'static-moment').verdict, CheckVerdict.notComputed);
      // The refusal names the condition that failed, rather than a bare dash.
      expect(row(r, 'static-moment').noteEn, contains('three rows'));
    });

    test('an edge bay longer than its interior neighbour is outside the method',
        () {
      const long = FlatSlabInput(
        spanXM: 6.0,
        spanYM: 5.0,
        thicknessMm: 200,
        coverMm: 25,
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: 800,
        fcu: 30,
        fy: 420,
        liveLoadKnm2: 3.0,
        deadLoadKnm2: 2.0,
        panelsX: 3,
        panelsY: 3,
        adjacentSpanDiff: 0.05,
        nonAdjacentSpanDiff: 0.10,
        edgeBayM: 7.0,
        interiorBayM: 6.0,
      );
      final r = flatSlabDesign(long);
      expect(r.staticMomentXKnm, isNull);
      expect(
        row(r, 'condition-2-the-edge-bay-is-not-longer').verdict,
        CheckVerdict.fail,
      );
    });
  });
}
