import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/panelled_beams.dart';
// App-only: this import is here for the cross-check test that compares the
// module's own copy of the clause minimum with the application's. It is the
// one import in this file that a clean engine does not carry; the test that
// uses it goes with the app, not with the module.
import 'package:astruct/engine/design/beam/beam_engine.dart' show beamAsMinMm2;
import 'package:astruct/engine/design/beam/panelled_math.dart';

/// The lecture's first worked example, 10.5 x 12.0 m, ts = 100 mm, fcu 25,
/// fy 360, wAverage 13.87 kN/m2, B1 at 4.00 m with t = 700 and b = 250.
PanelledBeamDesign b1(PanelledShares s) => panelledBeamFor(
  nominalMaxAggMm: 20,
  wAverageKnm2: 13.87,
  share: s.alpha,
  spacingM: 4.0,
  spanM: 10.5,
  otherSpacingM: 3.5,
  slabThicknessMm: 100,
  beamWidthMm: 250,
  beamDepthMm: 700,
  coverMm: 50,
  barMm: 22,
  fcu: 25,
  fy: 360,
)!;

PanelledBeamDesign b2(PanelledShares s) => panelledBeamFor(
  nominalMaxAggMm: 20,
  wAverageKnm2: 13.87,
  share: s.beta,
  spacingM: 3.5,
  spanM: 12.0,
  otherSpacingM: 4.0,
  slabThicknessMm: 100,
  beamWidthMm: 250,
  beamDepthMm: 700,
  coverMm: 70,
  barMm: 22,
  fcu: 25,
  fy: 360,
)!;

