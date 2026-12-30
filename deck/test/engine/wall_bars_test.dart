// A wall's steel as bars, held to the clause numbers it is chosen under.
//
// The engine used to stop at the area: "As >= 2400 mm2", "300 mm2 per metre",
// and nothing that says which bar provides it. 0.30 % of a 200 mm wall is six
// 12 mm bars a metre or nine 10 mm ones - one percentage, two different walls on
// site - so the row that stopped at the percentage left the reader to do the
// division the app was asked to do.
//
// Every expected number below is arithmetic on the printed limits:
//
//   vertical, non-seismic   6-5-2-2-1 p.6-61   bar >= 10 mm, spacing <= 250 mm
//   vertical, seismic       6-8-3-3-1-ب p.6-91 bar >= 10 mm, spacing <= 200 mm
//   horizontal              6-5-2-2   p.6-62   bar >= 8 mm and >= 0.25 db,
//                                              spacing <= 200 mm
//   horizontal, seismic     6-8-3-3-2-ب p.6-91 bar >= 10 mm, spacing <= 200 mm
//
// and on the two arithmetic identities the choice rests on: one bar's area is
// pi d^2 / 4, and what a bar at a spacing carries per metre is 1000 A / s.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/wall_bars.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_engine.dart' as guide;
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

/// phi 10, phi 12, phi 8: the areas the assertions below are built from.
const _a10 = 78.53981633974483;
const _a12 = 113.09733552923255;
const _a8 = 50.26548245743669;

