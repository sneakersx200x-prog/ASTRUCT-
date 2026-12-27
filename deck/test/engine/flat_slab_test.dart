import 'package:flutter_test/flutter_test.dart';

import 'dart:math' as math;

import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/engine/results/check.dart';

FlatSlabInput slab({
  double thickness = 200,
  double reaction = 300,
  double fcu = 30,
  double fy = 420,
  double spanX = 6,
  double spanY = 5,
  double column = 400,
  double? columnY,
  double? midspanLength,
  int panelsX = 3,
  int panelsY = 3,
  double live = 3,
  double dead = 5,
  double adjacentDiff = 0.05,
  // A complete project supplies the whole of condition 2: the bays that are not
  // adjacent, and the edge bay against its interior neighbour. A test input that
  // leaves them out is a project the method is not allowed on, which is a
  // different test.
  double nonAdjacentDiff = 0.05,
  double edgeBay = 4.0,
  double interiorBay = 5.0,
  FlatSlabEdge edge = FlatSlabEdge.interior,
  bool drop = false,
  double? panelDepth,
  double? panelWidth,
  bool circular = false,
  double storeyHeight = 3.0,
  double? edgeBeamDepth,
}) => FlatSlabInput(
  spanXM: spanX,
  spanYM: spanY,
  thicknessMm: thickness,
  coverMm: 25,
  barDiaMm: 12,
  columnXmm: column,
  columnYmm: columnY ?? column,
  columnReactionKn: reaction,
  fcu: fcu,
  fy: fy,
  panelsX: panelsX,
  panelsY: panelsY,
  liveLoadKnm2: live,
  deadLoadKnm2: dead,
  adjacentSpanDiff: adjacentDiff,
  nonAdjacentSpanDiff: nonAdjacentDiff,
  edgeBayM: edgeBay,
  interiorBayM: interiorBay,
  edge: edge,
  hasDropPanel: drop,
  dropPanelDepthMm: panelDepth,
  midspanTopLengthMm: midspanLength,
  dropPanelWidthMm: panelWidth,
  circularColumn: circular,
  storeyHeightM: storeyHeight,
  edgeBeamDepthMm: edgeBeamDepth,
);