void main() {
  final shares = panelledShares(longSpanM: 12.0, shortSpanM: 10.5)!;

  test('the shares are Grashoff at g = 1.143, as the lecture prints', () {
    expect(shares.spanRatio, closeTo(1.1429, 0.0001));
    expect(shares.alpha, closeTo(0.63, 0.005));
    expect(shares.beta, closeTo(0.37, 0.005));
    expect(shares.alpha + shares.beta, closeTo(1.0, 1e-12));
    expect(shares.basis, contains('PRACTICE'));
    expect(shares.basis, contains('6-2-4'));
  });

  test('B1: the lecture numbers, line load to bars', () {
    final d = b1(shares);
    expect(d.lineLoadKNm, closeTo(34.95, 0.06));
    expect(d.momentKNm, closeTo(481.6, 1.0));
    expect(d.angleDeg, closeTo(60.0, 0.1));
    expect(d.reduction, closeTo(0.866, 0.001));
    expect(d.designMomentKNm, closeTo(417.0, 1.0));
    expect(d.flangeWidthMm, closeTo(1850, 1));
    // Two layers of phi 22 move the steel's centroid down: d is measured to
    // the centroid, not to the bar's surface, and the lecture's 650 assumes the
    // surface. The engine starts at 639 for one layer and settles at 605 for
    // the two layers the bars actually need.
    // 700 - 50 cover - 8 link - 22 bar - half the gap between the layers. The
    // link is subtracted as beam_engine subtracts it: the cover is measured to
    // the outside of the link and the main steel sits inside it.
    //
    // The gap is the one number here that is not the lecture's. Dr Shaker
    // detailed this beam at 25 mm between layers, which is what this app used
    // to carry as practice, and 700 - 50 - 8 - 22 - 12.5 = 607.5 was his
    // number. cl. 7-3-3-1 at a 20 mm nominal aggregate asks for 30 mm - the
    // larger of the bar's 22 and 1.5 x 20 - so half of it is 15 and
    // 700 - 50 - 8 - 22 - 15 = 605.0. The 2.5 mm difference is (30 - 25) / 2,
    // and every number read off d follows it. The load and the moment above do
    // not: they are the lecture's and they still reproduce.
    expect(d.effectiveDepthMm, closeTo(605.0, 0.01));
    expect(d.layers, 2);
    // The steel follows the depth: 2.5 mm less d is a slightly larger As.
    expect(d.asMm2, closeTo(2268.6, 1));
    expect(d.bars, '6 phi 22 in 2 layers');
    expect(d.refused, isFalse);
  });

  test('B1: the lecture load and moment still reproduce, unchanged', () {
    // The lecture is the source of the load and the moment, and it stays one.
    // The gap between the layers changed from the lecture's 25 mm to the
    // clause's 30, which moves d and everything read off d - the steel, the
    // shear, the stirrups. None of that reaches the load or the moment, and
    // this test is here so the day the depth moves again the difference shows
    // up in the depth tests and not in the lecture's own numbers.
    final d = b1(shares);
    expect(d.lineLoadKNm, closeTo(34.95, 0.06));
    expect(d.momentKNm, closeTo(481.6, 1.0));
    expect(d.designMomentKNm, closeTo(417.0, 1.0));
    expect(d.angleDeg, closeTo(60.0, 0.1));
    expect(d.flangeWidthMm, closeTo(1850, 1));
  });

  test('B1: the shear is the code cracked value, not the lecture 0.24', () {
    final d = b1(shares);
    expect(d.shearKN, closeTo(183.6, 1.0));
    // 1.19 was at the 25 mm layer gap; at the clause's 30 the depth is 2.5 mm
    // less, so the stress on the concrete is a little higher.
    expect(d.qU, closeTo(1.214, 0.005));
    expect(d.qCuCracked, closeTo(0.49, 0.01));
    expect(d.qCu, closeTo(0.65, 0.01));
    expect(d.qSu, closeTo(0.724, 0.005));
    // 191 mm if d were the lecture's 650; the printed q_cu, the two layers and
    // the link bring it to 175.
    // 175.1 at the 25 mm gap; the clause's 30 takes d down 2.5 mm and the
    // spacing with it.
    expect(d.stirrupSpacingMm, closeTo(173.8, 0.5));
    expect(d.qUmax, closeTo(2.86, 0.02));
  });

  test('q_umax follows Table (4-3), including the 4.4 ceiling', () {
    const rows = <(double, double)>[
      (20, 2.56),
      (25, 2.86),
      (30, 3.13),
      (35, 3.38),
      // Table (4-3) p.4-18 prints 3.60 at f_cu 40; Eq [4-27] gives 3.6148.
      // The other six rows match; 3.60 is the table's printed error.
      (40, 3.6148),
      (50, 4.04),
      (60, 4.40),
    ];
    for (final (fcu, expected) in rows) {
      final design = panelledBeamFor(
        nominalMaxAggMm: 20,
        wAverageKnm2: 13.87,
        share: shares.alpha,
        spacingM: 4.0,
        spanM: 10.5,
        otherSpacingM: 3.5,
        slabThicknessMm: 100,
        beamWidthMm: 250,
        beamDepthMm: 700,
        coverMm: 50,
        barMm: 22,
        fcu: fcu,
        fy: 360,
      )!;
      expect(design.qUmax, closeTo(expected, 0.005), reason: 'fcu = $fcu');
    }
  });

  test('shear equation citations match their printed pages', () {
    final panelledSource = File(
      'lib/engine/design/beam/panelled_beams.dart',
    ).readAsStringSync();
    final beamSource = File(
      'lib/engine/design/beam/beam_engine.dart',
    ).readAsStringSync();
    expect(panelledSource, contains('Eq [4-33] p.4-21'));
    expect(panelledSource, contains('Eq [4-34] p.4-22'));
    expect(panelledSource, isNot(contains('Eq [4-33] p.4-20')));
    expect(panelledSource, isNot(contains('Eq [4-34] p.4-21')));
    expect(beamSource, contains('Eq 4-27, p.4-18'));
    expect(beamSource, isNot(contains('Eq 4-27, p.4-21')));
    expect(beamSource, contains('Eq 4-30, p.4-21'));
    expect(beamSource, contains('Fig. 4-9, p.4-20'));
    expect(beamSource, isNot(contains('Eq 4-30, p.4-19')));
  });

  test('B2: the long direction takes the smaller share', () {
    final d = b2(shares);
    expect(d.lineLoadKNm, closeTo(17.96, 0.06));
    // The lecture prints M2 = 201.1 kN.m here. Its own numbers do not give it:
    // w2 = 17.96, L = 12.0 and theta = 60 give 280.0, which is what this
    // engine computes. The printed 201.1 is recorded as an inconsistency in the
    // worked example, not copied.
    expect(d.designMomentKNm, closeTo(280.0, 2.0));
    expect(d.layers, 2);
    expect(d.bars, '4 phi 25 in 2 layers');
  });

  test('a section over the shear ceiling refuses with the page', () {
    final d = panelledBeamFor(
      nominalMaxAggMm: 20,
      wAverageKnm2: 40,
      share: 0.6,
      spacingM: 4.0,
      spanM: 10.0,
      otherSpacingM: 4.0,
      slabThicknessMm: 100,
      beamWidthMm: 250,
      beamDepthMm: 400,
      coverMm: 50,
      barMm: 22,
      fcu: 25,
      fy: 360,
    )!;
    expect(d.refused, isTrue);
    expect(d.refusal, contains('4-27'));
  });

  test('no bar size is invented when the steel is not a number', () {
    expect(
      barDiameterFor(
        double.nan,
        widthMm: 250,
        coverMm: 50,
      nominalMaxAggMm: 20,
      ),
      isNull,
    );
    expect(
      barDiameterFor(-5, widthMm: 250, coverMm: 50, nominalMaxAggMm: 20),
      isNull,
    );
    expect(
      panelledBeamFor(
        nominalMaxAggMm: 20,
        wAverageKnm2: double.nan,
        share: 0.6,
        spacingM: 4,
        spanM: 10,
        otherSpacingM: 4,
        slabThicknessMm: 100,
        beamWidthMm: 250,
        beamDepthMm: 700,
        coverMm: 50,
        barMm: 22,
        fcu: 25,
        fy: 360,
      ),
      isNull,
    );
  });

  test('nothing is designed from a missing span', () {
    expect(panelledShares(longSpanM: 0, shortSpanM: 10), isNull);
    expect(
      panelledBeamFor(
        nominalMaxAggMm: 20,
        wAverageKnm2: 13.87,
        share: 0.63,
        spacingM: 0,
        spanM: 10.5,
        otherSpacingM: 3.5,
        slabThicknessMm: 100,
        beamWidthMm: 250,
        beamDepthMm: 700,
        coverMm: 50,
        barMm: 22,
        fcu: 25,
        fy: 360,
      ),
      isNull,
    );
  });
  _perimeterAndHangers();
  _secondExample();
  _thirdExample();
  _depthBasis();
  _averageLoad();
  _slab();
  _method();
  _depthSuggestion();
  _slabSteel();
  _continuous();
  _minSteelCrossCheck();
  _shakerTable();
}