void main() {
  group('the diameter and the spacing come from the area', () {
    test('a small area is carried at the widest spacing the clause allows', () {
      // 200 mm2/m over both faces is 100 a face. phi 10 would sit at
      // 1000 x 78.54 / 100 = 785 mm, and the clause caps it at 250: the bar is
      // the smallest the vertical floor allows and the spacing is the ceiling.
      final c = chooseWallDistributedBars(
        face: WallSteelFace.vertical,
        requiredTotalMm2PerM: 200,
        maxSpacingMm: 250,
        maxSpacingClause: '6-5-2-2-1 p.6-61',
        minBarMm: 10,
        areaBasis: 'As,min',
      );
      expect(c.placed, isTrue);
      expect(c.diameterMm, 10);
      expect(c.spacingMm, 250);
      expect(c.maxSpacingMm, 250);
      expect(c.call, 'T10@250');
      // 1000 x 78.5398 / 250 = 314.16 mm2/m a face, and both faces 628.32.
      expect(c.providedPerFaceMm2PerM, closeTo(1000 * _a10 / 250, 1e-9));
      expect(c.providedTotalMm2PerM, closeTo(2 * 1000 * _a10 / 250, 1e-9));
      expect(c.satisfiesDesign, isTrue);
    });

    test('a middling area keeps the smallest bar and tightens its spacing', () {
      // 900 mm2/m is 450 a face. phi 10 at 1000 x 78.54 / 450 = 174.5 mm rounds
      // down to the 25 mm grid at 150, which carries 523.60.
      final c = chooseWallDistributedBars(
        face: WallSteelFace.vertical,
        requiredTotalMm2PerM: 900,
        maxSpacingMm: 250,
        maxSpacingClause: '6-5-2-2-1 p.6-61',
        minBarMm: 10,
        areaBasis: 'As,min',
      );
      expect(c.diameterMm, 10);
      expect(c.spacingMm, 150);
      expect(c.providedPerFaceMm2PerM, closeTo(1000 * _a10 / 150, 1e-9));
      expect(c.satisfiesDesign, isTrue);
      // The spacing is inside the ceiling, not on it.
      expect(c.spacingMm, lessThan(c.maxSpacingMm));
    });

    test('a large area is driven to the tightest spacing and the next bar', () {
      // 3600 mm2/m is 1800 a face. phi 10 cannot: 1000 x 78.54 / 1800 = 43.6 mm
      // is under the 50 mm floor, so the diameter goes up. phi 12 at
      // 1000 x 113.10 / 1800 = 62.8 rounds down to 50, which carries 2261.95.
      final c = chooseWallDistributedBars(
        face: WallSteelFace.vertical,
        requiredTotalMm2PerM: 3600,
        maxSpacingMm: 250,
        maxSpacingClause: '6-5-2-2-1 p.6-61',
        minBarMm: 10,
        areaBasis: 'As,min',
      );
      expect(c.diameterMm, 12);
      expect(c.spacingMm, 50);
      expect(c.providedPerFaceMm2PerM, closeTo(1000 * _a12 / 50, 1e-9));
      expect(c.satisfiesDesign, isTrue);
    });

    test('an area no bar of the schedule carries is refused with its numbers', () {
      // 40000 mm2/m is 20000 a face. The most any bar gives at 50 mm is phi 32:
      // 1000 x 804.25 / 50 = 16084.95, and that is the number the refusal
      // carries instead of printing the largest bar as if it were a design.
      final c = chooseWallDistributedBars(
        face: WallSteelFace.vertical,
        requiredTotalMm2PerM: 40000,
        maxSpacingMm: 250,
        maxSpacingClause: '6-5-2-2-1 p.6-61',
        minBarMm: 10,
        areaBasis: 'As,min',
      );
      expect(c.placed, isFalse);
      expect(c.call, '');
      expect(c.satisfiesDesign, isFalse);
      expect(c.maxProvidedPerFaceMm2PerM, closeTo(1000 * 804.24772 / 50, 1e-3));
      expect(c.shortfallPerFaceMm2PerM, closeTo(20000 - 1000 * 804.24772 / 50, 1e-3));
      expect(c.note, startsWith('FAIL'));
    });

    test('the same area takes 200 mm spacing on a seismic wall', () {
      // 600 mm2/m is 300 a face, so phi 10 wants 261.8 mm. The 6-5 ceiling lets
      // it sit at 250; the seismic ceiling of 6-8-3-3-1-ب is 200, which carries
      // 392.70 a face.
      final loose = chooseWallDistributedBars(
        face: WallSteelFace.vertical,
        requiredTotalMm2PerM: 600,
        maxSpacingMm: 250,
        maxSpacingClause: '6-5-2-2-1 p.6-61',
        minBarMm: 10,
        areaBasis: 'As,min',
      );
      final tight = chooseWallDistributedBars(
        face: WallSteelFace.vertical,
        requiredTotalMm2PerM: 600,
        maxSpacingMm: 200,
        maxSpacingClause: '6-8-3-3-1-ب p.6-91',
        minBarMm: 10,
        areaBasis: 'As,min',
      );
      expect(loose.spacingMm, 250);
      expect(tight.spacingMm, 200);
      expect(tight.providedPerFaceMm2PerM, closeTo(1000 * _a10 / 200, 1e-9));
      expect(tight.maxSpacingClause, '6-8-3-3-1-ب p.6-91');
    });

    test('the bar floors are the clause floors, and the horizontal follows the vertical', () {
      // One floor for the vertical bar, printed the same in 6-5-2-2-1 and in
      // 6-8-3-3-1-ب: the function takes no input because the number does not
      // vary with the wall.
      expect(wallVerticalMinBar(), 10);
      expect(wallHorizontalMinBar(false, 10), 8);
      expect(wallHorizontalMinBar(true, 10), 10);
      // 6-5-2-2 p.6-62: the horizontal bar is not under a quarter of the
      // vertical one, so a 32 mm vertical takes at least an 8 mm horizontal
      // until a quarter of it is larger.
      expect(wallHorizontalMinBar(false, 32), 8);
      expect(wallHorizontalMinBar(false, 40), 10);
    });
  });

  group('the two directions are two calls', () {
    test('a wall on two faces takes a bar and a spacing for each', () {
      // t = 200, L = 3000, rho 0.30 %: 1800 mm2 over 3 m is 600 mm2/m total and
      // 300 a face. Vertical: phi 10 at 261.8 capped at 250 -> T10@250.
      // Horizontal: the same area, capped at 15 d_b of the vertical bar - the
      // vertical call chose phi 10, so 150 - and phi 8 at 167.6 rounds to 150
      // and carries 335.10, so the two directions do not print the same pair.
      final bars = wallBarsFor(
        verticalRequiredTotalMm2PerM: 600,
        horizontalRequiredTotalMm2PerM: 600,
        seismicWall: false,
        verticalAreaBasis: 'rho 0.30 %',
        horizontalAreaBasis: '0.30 % of the section',
      );
      expect(bars.vertical.call, 'T10@250');
      expect(bars.horizontal.call, 'T8@150');
      expect(bars.vertical.providedPerFaceMm2PerM, closeTo(1000 * _a10 / 250, 1e-9));
      expect(bars.horizontal.providedPerFaceMm2PerM, closeTo(1000 * _a8 / 150, 1e-9));
      expect(bars.vertical.satisfiesDesign, isTrue);
      expect(bars.horizontal.satisfiesDesign, isTrue);
      expect(bars.vertical.spacingMm, isNot(bars.horizontal.spacingMm));
    });

    test('an unclassified wall takes the seismic ceilings and the row says so', () {
      final v = wallVerticalMaxSpacing(null);
      expect(v.mm, 200);
      expect(v.assumed, isTrue);
      expect(wallVerticalMaxSpacing(false).mm, 250);
      expect(wallVerticalMaxSpacing(true).mm, 200);
      // 6-5-2-2-2 (p.6-62): 15 d_b of the VERTICAL bar or 200 mm, whichever is
      // smaller. A 16 mm vertical bar reaches the 200 cap; a 10 mm one allows
      // 150 and a 8 mm one 120 - and the seismic clause's 200 does not lift it,
      // because 6-8-3-1-ب lets 6-5 be used only within 6-8's limits, so the
      // smaller of the two always governs.
      expect(
        wallHorizontalMaxSpacing(seismicWall: false, verticalBarMm: 16).mm,
        200,
      );
      expect(
        wallHorizontalMaxSpacing(seismicWall: false, verticalBarMm: 10).mm,
        150,
      );
      expect(
        wallHorizontalMaxSpacing(seismicWall: false, verticalBarMm: 8).mm,
        120,
      );
      expect(
        wallHorizontalMaxSpacing(seismicWall: true, verticalBarMm: 10).mm,
        150,
      );
      expect(
        wallHorizontalMaxSpacing(seismicWall: true, verticalBarMm: 16).mm,
        200,
      );
    });
  });

  group('the walls engine carries the bars in its rows', () {
    guide.WallInput wall({bool? seismic = false}) => guide.WallInput(
      t: 200,
      hw: 3000,
      lw: 3000,
      lf: 3000,
      braced: true,
      support: guide.Support.multiple,
      n: 500,
      m: 0,
      rho: 0.3,
      fcu: 25,
      fy: 400,
      seismicWall: seismic,
      huMm: 2700,
    );

    test('the concentrated row states the ratios the page prints', () {
      final steps = guide.WallsEngine.run(wall());
      final c = steps.firstWhere((s) => s.key == 'seismic_concentrated');
      // 6-8-3-3-3 (b) and (c), p.6-91: a 12 mm bar, 0.2 % of the section inside
      // the critical region and 0.1 % outside it. This row used to say the
      // clause prints neither a ratio nor a diameter, while wall_engine.dart was
      // reading both off the page - one clause answered two ways, and the file
      // that said "the code is silent" is the one a reader believes.
      expect(c.reason, contains('١٢'));
      expect(c.reason, contains('٠٫٢٪'));
      expect(c.reason, contains('٠٫١٪'));
      expect(c.reason, isNot(contains('مش بيحدد نسبة')));
    });

    test('the ties of the concentrated bars say where the page stops', () {
      final steps = guide.WallsEngine.run(wall());
      final t = steps.firstWhere((s) => s.key == 'seismic_concentrated_ties');
      // 6-8-3-3-3 (d) sends the concentrated bars to 6-8-2-3-2 for their ties.
      // The part of p.6-87 we hold prints no tie spacing, so the row names the
      // page, the footer and the span read - and does not choose a number.
      expect(t.computed, isFalse);
      expect(t.reason, contains('6-8-2-3-2'));
      expect(t.reason, contains('6-87'));
    });

    test('the vertical and the horizontal each get their own detail row', () {
      final steps = guide.WallsEngine.run(wall());
      final vertical = steps.firstWhere((s) => s.key == 'vertical_bars');
      final horizontal = steps.firstWhere((s) => s.key == 'horizontal_bars');
      // The distributed bars are sized on the ratio entered (0.30 % = 1800 mm2)
      // and the 6-8-3-3-1 (أ) floor (0.25 % = 1500), not on the 6-5 minimum:
      // 6-5-2-2-1-1 asks about the TOTAL vertical steel, distributed plus the
      // concentrated bars at the ends, and that total is what the steel_min row
      // measures. 1800 over both faces is 600 mm2/m, 300 a face: phi 10 at
      // 1000 x 78.54 / 300 = 261.8, capped at the 250 mm of 6-5-2-2-1.
      expect(vertical.value, contains('T10@250'));
      // The horizontal area is 0.25 % of 200 x 3000 = 1500 mm2, 500 a metre and
      // 250 a face. Its ceiling is 15 d_b of the vertical bar (6-5-2-2-2,
      // p.6-62), and the vertical bar is phi 10, so 150 mm - not the flat 200
      // the app printed while citing the clause: phi 8 at 150 carries 335 a
      // face, over the 250 asked.
      expect(horizontal.value, contains('T8@150'));
      expect(horizontal.value, contains('6-5-2-2-2 p.6-62'));
      // The two directions are two rows, never one averaged pair.
      expect(vertical.value, isNot(equals(horizontal.value)));
    });

    test('the seismic bar rows compute from the choice instead of asking', () {
      final steps = guide.WallsEngine.run(wall());
      final vBar = steps.firstWhere((s) => s.key == 'seismic_vertical_bar');
      final hBar = steps.firstWhere((s) => s.key == 'seismic_horizontal_bar');
      expect(vBar.computed, isTrue);
      expect(vBar.value, contains('vertical detail row'));
      expect(hBar.computed, isTrue);
      expect(hBar.value, contains('horizontal detail row'));
    });

    test('a bar typed by the engineer is still what the row compares', () {
      final typed = guide.WallInput(
        t: 200,
        hw: 3000,
        lw: 3000,
        lf: 3000,
        braced: true,
        support: guide.Support.multiple,
        n: 500,
        m: 0,
        rho: 0.3,
        fcu: 25,
        fy: 400,
        seismicWall: true,
        huMm: 2700,
        verticalBarMm: 8,
        verticalSpacingMm: 250,
      );
      final vBar = guide.WallsEngine.run(typed)
          .firstWhere((s) => s.key == 'seismic_vertical_bar');
      expect(vBar.computed, isTrue);
      // 8 mm is under the 10 mm floor and 250 is over the 200 ceiling.
      expect(vBar.value, contains('مرفوض'));
    });
  });

  group('the sheet engine details the wall too', () {
    const config = WallConfig(
      fcu: 25,
      fy: 400,
      fcd: 12.5,
      dc: 16,
      dcs: 8,
      ka: 0.85,
      cbd: 1.0,
      cover: 25,
    );
    const wall = WallInput(
      id: 'W1',
      t: 200,
      length: 3000,
      height: 3000,
      lf: 3000,
      bracing: 1,
      support: 1,
      qU: 20,
      exposureSection: ExposureSection.second,
      fireMin: 0,
      rhoPct: 0.3,
      puKn: 500,
      m2Knm: 0,
      m1Knm: 0,
      k: 1.0,
      seismicWall: false,
      huMm: 2700,
    );

    test('the vertical bars carry the clause minimum, not the entered ratio', () {
      final d = designWall(wall, config);
      // 6-5's minimum for this wall is 2400 mm2 (0.40 % of 600000), over the
      // 1800 the 0.30 % ratio carries. The bars are sized on 2400: 800 a metre,
      // 400 a face, phi 10 at 175 -> 449 a face a metre, 1346 over 3 m.
      expect(d.barDiaMm, 10);
      expect(d.barSpacingMm, 175);
      expect(d.asProvidedPerFaceMm2, closeTo(1000 * _a10 / 175 * 3, 1e-9));
      expect(d.asProvidedPerFaceMm2! >= d.asPerFace!, isTrue);
      expect(d.steelSpacingCheck, startsWith('OK'));
      expect(d.steelSpacingCheck, contains('250 mm'));
    });

    test('the horizontal bars are their own call on their own area', () {
      final d = designWall(wall, config);
      // 0.25 % of 600000 = 1500 mm2, 500 a metre and 250 a face. The ceiling is
      // 15 d_b of the 10 mm vertical bar = 150 (6-5-2-2-2, p.6-62), so phi 8 at
      // 150 carries 335.13 a face and the 200 mm spacing is no longer allowed.
      expect(d.horizontalBarDiaMm, 8);
      expect(d.horizontalBarSpacingMm, 150);
      expect(d.horizontalProvidedPerFaceMm2, closeTo(1000 * _a8 / 150 * 3, 1e-9));
      expect(d.horizontalSpacingCheck, startsWith('OK'));
      expect(d.horizontalSpacingCheck, contains('6-5-2-2-2 p.6-62'));
    });

    test('a wall with no ratio has no detail and says which input it waits on', () {
      const noRho = WallInput(id: 'W2', t: 200, length: 3000, height: 3000);
      final d = designWall(noRho, config);
      expect(d.barDiaMm, isNull);
      expect(d.horizontalBarDiaMm, isNull);
      expect(d.steelSpacingCheck, startsWith('REVIEW'));
      expect(d.horizontalSpacingCheck, startsWith('REVIEW'));
    });
  });
}