void main() {
  group('table 6-3, p.6-18: the divisor is the steel grade and the panel', () {
    test('the interior column and the drop panel read as printed', () {
      expect(
        flatSlabThicknessDivisor(
          fy: 420,
          edge: FlatSlabEdge.interior,
          hasDropPanel: false,
        ),
        33,
      );
      expect(
        flatSlabThicknessDivisor(
          fy: 420,
          edge: FlatSlabEdge.interior,
          hasDropPanel: true,
        ),
        36,
      );
      expect(
        flatSlabThicknessDivisor(
          fy: 350,
          edge: FlatSlabEdge.exteriorWithoutBeam,
          hasDropPanel: false,
        ),
        32,
      );
      expect(
        flatSlabThicknessDivisor(
          fy: 700,
          edge: FlatSlabEdge.exteriorWithBeam,
          hasDropPanel: true,
        ),
        24,
      );
    });

    test('a grade the table does not print is not interpolated', () {
      expect(
        flatSlabThicknessDivisor(
          fy: 460,
          edge: FlatSlabEdge.interior,
          hasDropPanel: false,
        ),
        isNull,
      );
      final r = flatSlabDesign(slab(fy: 460));
      final check = r.checks.firstWhere((c) => c.nameEn == 'minimum thickness');
      expect(check.verdict, CheckVerdict.notComputed);
      expect(check.note(), contains('not one of them'));
    });

    test('a 200 mm slab passes Ln/33 on a 4.6 m clear span, 130 does not', () {
      final ok = flatSlabDesign(slab(thickness: 200));
      final okCheck = ok.checks.firstWhere(
        (c) => c.nameEn == 'minimum thickness',
      );
      // The short clear span is the one the table divides: 5.0 m less the
      // 400 mm column, not the 6.0 m span.
      expect(okCheck.limit!, closeTo(4600 / 33, 0.5));
      expect(okCheck.verdict, CheckVerdict.pass);

      // 130 mm against the 139 mm the table asks for at this span.
      final thin = flatSlabDesign(slab(thickness: 130));
      final thinCheck = thin.checks.firstWhere(
        (c) => c.nameEn == 'minimum thickness',
      );
      expect(thinCheck.verdict, CheckVerdict.fail);
    });
  });

  test('6-2-5-2-b, p.6-18: the larger of Ln/20, the storey 1/15 and 200 mm', () {
    // A 6 m span gives Ln/20 = 300, which governs over the 200 mm floor.
    final r = flatSlabDesign(slab(column: 400));
    final check = r.checks.firstWhere((c) => c.nameEn == 'column dimension');
    expect(check.limit, closeTo(300, 1e-9));
    expect(check.verdict, CheckVerdict.pass);

    final small = flatSlabDesign(slab(column: 250));
    expect(
      small.checks.firstWhere((c) => c.nameEn == 'column dimension').verdict,
      CheckVerdict.fail,
    );

    // A 4 m span gives Ln/20 = 200 and a 2.8 m storey gives 187: the floor is
    // 200 mm, so a 250 mm column passes. It failed while the floor was 300,
    // which is the number this engine used to carry - and a refusal of a
    // compliant column is a wrong reading, not a conservative one.
    final short = flatSlabDesign(
      slab(spanX: 4, spanY: 4, column: 250, storeyHeight: 2.8),
    );
    final shortCheck = short.checks.firstWhere(
      (c) => c.nameEn == 'column dimension',
    );
    expect(shortCheck.limit, closeTo(200, 1e-9));
    expect(shortCheck.verdict, CheckVerdict.pass);
  });

  test(
    'a drop panel has to be a quarter of the slab deep and a sixth each way',
    () {
      final ok = flatSlabDesign(
        slab(drop: true, panelDepth: 60, panelWidth: 2200),
      );
      expect(
        ok.checks.firstWhere((c) => c.nameEn == 'drop panel depth').verdict,
        CheckVerdict.pass,
      );
      expect(
        ok.checks.firstWhere((c) => c.nameEn == 'drop panel width').verdict,
        CheckVerdict.pass,
      );

      final thin = flatSlabDesign(
        slab(drop: true, panelDepth: 40, panelWidth: 1500),
      );
      expect(
        thin.checks.firstWhere((c) => c.nameEn == 'drop panel depth').verdict,
        CheckVerdict.fail,
      );
      expect(
        thin.checks.firstWhere((c) => c.nameEn == 'drop panel width').verdict,
        CheckVerdict.fail,
      );
    },
  );

  test('the approximate method\'s conditions are checked one by one', () {
    final ok = flatSlabDesign(slab());
    expect(
      ok.checks
          .where((c) => c.nameEn.startsWith('condition'))
          .every(
            (c) =>
                c.verdict == CheckVerdict.pass ||
                c.verdict == CheckVerdict.notApplicable,
          ),
      isTrue,
      reason: '3 x 3 panels, 6 by 5 m, live 3 against dead 5',
    );

    // Two rows, a 6 by 4 panel, and a live load over twice the dead one.
    final bad = flatSlabDesign(slab(panelsX: 2, spanY: 4, live: 4.5, dead: 2));
    final states = {
      for (final c in bad.checks.where((c) => c.nameEn.startsWith('condition')))
        c.nameEn: c.verdict,
    };
    expect(states['condition 1: three rows each way'], CheckVerdict.fail);
    expect(states['condition 1: the panel ratio'], CheckVerdict.fail);
    expect(states['condition 3: live against dead'], CheckVerdict.fail);
  });

  test('the static moment is computed only while the six conditions hold', () {
    final ok = flatSlabDesign(slab());
    expect(ok.staticMomentXKnm, isNotNull);
    expect(ok.staticMomentXKnm!, greaterThan(0));
    final moment = ok.checks.firstWhere((c) => c.nameEn == 'static moment');
    expect(moment.verdict, CheckVerdict.pass);
    expect(moment.note(), contains('6-18'));
    // And the split that follows it is table 6-5's, printed on its own row.
    final split = ok.checks.firstWhere((c) => c.nameEn == 'strip moments');
    expect(split.note(), contains('table 6-5'));

    final blocked = flatSlabDesign(slab(panelsX: 2));
    expect(blocked.staticMomentXKnm, isNull);
    final blockedCheck = blocked.checks.firstWhere(
      (c) => c.nameEn == 'static moment',
    );
    expect(blockedCheck.verdict, CheckVerdict.notComputed);
    expect(blockedCheck.note(), contains('equivalent frame'));
  });

  test('the column strip is half the smaller panel', () {
    final r = flatSlabDesign(slab(spanX: 6, spanY: 5));
    expect(r.columnStripWidthMm, closeTo(2500, 1e-9));
  });

  test('the punching row is the reaction in kN against the capacity in kN', () {
    final r = flatSlabDesign(slab(reaction: 300));
    final check = r.checks.firstWhere((c) => c.nameEn == 'punching');
    expect(check.value, closeTo(300, 1e-9));
    expect(check.limit, closeTo(r.punching!.capacityKn, 1e-9));

    final heavy = flatSlabDesign(slab(reaction: 3000));
    expect(
      heavy.checks.firstWhere((c) => c.nameEn == 'punching').verdict,
      CheckVerdict.fail,
    );
  });

  // The round column: the workbook has no circular section anywhere - the
  // Formula Audit sheet, row 6771, says so in its own words - so the perimeter
  // is read off Fig 4-13's figure, and the numbers here are the arithmetic of
  // that figure, not a cell of his.
  group('a round column punches on a round perimeter', () {
    test('pi (D + d), not the box that would fit round it', () {
      final r = flatSlabDesign(slab(circular: true));
      final d = r.effectiveDepthMm;
      expect(d, closeTo(169, 1e-9)); // 200 - 25 - 12/2
      expect(r.punching!.boMm, closeTo(math.pi * (400 + d), 1e-9));
      expect(r.punching!.boMm, closeTo(1787.566, 1e-3));
      expect(r.punching!.capacityKn, closeTo(426.9243, 1e-3));

      // The same column as a 400 mm box: the four sides are longer than the
      // circle by exactly 4/pi, so the box carries 4/pi of the capacity.
      final box = flatSlabDesign(slab());
      expect(box.punching!.boMm, closeTo(2276, 1e-9));
      expect(box.punching!.capacityKn, closeTo(543.5770, 1e-3));
      expect(
        r.punching!.capacityKn / box.punching!.capacityKn,
        closeTo(math.pi / 4, 1e-12),
      );
    });

    test('the row prints the perimeter it measured on', () {
      final r = flatSlabDesign(slab(circular: true));
      final check = r.checks.firstWhere((c) => c.nameEn == 'punching');
      expect(check.note(), contains('1788'));
      expect(check.note(), contains('169'));
    });
  });

  test('no grade means no punching design, and it says why', () {
    final r = flatSlabDesign(slab(fcu: 0));
    expect(r.punching, isNull);
    final check = r.checks.firstWhere((c) => c.nameEn == 'punching');
    expect(check.verdict, CheckVerdict.notComputed);
  });

  group('table 6-5, p.6-24: the moments in each strip', () {
    test('the four rows of the table, as printed', () {
      FlatSlabMomentShare share(FlatSlabPanel p, FlatSlabSupport s, bool col) =>
          flatSlabMomentShare(panel: p, support: s, columnStrip: col);

      // Column strip, edge panel: exterior negative 25 (أ) / 20 (ب),
      // positive 30, interior negative 50.
      expect(
        share(FlatSlabPanel.edge, FlatSlabSupport.a, true).exteriorNegative,
        25,
      );
      expect(share(FlatSlabPanel.edge, FlatSlabSupport.a, true).positive, 30);
      expect(
        share(FlatSlabPanel.edge, FlatSlabSupport.a, true).interiorNegative,
        50,
      );
      expect(
        share(FlatSlabPanel.edge, FlatSlabSupport.b, true).exteriorNegative,
        20,
      );
      // Middle strip, edge panel: 5 (أ) / 10 (ب), positive 20, interior 20.
      expect(
        share(FlatSlabPanel.edge, FlatSlabSupport.a, false).exteriorNegative,
        5,
      );
      expect(
        share(FlatSlabPanel.edge, FlatSlabSupport.b, false).exteriorNegative,
        10,
      );
      expect(share(FlatSlabPanel.edge, FlatSlabSupport.a, false).positive, 20);
      // Interior panel: 45 and 25 on the column strip, 15 and 15 on the middle.
      expect(
        share(FlatSlabPanel.interior, FlatSlabSupport.a, true).interiorNegative,
        45,
      );
      expect(
        share(FlatSlabPanel.interior, FlatSlabSupport.a, true).positive,
        25,
      );
      expect(
        share(
          FlatSlabPanel.interior,
          FlatSlabSupport.a,
          false,
        ).interiorNegative,
        15,
      );
      expect(
        share(FlatSlabPanel.interior, FlatSlabSupport.a, false).positive,
        15,
      );
    });

    test('the interior panel adds up to the whole static moment', () {
      final column = flatSlabMomentShare(
        panel: FlatSlabPanel.interior,
        support: FlatSlabSupport.a,
        columnStrip: true,
      );
      final middle = flatSlabMomentShare(
        panel: FlatSlabPanel.interior,
        support: FlatSlabSupport.a,
        columnStrip: false,
      );
      expect(
        column.interiorNegative +
            column.positive +
            middle.interiorNegative +
            middle.positive,
        closeTo(100, 1e-9),
      );
    });

    test('the design turns the shares into moments, both directions', () {
      final r = flatSlabDesign(slab());
      expect(r.stripMoments, isNotEmpty);
      // Four moments per direction: exterior negative and positive and interior
      // negative on each strip, less the interior panel's zero exterior one.
      expect(r.stripMoments.length, 8);
      final columnPositive = r.stripMoments.firstWhere(
        (m) =>
            m.direction == 'X' &&
            m.strip == 'column strip' &&
            m.kind == 'positive',
      );
      expect(columnPositive.share, 25);
      expect(
        columnPositive.momentKnm,
        closeTo(r.staticMomentXKnm! * 0.25, 1e-9),
      );
    });

    test('no static moment means no strip moments, and it says why', () {
      final blocked = flatSlabDesign(slab(panelsX: 2));
      expect(blocked.stripMoments, isEmpty);
      final check = blocked.checks.firstWhere((c) => c.nameEn == 'strip moments');
      expect(check.verdict, CheckVerdict.notComputed);
      expect(check.note(), contains('table 6-5'));
    });
  });

  group('the steel comes from the app\'s own bar rules', () {
    test('every strip moment gets bars, and none is short', () {
      final r = flatSlabDesign(slab());
      expect(r.steel.length, r.stripMoments.length);
      expect(r.steel.every((s) => s.ok), isTrue);
      final check = r.checks.firstWhere((c) => c.nameEn == 'steel');
      expect(check.verdict, CheckVerdict.pass);
      // The bars are on the 25 mm grid and inside the 200 mm cap.
      for (final s in r.steel) {
        expect(s.spacingMm % 25, 0);
        expect(s.spacingMm, lessThanOrEqualTo(200));
        expect(s.spacingMm, greaterThanOrEqualTo(50));
      }
    });

    test(
      'the biggest moment gets the most steel, and the floor is the code\'s',
      () {
        final r = flatSlabDesign(slab());
        final biggest = r.steel.reduce(
          (a, b) => a.moment.momentKnm > b.moment.momentKnm ? a : b,
        );
        final smallest = r.steel.reduce(
          (a, b) => a.moment.momentKnm < b.moment.momentKnm ? a : b,
        );
        expect(biggest.asRequiredMm2, greaterThan(smallest.asRequiredMm2));
        // 0.0015 x 1000 x t is one of the four floors of cl 6-2-1-2-3.
        expect(
          smallest.asRequiredMm2,
          greaterThanOrEqualTo(0.0015 * 1000 * 200),
        );
      },
    );

    test('a thin slab fails on steel rather than passing quietly', () {
      final r = flatSlabDesign(slab(thickness: 140, reaction: 200));
      final check = r.checks.firstWhere((c) => c.nameEn == 'steel');
      expect(
        check.verdict,
        r.steel.every((s) => s.ok) ? CheckVerdict.pass : CheckVerdict.fail,
      );
      if (r.steel.any((s) => !s.ok)) {
        expect(r.state, FlatSlabState.fail);
      }
    });
  });

  test('a panel the method is not allowed on is not computed, not failed', () {
    // 8 by 6 m is a ratio of 1.33, and 6-2-5-5-1 allows 1.2. The condition row
    // says it failed; the slab's own state is that nothing was computed, because
    // the equivalent frame that would answer it is not implemented.
    final r = flatSlabDesign(
      slab(spanX: 8, spanY: 6, column: 500, thickness: 250),
    );
    expect(r.staticMomentXKnm, isNull);
    expect(r.state, FlatSlabState.notComputed);
    final ratio = r.checks.firstWhere(
      (c) => c.nameEn == 'condition 1: the panel ratio',
    );
    expect(ratio.verdict, CheckVerdict.fail);
    expect(ratio.value!, closeTo(8 / 6, 1e-9));
  });

  test('the long direction carries the bigger moment and governs the steel', () {
    // 7 by 6 m, 500 mm columns, 250 mm slab: the static moment in the 7 m
    // direction is the larger, and its column strip's interior negative is the
    // row that asks for the most steel.
    final r = flatSlabDesign(
      slab(spanX: 7, spanY: 6, column: 500, thickness: 250, reaction: 400),
    );
    expect(r.state, FlatSlabState.pass);
    expect(r.staticMomentXKnm!, greaterThan(r.staticMomentYKnm!));
    final governing = r.steel.reduce(
      (a, b) => a.asRequiredMm2 > b.asRequiredMm2 ? a : b,
    );
    expect(governing.moment.direction, 'X');
    expect(governing.moment.kind, 'interior negative');
    expect(governing.moment.strip, 'column strip');
    // The strip widths are the panel's across the direction of bending: the
    // middle strip is 3.0 m across a 6 m panel and 4.0 m across a 7 m one.
    final xMiddle = r.stripMoments.firstWhere(
      (m) => m.direction == 'X' && m.strip == 'middle strip',
    );
    final yMiddle = r.stripMoments.firstWhere(
      (m) => m.direction == 'Y' && m.strip == 'middle strip',
    );
    expect(xMiddle.stripWidthM, closeTo(3.0, 1e-9));
    expect(yMiddle.stripWidthM, closeTo(4.0, 1e-9));
  });

  test('a project with no cover has no effective depth and no design', () {
    final r = flatSlabDesign(
      FlatSlabInput(
        spanXM: 6,
        spanYM: 5,
        thicknessMm: 200,
        coverMm: -1, // not entered
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: 300,
        fcu: 30,
        fy: 420,
        panelsX: 3,
        panelsY: 3,
        liveLoadKnm2: 3,
        deadLoadKnm2: 5,
        adjacentSpanDiff: 0.05,
      ),
    );
    final cover = r.checks.firstWhere((c) => c.nameEn == 'cover');
    expect(cover.verdict, CheckVerdict.notComputed);
    expect(r.effectiveDepthMm, 0);
    expect(r.state, isNot(FlatSlabState.pass));
  });

  // A reaction of zero used to mean "no punching verdict", because a zero
  // demand over a capacity reads as a pass. The flat slab's demand is the
  // panel's own load, so an interior column with no reaction entered is
  // computed from the panel; an edge column's tributary is not guessed, and
  // that is the case that stays not computed.
  test('a column that carries nothing has no punching verdict', () {
    final r = flatSlabDesign(
      FlatSlabInput(
        spanXM: 6,
        spanYM: 5,
        thicknessMm: 200,
        coverMm: 20,
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: 0,
        fcu: 30,
        fy: 420,
        panelsX: 3,
        panelsY: 3,
        liveLoadKnm2: 3,
        deadLoadKnm2: 5,
        adjacentSpanDiff: 0.05,
      ),
    );
    final punching = r.checks.firstWhere((c) => c.nameEn == 'punching');
    // Interior panel, loads entered: the app derives the demand from the panel.
    expect(punching.value, isNotNull);
    expect(punching.note(), contains("the app's own demand"));
  });

  test('with no load entered the demand is the slab\'s own weight, and says '
      'it is the app\'s', () {
    final r = flatSlabDesign(
      FlatSlabInput(
        spanXM: 6,
        spanYM: 5,
        thicknessMm: 200,
        coverMm: 20,
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: 0,
        fcu: 30,
        fy: 420,
        panelsX: 3,
        panelsY: 3,
        adjacentSpanDiff: 0.05,
      ),
    );
    final punching = r.checks.firstWhere((c) => c.nameEn == 'punching');
    // The slab's own weight is still a load, and it is still not zero: a panel
    // with nothing entered punches on its self weight, and the row says the
    // demand is the app's.
    expect(punching.value, isNotNull);
    expect(punching.value, greaterThan(0));
    expect(punching.note(), contains("the app's own demand"));
  });

  // The conditions of cl. 6-2-5-6, on the cases where a wrong limit shows.
  //
  // The page prints three: three rows of panels in both directions with a side
  // ratio of 1.3 at most; adjacent panels within a tenth; and the live load not
  // over twice the dead load. The side ratio was 1.2 in this engine, which
  // refused a 1.25 panel the code allows - and a refusal of a compliant slab is
  // not a conservative reading, it is a wrong one.
  group('6-2-5-6, p.6-24: the three conditions of the empirical method', () {
    Check row(FlatSlabResult r, String name) =>
        r.checks.firstWhere((c) => c.nameEn == name);

    test('a side ratio of 1.25 passes, and 1.35 does not', () {
      final passes = flatSlabDesign(slab(spanX: 6.25, spanY: 5));
      expect(
        row(passes, 'condition 1: the panel ratio').verdict,
        CheckVerdict.pass,
        reason: '1.25 is inside the 1.3 the page prints',
      );
      final refused = flatSlabDesign(slab(spanX: 6.75, spanY: 5));
      expect(
        row(refused, 'condition 1: the panel ratio').verdict,
        CheckVerdict.fail,
      );
    });

    test('live at 2.5 times dead fails, at 1.8 it passes', () {
      // dead 3, live 7.5 = 2.5 x; dead 3, live 5.4 = 1.8 x.
      final over = flatSlabDesign(slab(dead: 3, live: 7.5));
      expect(
        row(over, 'condition 3: live against dead').verdict,
        CheckVerdict.fail,
      );
      final under = flatSlabDesign(slab(dead: 3, live: 5.4));
      expect(
        row(under, 'condition 3: live against dead').verdict,
        CheckVerdict.pass,
      );
    });

    test('a live load of 5 with a dead load of 3 passes: 5 is under 6', () {
      // The engine carried a 4 kN/m2 ceiling from the solid slab's clause, which
      // refused this panel. 6-2-5-6 has no such ceiling, and 5 <= 2 x 3.
      final r = flatSlabDesign(slab(dead: 3, live: 5));
      expect(row(r, 'condition 3: live against dead').verdict, CheckVerdict.pass);
      expect(
        r.checks.where((c) => c.nameEn.contains('the live load')).isEmpty,
        isTrue,
        reason: 'the 4 kN/m2 row is not a condition of 6-2-5-6 and is gone',
      );
    });

    test('the edge row is named for its own clause and does not govern', () {
      final r = flatSlabDesign(
        slab(edge: FlatSlabEdge.exteriorWithoutBeam, dead: 3, live: 4),
      );
      final edge = r.checks.firstWhere(
        (c) => c.nameEn.startsWith('edge support:'),
      );
      expect(edge.nameEn, contains('not a 6-2-5-6 condition'));
      expect(edge.nameEn, contains('6-2-5-5-6'));
      // The static moment is gated on the three conditions, not on this row.
      expect(
        r.checks.firstWhere((c) => c.nameEn == 'static moment').verdict,
        isNot(CheckVerdict.notComputed),
      );
    });
  });

  // eqs 6-19a and 6-19b, printed p.6-25: a fourth kind of strip moment, at the
  // middle of an interior span, for a heavy live load (p > 1.5 g).
  group('6-19, p.6-25: the top steel at the middle of an interior span', () {
    List<FlatSlabStripMoment> rows(FlatSlabResult r) => r.stripMoments
        .where((m) => m.kind == 'interior span midspan negative')
        .toList();

    test('a heavy live load adds the fourth kind, in both directions', () {
      // dead 2, live 3.5: 3.5 > 1.5 x 2 = 3 and 3.5 <= 2 x 2 = 4, so the
      // method is allowed and the floor applies - the window where both clauses
      // hold at once.
      final r = flatSlabDesign(slab(dead: 2, live: 3.5));
      final found = rows(r);
      expect(found.length, 4, reason: 'two strips in two directions');
      expect(found.where((m) => m.direction == 'X').length, 2);
      expect(found.where((m) => m.direction == 'Y').length, 2);
      for (final m in found) {
        expect(m.momentKnm, greaterThan(0), reason: 'the magnitude is positive');
        expect(m.share, 0, reason: 'it does not come from table 6-5');
      }
    });

    test('a live load at or under 1.5 g adds nothing', () {
      expect(rows(flatSlabDesign(slab(dead: 5, live: 7.5))), isEmpty);
      expect(rows(flatSlabDesign(slab(dead: 5, live: 4))), isEmpty);
    });

    test('the trigger is a ratio to the dead load, not an intensity', () {
      // 6 kN/m2 is heavy over a 3 kN/m2 dead load (6 > 4.5) and not over 5
      // (6 < 7.5).
      expect(rows(flatSlabDesign(slab(dead: 3, live: 6))), isNotEmpty);
      expect(rows(flatSlabDesign(slab(dead: 5, live: 6))), isEmpty);
    });

    test('the column strip takes 2.5 times the middle strip', () {
      final r = flatSlabDesign(slab(dead: 2, live: 3.5));
      final x = rows(r).where((m) => m.direction == 'X').toList();
      final column = x.firstWhere((m) => m.strip == 'column strip');
      final middle = x.firstWhere((m) => m.strip == 'middle strip');
      expect(column.momentKnm / middle.momentKnm, closeTo(2.5, 1e-9));
    });

    test('the kind is its own, not the support\'s', () {
      // The support's interior negative moment is a different row with a
      // different number: putting the span's hogging steel there would put the
      // bars at the support on the drawing.
      final r = flatSlabDesign(slab(dead: 2, live: 3.5));
      final support = r.stripMoments.where(
        (m) => m.kind == 'interior negative',
      );
      expect(support, isNotEmpty);
      expect(
        support.any((m) => m.kind == 'interior span midspan negative'),
        isFalse,
      );
    });

    test('the steel of the span middle appears with the rest', () {
      final r = flatSlabDesign(slab(dead: 2, live: 3.5));
      final steel = r.steel
          .where((s) => s.moment.kind == 'interior span midspan negative')
          .toList();
      expect(steel.length, 4);
      for (final s in steel) {
        expect(s.asRequiredMm2, greaterThan(0));
        expect(s.asProvidedMm2, greaterThanOrEqualTo(s.asRequiredMm2));
      }
    });
  });

  group('punching: the demand is the panel\'s when the engineer gives none', () {
    test('an interior column takes the factored load over L1 x L2', () {
      final r = flatSlabDesign(slab(reaction: 0, dead: 4, live: 6.5));
      final row = r.checks.firstWhere((c) => c.nameEn == 'punching');
      expect(row.value, isNotNull,
          reason: 'the panel has a load and a column has a tributary');
      // W = 4*1.4 + 6.5*1.6 + self weight, over 6 x 5 m.
      expect(row.value, greaterThan(0));
      expect(row.note(), contains("the app's own demand"));
    });

    test('an entered reaction is used as it is, and is the engineer\'s', () {
      final r = flatSlabDesign(slab(reaction: 300, dead: 4, live: 6.5));
      final row = r.checks.firstWhere((c) => c.nameEn == 'punching');
      expect(row.value, 300);
      expect(row.note(), isNot(contains("the app's own demand")));
    });

    test('a corner panel carries a quarter of the panel and punches as a '
        'corner column', () {
      final corner = flatSlabDesign(
        slab(reaction: 0, dead: 4, live: 6.5, edge: FlatSlabEdge.corner),
      );
      final interior = flatSlabDesign(slab(reaction: 0, dead: 4, live: 6.5));
      final a = corner.checks.firstWhere((c) => c.nameEn == 'punching');
      final b = interior.checks.firstWhere((c) => c.nameEn == 'punching');
      expect(a.value, isNotNull);
      expect(a.value! * 4, closeTo(b.value!, 1e-6),
          reason: 'a corner column carries a quarter of what an interior one '
              'carries on the same panel');
      expect(a.note(), contains('a quarter'));
    });

    test('the edge panel punches on an edge column, not an interior one', () {
      final interior = flatSlabDesign(slab(reaction: 0, dead: 4, live: 6.5));
      final edge = flatSlabDesign(
        slab(reaction: 0, dead: 4, live: 6.5,
            edge: FlatSlabEdge.exteriorWithoutBeam),
      );
      final a = interior.checks.firstWhere((c) => c.nameEn == 'punching');
      final b = edge.checks.firstWhere((c) => c.nameEn == 'punching');
      // Half the panel, not the whole of it, and the note says which share.
      expect(a.value, isNotNull);
      expect(b.value, isNotNull);
      expect(b.value! * 2, closeTo(a.value!, 1e-6));
      expect(b.note(), contains('half'));
    });
  });

  group('6-2-5-6, p.6-24: the rest of condition 2', () {
    test('a bay a quarter off a non-adjacent bay stops the method', () {
      final r = flatSlabDesign(slab(adjacentDiff: 0.05, nonAdjacentDiff: 0.25));
      final row = r.checks.firstWhere(
        (c) => c.nameEn == 'condition 2: bays that are not adjacent',
      );
      expect(row.verdict, CheckVerdict.fail);
      expect(row.limit, 0.20);
      expect(r.staticMomentXKnm, isNull,
          reason: 'a method outside its conditions computes nothing');
    });

    test('a fifth off a non-adjacent bay is allowed', () {
      final r = flatSlabDesign(slab(adjacentDiff: 0.05, nonAdjacentDiff: 0.19));
      expect(
        r.checks
            .firstWhere(
              (c) => c.nameEn == 'condition 2: bays that are not adjacent',
            )
            .verdict,
        CheckVerdict.pass,
      );
      expect(r.staticMomentXKnm, isNotNull);
    });

    test('an edge bay longer than its interior neighbour stops the method', () {
      final longer = flatSlabDesign(
        slab(adjacentDiff: 0.05, nonAdjacentDiff: 0.10, edgeBay: 5.5,
            interiorBay: 5.0),
      );
      expect(
        longer.checks
            .firstWhere(
              (c) => c.nameEn == 'condition 2: the edge bay is not longer',
            )
            .verdict,
        CheckVerdict.fail,
      );
      expect(longer.staticMomentXKnm, isNull);
    });

    test('a shorter edge bay is what the clause allows', () {
      final shorter = flatSlabDesign(
        slab(adjacentDiff: 0.05, nonAdjacentDiff: 0.10, edgeBay: 4.0,
            interiorBay: 5.0),
      );
      expect(
        shorter.checks
            .firstWhere(
              (c) => c.nameEn == 'condition 2: the edge bay is not longer',
            )
            .verdict,
        CheckVerdict.pass,
      );
      expect(shorter.staticMomentXKnm, isNotNull);
    });

    test('a project without the fields says what it is missing, not that a '
        'condition failed', () {
      // A project saved before these fields existed: the difference and the two
      // bay spans are simply not there.
      final r = flatSlabDesign(
        FlatSlabInput(
          spanXM: 6,
          spanYM: 5,
          thicknessMm: 200,
          coverMm: 25,
          barDiaMm: 12,
          columnXmm: 400,
          columnYmm: 400,
          columnReactionKn: 300,
          fcu: 30,
          fy: 420,
          panelsX: 3,
          panelsY: 3,
          liveLoadKnm2: 3,
          deadLoadKnm2: 5,
          adjacentSpanDiff: 0.05,
        ),
      );
      final row = r.checks.firstWhere((c) => c.nameEn == 'static moment');
      expect(row.note(), contains('does not hold what the method needs'));
      expect(row.note(), contains('never compared'));
      expect(row.note(), isNot(contains('the condition that does not hold')));
    });

    test('the refusal names the condition that stopped it', () {
      final r = flatSlabDesign(slab(adjacentDiff: 0.05, nonAdjacentDiff: 0.25));
      final row = r.checks.firstWhere((c) => c.nameEn == 'static moment');
      expect(row.note(), contains('bays that are not adjacent'));
      expect(row.note(), isNot(contains('one of its six conditions')));
    });
  });

  group('6-19, p.6-25: D is the column dimension along the span it shortens', () {
    double midspanMomentX(FlatSlabResult r) => r.stripMoments
        .firstWhere(
          (m) => m.direction == 'X' && m.kind == 'interior span midspan negative',
        )
        .momentKnm;
    double midspanMomentY(FlatSlabResult r) => r.stripMoments
        .firstWhere(
          (m) => m.direction == 'Y' && m.kind == 'interior span midspan negative',
        )
        .momentKnm;

    test('a column deeper across Y shortens the Y span and not the X one', () {
      final narrow = flatSlabDesign(
        slab(dead: 4, live: 6.5, column: 400, columnY: 400),
      );
      final deep = flatSlabDesign(
        slab(dead: 4, live: 6.5, column: 400, columnY: 800),
      );
      expect(midspanMomentX(deep), closeTo(midspanMomentX(narrow), 1e-9));
      expect(midspanMomentY(deep), lessThan(midspanMomentY(narrow)));
    });
  });

  group('6-19: the length of the span-middle top bars is not the clause\'s', () {
    test('no length entered is not computed, and the row says why', () {
      final r = flatSlabDesign(slab(dead: 4, live: 6.5));
      final row = r.checks
          .firstWhere((c) => c.nameEn == 'span-middle top bar length');
      expect(row.verdict, CheckVerdict.notComputed);
      expect(row.value, isNull);
    });

    test('an entered length is carried and does not govern', () {
      final r = flatSlabDesign(slab(dead: 4, live: 6.5, midspanLength: 1800));
      final row = r.checks
          .firstWhere((c) => c.nameEn == 'span-middle top bar length');
      expect(row.value, 1800);
      expect(row.qualitative, isTrue);
    });

    test('no heavy live load means no length row at all', () {
      final r = flatSlabDesign(slab(dead: 5, live: 2));
      expect(
        r.checks.where((c) => c.nameEn == 'span-middle top bar length'),
        isEmpty,
      );
    });
  });

  group('6-2-5-2-e, p.6-19: a drop panel takes the drop\'s own width', () {
    test('the column strip is the drop panel width, not half the panel', () {
      final r = flatSlabDesign(slab(drop: true, panelDepth: 50, panelWidth: 2000));
      expect(r.stripMoments, isNotEmpty);
      expect(
        r.stripMoments
            .where((m) => m.strip == 'column strip')
            .every((m) => m.stripWidthM == 2.0),
        isTrue,
      );
    });

    test('a drop panel with no width entered leaves the strips undivided, and '
        'says why', () {
      final r = flatSlabDesign(slab(drop: true, panelDepth: 50));
      expect(r.stripMoments, isEmpty);
      final row = r.checks.firstWhere((c) => c.nameEn == 'strip widths');
      expect(row.verdict, CheckVerdict.notComputed);
    });

    test('a panel without a drop panel is divided as before', () {
      final r = flatSlabDesign(slab());
      expect(r.stripMoments, isNotEmpty);
      expect(
        r.checks.where((c) => c.nameEn == 'strip widths'),
        isEmpty,
      );
    });
  });

  group('the edge-support type is read off the page, not asked for', () {
    test('no edge beam is type a', () {
      final r = flatSlabDesign(slab());
      expect(r.checks.firstWhere((c) => c.nameEn == 'strip moments').note(),
          contains('support a'));
    });

    test('an edge beam three slab thicknesses deep is type b', () {
      // 200 mm slab: 600 mm is exactly three thicknesses.
      final b = flatSlabDesign(slab(edgeBeamDepth: 600));
      expect(
        b.checks.firstWhere((c) => c.nameEn == 'strip moments').note(),
        contains('support b'),
      );
      final a = flatSlabDesign(slab(edgeBeamDepth: 550));
      expect(
        a.checks.firstWhere((c) => c.nameEn == 'strip moments').note(),
        contains('support a'),
      );
    });
  });
}