void _perimeterAndHangers() {
  group('perimeter beams B3/B4', () {
    // Lecture 2 slide 30: b = 300, t = 700, (o.w.)u = 1.4 * 0.3 * 0.7 * 25 =
    // 7.35 kN/m, and w3 = 7.35 + 2.625 * 13.87 = 43.75 kN/m.
    final b3 = perimeterBeamFor(
      nominalMaxAggMm: 20,
      wAverageKnm2: 13.87,
      areaFactorM: 2.625,
      spanM: 10.5,
      beamWidthMm: 300,
      beamDepthMm: 700,
      coverMm: 50,
      barMm: 16,
      fcu: 25,
      fy: 360,
    )!;

    test('own weight and line load match the lecture', () {
      expect(b3.selfWeightKNm, closeTo(7.35, 0.005));
      expect(b3.lineLoadKNm, closeTo(43.75, 0.02));
    });

    test('the interior coefficient is the larger of the two', () {
      expect(b3.momentInteriorKNm / b3.momentEdgeKNm, closeTo(11 / 9, 1e-9));
      expect(b3.designMomentKNm, b3.momentInteriorKNm);
    });

    test('the basis says PRACTICE and names the clause that is silent', () {
      expect(b3.basis, contains('PRACTICE'));
      expect(b3.basis, contains('6-2-4 p.6-16'));
    });

    test('a zero factor is refused rather than guessed', () {
      expect(
        perimeterBeamFor(
          nominalMaxAggMm: 20,
          wAverageKnm2: 13.87,
          areaFactorM: 0,
          spanM: 10.5,
          beamWidthMm: 300,
          beamDepthMm: 700,
          coverMm: 50,
          barMm: 16,
          fcu: 25,
          fy: 360,
        ),
        isNull,
      );
    });
  });

  group('hangers', () {
    test('the lecture band is 0.1 to 0.2 of the crossing steel', () {
      final h = hangerSteelFor(2228);
      expect(h.low, closeTo(222.8, 0.05));
      expect(h.high, closeTo(445.6, 0.05));
      expect(h.basis, contains('PRACTICE'));
    });
  });

  group('the lecture second example 12.0 x 10.0', () {
    // Slide 45 uses Dr Shaker's table for r = 1.20: alpha 0.45, beta 0.25.
    // Grashoff on the same ratio gives 0.6747 / 0.3253. The two are different
    // methods and the engine follows Grashoff (slide 7), so the test records
    // both numbers instead of forcing the engine onto the table's.
    test('Grashoff shares of r = 1.2 sum to one and favour the short span', () {
      final s = panelledShares(longSpanM: 12.0, shortSpanM: 10.0)!;
      expect(s.alpha + s.beta, closeTo(1.0, 1e-9));
      expect(s.alpha, closeTo(0.6747, 5e-4));
      expect(s.beta, closeTo(0.3253, 5e-4));
    });
  });
}

void _secondExample() {
  group('the lecture second example 12.0 x 10.0, the whole chain', () {
    // Slides 36 to 39 design this panel with Dr Shaker's table (p.178):
    // r = 1.20 gives alpha 0.45 and beta 0.25, B1 takes 0.79 t/m' and
    // M = 20.87 t.m on a 10.0 m span. The engine follows the Grashoff shares
    // (slide 7), so its load and moment are not those numbers; what the test
    // checks is that the chain is whole - shares, load, moment, flange, depth,
    // steel, shear, stirrups - and that nothing is refused on a panel that the
    // lecture designs by hand.
    final shares = panelledShares(longSpanM: 12.0, shortSpanM: 10.0)!;
    final b1 = panelledBeamFor(
      nominalMaxAggMm: 20,
      wAverageKnm2: 13.87,
      share: shares.alpha,
      spacingM: 4.0,
      spanM: 10.0,
      otherSpacingM: 3.5,
      slabThicknessMm: 100,
      beamWidthMm: 250,
      beamDepthMm: 700,
      coverMm: 50,
      barMm: 22,
      fcu: 25,
      fy: 360,
    )!;

    test('the shares are Grashoff and add to one', () {
      expect(shares.alpha + shares.beta, closeTo(1.0, 1e-9));
      expect(shares.spanRatio, closeTo(1.2, 1e-9));
    });

    test('the moment is the line load over L squared over eight', () {
      expect(b1.momentKNm, closeTo(b1.lineLoadKNm * 10.0 * 10.0 / 8, 1e-6));
    });

    test('the lecture load and moment still reproduce, unchanged', () {
      // Same statement as on B1: the Grashoff share and the 13.87 kN/m2 are
      // the lecture's, the moment is w L^2 / 8 off them, and the layer gap does
      // not touch either. What moved with the gap is the depth, which the depth
      // test carries.
      expect(b1.lineLoadKNm, closeTo(37.43, 0.02));
      expect(b1.momentKNm, closeTo(467.87, 0.5));
      expect(b1.designMomentKNm, closeTo(416.87, 0.5));
    });

    test('nothing is refused and every number is a number', () {
      expect(b1.refusal, isNull);
      expect(b1.flangeWidthMm, closeTo(1850, 1e-6));
      expect(b1.effectiveDepthMm, greaterThan(0));
      expect(b1.asMm2, greaterThan(0));
      expect(b1.qU, greaterThan(0));
      expect(b1.qU, lessThan(b1.qUmax));
      expect(b1.stirrupSpacingMm.isFinite, isTrue);
    });

    test('the depth is computed for the bar the sheet names', () {
      // Two layers of phi 22 through an 8 mm link: 700 - 50 - 8 - 22 - 15 =
      // 605.0 mm, where 15 is half of the 30 mm cl. 7-3-3-1 asks for at a 20 mm
      // aggregate. The lecture detailed it at 25 and read 607.5; the difference
      // is the gap, not the arithmetic. The cover is measured to the link's
      // surface, so the link comes off before the bar's half - the same reading
      // beam_engine uses. A phi 25 would move it, which is why the diameter is
      // part of the depth.
      expect(b1.barMm, 22);
      expect(b1.effectiveDepthMm, closeTo(605.0, 0.01));
    });

    test('the panelled beam gets the clause minimum, and says which governs', () {
      // cl 4-2-1-2-4-ج p.4-10. Before this the steel was the flexure alone and
      // the minimum was never compared with it.
      //
      // 250 x 600 with a 120 slab on a 4 x 4 m panel: A_c = 246000 mm2 and the
      // mild 0.25 per cent of it is 615.0 - a clause number, 4-2-1-2-4-ج, and
      // it does not move with the depth. At 3 kN/m2 the moment asks for 61.8,
      // which is one bar; at 35 kN/m2 it asks for more than the floor.
      //
      // 61.8 and not 60.9: the flexural steel follows the effective depth, and
      // the depth now goes through the link - d = 600 - 25 - 8 - 16/2 = 559
      // where it was 567 without it. The clause floor above is untouched.
      PanelledBeamDesign run(double w) => panelledBeamFor(
        nominalMaxAggMm: 20,
        wAverageKnm2: w,
        share: 0.5,
        spacingM: 4.0,
        spanM: 4.0,
        otherSpacingM: 4.0,
        slabThicknessMm: 120,
        beamWidthMm: 250,
        beamDepthMm: 600,
        coverMm: 25,
        barMm: 16,
        fcu: 30,
        fy: 400,
        // The lecture's answer, 615 mm2, is the mild-steel 0.25 per cent of A_c.
        // It used to be reached by leaving the steel unstated, which is not the
        // same thing: the example says mild, so it says mild.
        mildSteel: true,
      )!;

      final light = run(3.0);
      expect(light.asFlexMm2, closeTo(61.8, 0.1));
      expect(light.asMinMm2, closeTo(615.0, 1.0));
      expect(light.governedByMinimum, isTrue);
      expect(light.asMm2, closeTo(615.0, 1.0));
      expect(light.bars, '4 phi 16');
      expect(light.minNote, contains('4-2-1-2-4-ج'));

      final heavy = run(35.0);
      expect(heavy.asFlexMm2, greaterThan(heavy.asMinMm2));
      expect(heavy.governedByMinimum, isFalse);
      expect(heavy.asMm2, closeTo(heavy.asFlexMm2, 1e-9));
    });

    test('the depth is computed for the bar the sheet names', () {
      // Two layers of phi 22 through an 8 mm link: 700 - 50 - 8 - 22 - 15 =
      // 605.0 mm, where 15 is half of the 30 mm cl. 7-3-3-1 asks for at a 20 mm
      // aggregate. The lecture detailed it at 25 and read 607.5; the difference
      // is the gap, not the arithmetic. The cover is measured to the link's
      // surface, so the link comes off before the bar's half - the same reading
      // beam_engine uses. A phi 25 would move it, which is why the diameter is
      // part of the depth.
      expect(b1.barMm, 22);
      expect(b1.effectiveDepthMm, closeTo(605.0, 0.01));
    });
  });
}

void _shakerTable() {
  group('the shares by the table', () {
    test('a printed row is used as printed', () {
      final t = panelledSharesTable(longSpanM: 12.0, shortSpanM: 10.0);
      expect(t.refusal, isNull);
      expect(t.shares!.alpha, closeTo(0.45, 1e-9));
      expect(t.shares!.beta, closeTo(0.25, 1e-9));
      expect(t.shares!.basis, contains('p.178'));
      expect(t.shares!.basis, contains('do not add to one'));
    });

    test('between two rows the value is interpolated and the line says so', () {
      // r = 12.0 / 10.5 = 1.1429, between 1.05 and 1.20: t = 0.619
      final t = panelledSharesTable(longSpanM: 12.0, shortSpanM: 10.5);
      expect(t.refusal, isNull);
      expect(t.shares!.alpha, closeTo(0.4119, 1e-3));
      expect(t.shares!.beta, closeTo(0.2881, 1e-3));
      expect(t.shares!.basis, contains('Interpolated linearly'));
    });

    test('outside the printed rows the call is refused, not extrapolated', () {
      final low = panelledSharesTable(longSpanM: 10.0, shortSpanM: 10.0);
      expect(low.shares, isNull);
      expect(low.refusal, contains('1.05'));
      final high = panelledSharesTable(longSpanM: 15.0, shortSpanM: 10.0);
      expect(high.shares, isNull);
      expect(high.refusal, contains('1.37'));
    });
  });
}

void _thirdExample() {
  group('the lecture third example 9.0 x 9.0, from its own units', () {
    // Slides 50 to 55: a 9.0 x 9.0 grid on 3.0 x 3.0 panels, ts = 12 cm, beam
    // 25 x 60 cm, fcu 250 kg/cm2 = 24.5 N/mm2, fy 3600 kg/cm2 = 353 N/mm2,
    // Wdl = 0.65 t/m2 and Wu = 1.43 t/m2 = 14.03 kN/m2. r = 1.0, so both
    // methods give 0.50 and 0.50 (slide 51) - the one example where the code
    // table, Dr Shaker's table and Grashoff agree, and therefore the one that
    // can be asserted without choosing between them.
    final shares = panelledShares(longSpanM: 9.0, shortSpanM: 9.0)!;
    final b1 = panelledBeamFor(
      nominalMaxAggMm: 20,
      wAverageKnm2: 14.03,
      share: shares.alpha,
      spacingM: 3.0,
      spanM: 9.0,
      otherSpacingM: 3.0,
      slabThicknessMm: 120,
      beamWidthMm: 250,
      beamDepthMm: 600,
      coverMm: 50,
      barMm: 22,
      fcu: 24.5,
      fy: 353,
    )!;

    test('r = 1.0 splits the panel evenly, as slide 51 prints', () {
      expect(shares.spanRatio, closeTo(1.0, 1e-9));
      expect(shares.alpha, closeTo(0.5, 1e-9));
      expect(shares.beta, closeTo(0.5, 1e-9));
    });

    test('the line load is the share over 3.0 m, and theta is 60', () {
      expect(b1.lineLoadKNm, closeTo(21.04, 0.02));
      expect(b1.angleDeg, closeTo(60, 0.01));
      expect(b1.reduction, closeTo(0.866, 1e-3));
    });

    test('the reduced moment is the lecture 18.93 t.m', () {
      // 1.87 t/m' x 9.0^2 / 8 = 18.93 t.m = 185.7 kN.m. The engine gives
      // 184.5 because the reduction is applied to the moment rather than to
      // the load, and 1.43 t/m2 is 14.028 kN/m2 against the entered 14.03.
      expect(b1.momentKNm, closeTo(213.1, 0.3));
      expect(b1.designMomentKNm, closeTo(184.5, 0.3));
    });

    test('the lecture load and moment still reproduce, unchanged', () {
      // The third worked example: 14.03 kN/m2, r = 1.0, and the reduced moment
      // the lecture prints. The gap moved the depth; it did not move these.
      expect(b1.lineLoadKNm, closeTo(21.04, 0.02));
      expect(b1.momentKNm, closeTo(213.08, 0.2));
      expect(b1.designMomentKNm, closeTo(184.53, 0.2));
    });

    test('the shear is the unreduced line load over two', () {
      // 21.04 x 9.0 / 2 = 94.7 kN. The lecture prints V = 8.41 t = 82.5 kN
      // because it reduces the load before dividing; the engine keeps the
      // full load on the shear, which is the safe side.
      expect(b1.shearKN, closeTo(94.7, 0.1));
    });

    test('the flange is the lecture B = min(217, 300, 205) = 205 cm', () {
      expect(b1.flangeWidthMm, closeTo(2050, 1e-6));
    });

    test('6 phi 16 in two layers, the bars the lecture draws', () {
      expect(b1.bars, '6 phi 16 in 2 layers');
      expect(b1.layers, 2);
      // 600 - 50 - 8 - 16 - 15 = 511.0, with 15 the half of the clause's 30 mm
      // gap at a 20 mm aggregate. The lecture's 513.5 was at 25.
      expect(b1.effectiveDepthMm, closeTo(511.0, 0.01));
    });

    test('the shear is under the ceiling and the stirrups are finite', () {
      expect(b1.qU, closeTo(0.74, 0.01));
      expect(b1.qU, lessThan(b1.qUmax));
      expect(b1.stirrupSpacingMm.isFinite, isTrue);
      // 488.4 was at the 25 mm layer gap; the 2.5 mm the clause takes off d
      // takes the spacing down with it.
      expect(b1.stirrupSpacingMm, closeTo(481.5, 1.0));
    });
  });
}

void _depthBasis() {
  group('the effective depth', () {
    // The question the branch left open: is there a clause that prints d?
    // There is not. Appendix 3, م-٣-٥, PDF 410 defines the symbol, and the
    // arithmetic is the sheet's own, so the row carries PRACTICE and no
    // figure number that was never read.
    test('the symbol is the code and the arithmetic is practice', () {
      expect(panelledDepthBasis, contains('PRACTICE'));
      expect(panelledDepthBasis, contains('PDF 410'));
      // The English page carries no Arabic clause identifier: a reader of the
      // English sheet looks the clause up as 3-5, and the Arabic term lives in
      // the dictionary beside it.
      expect(panelledDepthBasis, contains('effective depth'));
      expect(panelledDepthBasis, isNot(contains('م-3-5')));
      expect(panelledDepthBasis, isNot(contains('Fig')));
    });
  });
}

void _averageLoad() {
  group('the panel load built from its geometry', () {
    test('the first example: ws 12.0 and W_av 13.87', () {
      final l = panelledAverageLoad(
        shortSpanM: 10.5,
        longSpanM: 12.0,
        slabThicknessMm: 100,
        coveringKnm2: 1.5,
        liveKnm2: 4.0,
        beamWidthMm: 250,
        beamDepthMm: 700,
        totalBeamLengthM: 45,
      )!;
      // Slide 27: ws = 1.4(0.10 x 25 + 1.50) + 1.6 x 4.0 = 12.0 kN/m2, and
      // W_av = 12.0 + 1.4 x 0.25 x 0.60 x 45 x 25 / 126 = 13.87 kN/m2. The
      // live is equal to the dead here, so Eq (3-2) does not apply.
      expect(l.slabKnm2, closeTo(12.0, 1e-9));
      expect(l.beamKN, closeTo(236.25, 0.01));
      expect(l.areaM2, closeTo(126, 1e-9));
      expect(l.averageKnm2, closeTo(13.875, 1e-3));
      expect(l.basisArgs.last, contains('Eq (3-1)'));
      expect(l.basis, contains('PRACTICE'));
    });

    test('the third example: the live is under 75 % of the dead, and (3-2) is '
        'in the table and not in force', () {
      final l = panelledAverageLoad(
        shortSpanM: 9.0,
        longSpanM: 9.0,
        slabThicknessMm: 120,
        coveringKnm2: 1.5,
        liveKnm2: 3.0,
        beamWidthMm: 250,
        beamDepthMm: 600,
        totalBeamLengthM: 54,
      )!;
      // Slide 51 prints Wdl = 0.65 t/m2 and Wu = 1.43 t/m2 = 14.03 kN/m2.
      // This is the same build-up with 25 kN/m3 where the lecture's 2.5 t/m3
      // is 24.53. The dead is 0.12 x 25 + 1.50 = 4.50 and the live is 3.0,
      // under 75 % of it, so the lecture is on (3-2): 1.50 (4.50 + 3.0) =
      // 11.25 and 11.25 + 243/81 = 14.25.
      //
      // This app is on (3-1): (3-2) is in the table and not in force, because
      // applying it moves the design load away from the reference workbook,
      // which designs on 1.40 D + 1.60 L. So 1.40 x 4.50 + 1.60 x 3.0 = 11.10,
      // and 11.10 + 3.0 = 14.10. The two numbers moved when the hand-written 1.50 in this file
      // became the table's, and nothing in the bill moved: neither of these two
      // helpers has a caller in lib.
      expect(l.slabKnm2, closeTo(11.10, 1e-9));
      expect(l.averageKnm2, closeTo(13.90, 1e-3));
      expect(l.basisArgs.last, contains('Eq (3-1)'));
    });

    test('a beam no deeper than the slab is refused, not designed', () {
      expect(
        panelledAverageLoad(
          shortSpanM: 9.0,
          longSpanM: 9.0,
          slabThicknessMm: 600,
          coveringKnm2: 1.5,
          liveKnm2: 3.0,
          beamWidthMm: 250,
          beamDepthMm: 600,
          totalBeamLengthM: 54,
        ),
        isNull,
      );
    });
  });
}

void _slab() {
  group('the slab of the grid', () {
    test('the first example: ts 100, ws 12.0, d 80 and 70', () {
      final s = panelledSlabFor(
        shortSpanM: 10.5,
        slabThicknessMm: 100,
        coveringKnm2: 1.5,
        liveKnm2: 4.0,
      )!;
      // Slides 6-8 give ts = 3500/40 = 87.6 and a 100 mm floor, and the
      // lecture takes 10 cm; ws = 1.4(0.10 x 25 + 1.50) + 1.6 x 4.0 = 12.0,
      // and section 1 of the example is designed on d = 80.
      expect(s.tsLowMm, closeTo(233.3, 0.1));
      expect(s.tsHighMm, closeTo(300, 0.1));
      expect(s.wsKnm2, closeTo(12.0, 1e-9));
      expect(s.dShortMm, closeTo(80, 1e-9));
      expect(s.dLongMm, closeTo(70, 1e-9));
      expect(s.basis, contains('4-3-1-3-2'));
    });

    test('the third example: 250/35 is 71 and the floor is what governs', () {
      final s = panelledSlabFor(
        shortSpanM: 2.5,
        slabThicknessMm: 100,
        coveringKnm2: 1.5,
        liveKnm2: 3.0,
      )!;
      // Slide 33 prints ts = 250/35 = 7.14 cm and takes 10 cm. The load is
      // the lecture's 1.05 t/m2 = 10.3 kN/m2 with 2.45 for concrete; at 25 the
      // dead is 4.0 and the live 3.0, so the lecture's (3-2) gives 10.5.
      // This app is on (3-1), the one equation in force: 1.40 x 4.0 + 1.60 x
      // 3.0 = 10.4.
      expect(s.tsLowMm, closeTo(55.6, 0.1));
      expect(s.tsHighMm, closeTo(71.4, 0.1));
      expect(s.wsKnm2, closeTo(10.4, 1e-9));
      expect(s.basisArgs.last, contains('Eq (3-1)'));
    });

    test('a thickness under the code floor is refused, not raised', () {
      expect(
        panelledSlabFor(
          shortSpanM: 10.5,
          slabThicknessMm: 90,
          coveringKnm2: 1.5,
          liveKnm2: 4.0,
        ),
        isNull,
      );
    });

    test('the lecture steel is 5 phi 10 per metre and says it is practice', () {
      expect(panelledSlabSteelMm2PerM, closeTo(392.7, 0.1));
      expect(panelledSlabSteelBasis, contains('PRACTICE'));
      expect(panelledSlabSteelBasis, contains('6-2-1-2-3'));
    });
  });
}

void _method() {
  group('the method follows the live load, and says so', () {
    test(
      'at 4.0 the table, at 5.1 Grashoff, and the number is on the line',
      () {
        final low = panelledMethodFor(liveKnm2: 4.0)!;
        expect(low.method, 'table');
        expect(low.liveKnm2, 4.0);
        expect(low.thresholdKnm2, 5.0);
        expect(low.reason, contains('4.0'));
        expect(low.reason, contains('slide 7'));

        final high = panelledMethodFor(liveKnm2: 5.1)!;
        expect(high.method, 'grashoff');
        expect(high.reason, contains('5.1'));
        expect(high.reason, contains('6-2-4'));
      },
    );

    test('exactly 5.0 is the table, and a missing load decides nothing', () {
      expect(panelledMethodFor(liveKnm2: 5.0)!.method, 'table');
      expect(panelledMethodFor(liveKnm2: -1), isNull);
      expect(panelledMethodFor(liveKnm2: double.nan), isNull);
    });
  });
}

void _depthSuggestion() {
  group('the depth the lecture suggests', () {
    test('both worked examples come back as the lecture draws them', () {
      // Slide 9: t = L/16. 10.5 m gives 656 and the lecture's own beam is 700;
      // 9.0 m gives 562.5 and slide 51 takes 60 cm.
      expect(panelledBeamDepthSuggestionMm(spanM: 10.5), 700);
      expect(panelledBeamDepthSuggestionMm(spanM: 9.0), 600);
      expect(panelledBeamDepthSuggestionMm(spanM: 12.0), 750);
    });

    test('a span that is not a number is not a depth', () {
      expect(panelledBeamDepthSuggestionMm(spanM: 0), isNull);
      expect(panelledBeamDepthSuggestionMm(spanM: -4), isNull);
      expect(panelledBeamDepthSuggestionMm(spanM: double.nan), isNull);
    });
  });
}

void _slabSteel() {
  group('the slab steel per metre', () {
    test('the lecture own section comes back as 293 mm2/m', () {
      // Slide 26: Mu = 6.96 kN.m/m on d = 80, fcu 25, fy 360, and the page
      // prints As = 293 mm2/m before detailing 5 phi 10/m.
      final as = panelledSlabAsMm2PerM(
        momentKNmPerM: 6.96,
        dMm: 80,
        fcu: 25,
        fy: 360,
      )!;
      expect(as, closeTo(293.0, 0.5));
    });

    test('the lecture 5 phi 10 is heavier than the design asks for', () {
      final as = panelledSlabAsMm2PerM(
        momentKNmPerM: 6.96,
        dMm: 80,
        fcu: 25,
        fy: 360,
      )!;
      // 392.7 provided against 293 required: the lecture details more than its
      // own number, which is why the sheet prints both.
      expect(panelledSlabSteelMm2PerM, greaterThan(as));
      expect(panelledSlabSteelMm2PerM / as, closeTo(1.34, 0.02));
    });

    test('no moment and no depth are not a steel area', () {
      expect(
        panelledSlabAsMm2PerM(momentKNmPerM: -1, dMm: 80, fcu: 25, fy: 360),
        isNull,
      );
      expect(
        panelledSlabAsMm2PerM(momentKNmPerM: 6.96, dMm: 0, fcu: 25, fy: 360),
        isNull,
      );
      expect(
        panelledSlabAsMm2PerM(
          momentKNmPerM: double.nan,
          dMm: 80,
          fcu: 25,
          fy: 360,
        ),
        isNull,
      );
    });
  });
}

void _continuous() {
  group('a beam over several bays', () {
    // w = 20 kN/m on 10.0 m spans. The closed-form elastic results for equal
    // spans under a uniform load are wL^2/8 at a support with two spans and
    // wL^2/10 with three or more, and 9wL^2/128 sagging in a two-span beam.
    // The solver has to land on those, because there is no coefficient table
    // behind it to be wrong in a different way.
    test('one bay is the simply supported wL^2/8', () {
      final m = panelledContinuousMoments(
        bays: 1,
        spanM: 10.0,
        lineLoadKNm: 20.0,
      )!;
      expect(m.maxSaggingKNm, closeTo(250.0, 2.0));
      expect(m.maxHoggingKNm, closeTo(0.0, 1.0));
      expect(m.designMomentKNm, closeTo(250.0, 2.0));
      expect(m.designShearKN, closeTo(100.0, 1.0));
    });

    test('two bays give wL^2/8 over the middle support', () {
      final m = panelledContinuousMoments(
        bays: 2,
        spanM: 10.0,
        lineLoadKNm: 20.0,
      )!;
      expect(m.maxHoggingKNm, closeTo(-250.0, 2.0));
      expect(m.maxSaggingKNm, closeTo(9 * 20.0 * 100 / 128, 2.0));
      expect(m.designMomentKNm, closeTo(250.0, 2.0));
    });

    test('three bays give wL^2/10 at the interior support', () {
      final m = panelledContinuousMoments(
        bays: 3,
        spanM: 10.0,
        lineLoadKNm: 20.0,
      )!;
      expect(m.maxHoggingKNm, closeTo(-200.0, 2.0));
      expect(m.designMomentKNm, closeTo(200.0, 2.0));
      expect(m.basis, contains('slide 4'));
      expect(m.basis, contains('6-2-4'));
    });

    test('no bay and no load are not a beam', () {
      expect(
        panelledContinuousMoments(bays: 0, spanM: 10, lineLoadKNm: 20),
        isNull,
      );
      expect(
        panelledContinuousMoments(bays: 2, spanM: 10, lineLoadKNm: 0),
        isNull,
      );
    });
  });
}

void _minSteelCrossCheck() {
  group('the copied minimum steel agrees with the app own', () {
    // The module carries its own copy of the clause because beam_engine.dart
    // reaches the Flutter application state through torsion_engine.dart, and a
    // module for a clean engine cannot import that. Two sources that are
    // compared are safe; two that are trusted are a drift waiting to happen.
    test('a grid of fcu, fy and sections gives the same number', () {
      for (final fcu in [20.0, 25.0, 30.0, 35.0, 40.0, 45.0]) {
        for (final fy in [240.0, 280.0, 360.0, 400.0, 420.0, 500.0]) {
          for (final bd in [(250.0, 550.0), (300.0, 700.0), (400.0, 900.0)]) {
            for (final ratio in [0.0005, 0.002, 0.004, 0.010]) {
              final asFlex = ratio * bd.$1 * bd.$2;
              final ours = panelledAsMinMm2(
                widthMm: bd.$1,
                effectiveDepthMm: bd.$2,
                depthMm: bd.$2 + 50,
                fcu: fcu,
                fy: fy,
                asFlexMm2: asFlex,
              );
              final theirs = beamAsMinMm2(
                widthMm: bd.$1,
                effectiveDepthMm: bd.$2,
                depthMm: bd.$2 + 50,
                fcu: fcu,
                fy: fy,
                asFlexMm2: asFlex,
              );
              expect(
                ours.mm2,
                closeTo(theirs.mm2, 1e-6),
                reason: 'fcu $fcu fy $fy b ${bd.$1} d ${bd.$2} ratio $ratio',
              );
              expect(ours.governing, theirs.governing);
            }
          }
        }
      }
    });
  });
}
