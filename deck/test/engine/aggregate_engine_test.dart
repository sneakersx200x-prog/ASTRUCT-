// The aggregate limits, against the print's own numbers.
//
// Every expected value here is arithmetic on a clause the app quotes: the cap
// 38/25 mm and the fractions 1/5, 1/3 and 3/4 from the aggregate clause
// (ص.٢-٣), and «مرة ونصف» from clause 7-3-3-1 (ص.٧-٦). The engine prints the
// page it came from; these tests hold the arithmetic, not the page.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/design/aggregate/aggregate_engine.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart' show AggregateType;
import 'package:astruct/engine/input/tools/crack_width.dart'
    show ExposureSection;

void main() {
  test(
    'a 20 mm aggregate in a 250 mm beam with 45 mm clear spacing passes',
    () {
      final r = computeAggregate(
        const AggregateInputs(
          nominalMaxMm: 20,
          kind: AggregateType.carbonate,
          member: AggregateMember.beam,
          smallestFormworkMm: 250,
          clearSpacingMm: 45,
          largestBarMm: 16,
        ),
      );
      expect(r.state, CheckState.pass);
      expect(r.failures, isEmpty);
      expect(r.checks.firstWhere((c) => c.id == 'formwork').limitMm, 50);
      // Two thirds of 45 mm, cl. 2-2-2-1 p.2-3 sub-item «و», where the fraction
      // is printed as a word. It was three quarters here, which is the ACI
      // practice rule with an ECP clause number beside it.
      expect(
        r.checks.firstWhere((c) => c.id == 'clear').limitMm,
        closeTo(30.0, 1e-9),
      );
      expect(r.checks.firstWhere((c) => c.id == 'spacing').limitMm, 30);
      expect(r.governingLimitMm, closeTo(30.0, 1e-9));
    },
  );

  test('25 mm aggregate with 30 mm clear spacing fails twice', () {
    final r = computeAggregate(
      const AggregateInputs(
        nominalMaxMm: 25,
        kind: AggregateType.carbonate,
        member: AggregateMember.beam,
        smallestFormworkMm: 250,
        clearSpacingMm: 30,
        largestBarMm: 16,
      ),
    );
    expect(r.state, CheckState.fail);
    expect(r.failures.map((c) => c.id).toList(), ['clear', 'spacing']);
    // Two thirds of 30 = 20.0, cl. 2-2-2-1 p.2-3 sub-item «و»; the required
    // spacing is 1.5 x 25 = 37.5, rounded up. The two agree from both sides:
    // 30 / 1.5 = 20.
    expect(r.checks.firstWhere((c) => c.id == 'clear').limitMm, 20.0);
    expect(r.checks.firstWhere((c) => c.id == 'spacing').limitMm, 37.5);
  });

  test('the cap is 25 mm for prestressed and 38 mm for reinforced', () {
    const reinforced = AggregateInputs(
      nominalMaxMm: 38,
      kind: AggregateType.carbonate,
      member: AggregateMember.beam,
      smallestFormworkMm: 400,
      clearSpacingMm: 80,
      largestBarMm: 16,
    );
    expect(
      computeAggregate(reinforced).checks
          .firstWhere((c) => c.id == 'cap')
          .state,
      CheckState.pass,
    );
    final prestressed = computeAggregate(
      const AggregateInputs(
        nominalMaxMm: 30,
        kind: AggregateType.siliceous,
        member: AggregateMember.beam,
        prestressed: true,
        smallestFormworkMm: 400,
        clearSpacingMm: 80,
        largestBarMm: 12,
      ),
    );
    expect(
      prestressed.checks.firstWhere((c) => c.id == 'cap').state,
      CheckState.fail,
    );
    expect(prestressed.checks.firstWhere((c) => c.id == 'cap').limitMm, 25);
  });

  test('a 100 mm slab allows 33.3 mm, so 38 mm fails the slab rule alone', () {
    final r = computeAggregate(
      const AggregateInputs(
        nominalMaxMm: 38,
        kind: AggregateType.carbonate,
        member: AggregateMember.slab,
        smallestFormworkMm: 1000,
        slabThicknessMm: 100,
        clearSpacingMm: 200,
        largestBarMm: 12,
      ),
    );
    expect(r.checks.firstWhere((c) => c.id == 'cap').state, CheckState.pass);
    expect(r.checks.firstWhere((c) => c.id == 'slab').state, CheckState.fail);
    expect(
      r.checks.firstWhere((c) => c.id == 'slab').limitMm,
      closeTo(33.3, 1e-9),
    );
  });

  test('a missing input is a review, never a pass', () {
    final r = computeAggregate(
      const AggregateInputs(
        nominalMaxMm: 20,
        kind: AggregateType.carbonate,
        member: AggregateMember.column,
      ),
    );
    expect(r.state, CheckState.review);
    expect(r.checks.where((c) => c.state == CheckState.review).length, 3);
  });

  test('a bundle is left as review rather than given the single-bar rule', () {
    final r = computeAggregate(
      const AggregateInputs(
        nominalMaxMm: 20,
        kind: AggregateType.carbonate,
        member: AggregateMember.beam,
        smallestFormworkMm: 250,
        clearSpacingMm: 45,
        largestBarMm: 16,
        bundle: true,
      ),
    );
    expect(
      r.checks.firstWhere((c) => c.id == 'spacing').state,
      CheckState.review,
    );
    expect(r.state, CheckState.review);
  });

  test('the type moves the fire table only where the table separates it', () {
    // جدول ٢-٢٥ p.2-39, read on the page: the siliceous row prints 20, 25, 30,
    // 40, 50 mm at 1, 1.5, 2, 3 and 4 hours, against 20, 20, 25, 30, 40 for the
    // carbonate and medium-weight row. The row is readable, so the siliceous
    // slab takes its number instead of a review.
    expect(
      fireEffectOf(AggregateType.siliceous, AggregateMember.slab).state,
      CheckState.pass,
    );
    expect(
      fireEffectOf(AggregateType.carbonate, AggregateMember.slab).state,
      CheckState.pass,
    );
    expect(
      fireEffectOf(AggregateType.mediumWeight, AggregateMember.slab).state,
      CheckState.pass,
    );
    expect(
      fireEffectOf(
        AggregateType.siliceous,
        AggregateMember.beam,
      ).variesWithAggregate,
      isFalse,
    );
    expect(
      fireEffectOf(
        AggregateType.siliceous,
        AggregateMember.column,
      ).columnMinLeastDimensionMm,
      300,
    );
    expect(
      fireEffectOf(
        AggregateType.carbonate,
        AggregateMember.column,
      ).columnMinLeastDimensionMm,
      250,
    );
    // جدول ٢-٢٨ p.2-41: the medium-weight row is printed, 200/200/250/250/300/
    // 400 at 30 min, 1, 1.5, 2, 3 and 4 hours, so it reads 250 at two hours
    // like the carbonate row and is not a review.
    expect(
      fireEffectOf(
        AggregateType.mediumWeight,
        AggregateMember.column,
      ).columnMinLeastDimensionMm,
      250,
    );
    expect(
      fireEffectOf(
        AggregateType.mediumWeight,
        AggregateMember.column,
      ).state,
      CheckState.pass,
    );
    expect(
      fireEffectOf(
        AggregateType.siliceous,
        AggregateMember.footing,
      ).variesWithAggregate,
      isFalse,
    );
  });

  test(
    'the spacing is the larger of the bar and 1.5 x the nominal aggregate',
    () {
      final small = spacingRequirement(barDiaMm: 16, nominalMaxAggMm: 10);
      final large = spacingRequirement(barDiaMm: 16, nominalMaxAggMm: 20);
      expect(small.requiredMm, 16);
      expect(large.requiredMm, 30);
      expect(small.requiredMm, isNot(large.requiredMm));
      expect(large.governing, contains('الركام'));
      expect(small.governing, contains('السيخ'));
    },
  );

  test('a bundle adds the aggregate plus 15 mm as a third term', () {
    final b = spacingRequirement(
      barDiaMm: 16,
      nominalMaxAggMm: 20,
      bundle: true,
      bundleEquivalentMm: 22,
    );
    expect(b.requiredMm, 35);
    expect(b.byBundleMm, 35);
    // Without the equivalent diameter the bundle is a review, not a verdict.
    final unknown = spacingRequirement(
      barDiaMm: 16,
      nominalMaxAggMm: 20,
      bundle: true,
    );
    expect(unknown.review, isTrue);
  });

  test('both columns of table 4-13, all eight cells, and the bar footnote', () {
    // جدول (٤-١٣) ص.٤-٧٢ (PDF 152), read again at 600 dpi on 29 Dec 2026: the
    // header band says which pair of columns is which, and the four rows print
    //   general  f_cu <= 25: 25 30 35 45    f_cu > 25: 20 25 30 40
    //   walls    f_cu <= 25: 20 25 30 40    f_cu > 25: 20 20 25 35
    // The table is read off the chapter-4 exposure section, not a 1..4 int.
    CoverRequirement general(ExposureSection s, double fcu, double bar) =>
        coverFromTable(
          section: s,
          column: CoverColumn.general,
          fcu: fcu,
          largestBarMm: bar,
        );
    CoverRequirement walls(ExposureSection s, double fcu, double bar) =>
        coverFromTable(
          section: s,
          column: CoverColumn.wallsAndSolidSlabs,
          fcu: fcu,
          largestBarMm: bar,
        );
    // section 1: 25/20 general, 20/20 walls
    expect(general(ExposureSection.first, 20, 12).requiredMm, 25);
    expect(general(ExposureSection.first, 30, 12).requiredMm, 20);
    expect(walls(ExposureSection.first, 20, 12).requiredMm, 20);
    expect(walls(ExposureSection.first, 30, 12).requiredMm, 20);
    // section 2: 30/25 general, 25/20 walls
    expect(general(ExposureSection.second, 25, 12).requiredMm, 30);
    expect(general(ExposureSection.second, 30, 12).requiredMm, 25);
    expect(walls(ExposureSection.second, 25, 12).requiredMm, 25);
    expect(walls(ExposureSection.second, 30, 12).requiredMm, 20);
    // section 3: 35/30 general, 30/25 walls
    expect(general(ExposureSection.third, 25, 12).requiredMm, 35);
    expect(general(ExposureSection.third, 30, 12).requiredMm, 30);
    expect(walls(ExposureSection.third, 25, 12).requiredMm, 30);
    expect(walls(ExposureSection.third, 30, 12).requiredMm, 25);
    // section 4: 45/40 general, 40/35 walls
    expect(general(ExposureSection.fourth, 20, 12).requiredMm, 45);
    expect(general(ExposureSection.fourth, 40, 12).requiredMm, 40);
    expect(walls(ExposureSection.fourth, 20, 12).requiredMm, 40);
    expect(walls(ExposureSection.fourth, 40, 12).requiredMm, 35);
    // The footnote: 25 mm bar over a 20 mm cell -> 25 governs.
    final byBar = general(ExposureSection.first, 30, 25);
    expect(byBar.requiredMm, 25);
    expect(byBar.barGoverns, isTrue);
    // The section travels with the number: a requirement that cannot say which
    // section it came from is a number the reader has to trust.
    expect(byBar.section, ExposureSection.first);
  });

  test('the same steel fails at 20 mm aggregate and passes at 10', () {
    // The bar is 12, not 20, because the clear spacing has two terms
    // (clause 7-3-3-1: not less than the bar, and not less than 1.5 x the
    // largest size). At a 20 mm bar the bar term alone refuses 16 mm at any
    // aggregate size, so the case could not show what the aggregate does.
    // At 12 mm the section's 25.6 mm sits between the two requirements and the
    // aggregate is the only thing that moves.
    final at20 = spacingAudit(
      widthMm: 250,
      coverMm: 25,
      barDiaMm: 12,
      barsPerRow: 6,
      rows: 1,
      nominalMaxAggMm: 20,
      requiredAreaMm2: 1885,
    );
    final at10 = spacingAudit(
      widthMm: 250,
      coverMm: 25,
      barDiaMm: 12,
      barsPerRow: 6,
      rows: 1,
      nominalMaxAggMm: 10,
      requiredAreaMm2: 1885,
    );
    expect(at20.clearMm, closeTo(25.6, 1e-9));
    expect(at10.clearMm, closeTo(25.6, 1e-9));
    // The aggregate is the governing term in both, so this is its effect.
    expect(at20.requirement.governing, contains('الركام'));
    expect(at10.requirement.governing, contains('الركام'));
    expect(at20.requirement.requiredMm, 30);
    expect(at10.requirement.requiredMm, 15);
    expect(at20.pass, isFalse);
    expect(at10.pass, isTrue);
    expect(at20.fixes, isNotEmpty);
    expect(at20.line, contains('مش هيتصب'));
  });

  test('a section that cannot pour gets a fix with its own arithmetic', () {
    final fixes = spacingFixes(
      requiredSpacingMm: 30,
      widthMm: 250,
      coverMm: 25,
      barDiaMm: 20,
      barCount: 6,
      requiredAreaMm2: 1885,
    );
    expect(fixes, isNotEmpty);
    expect(fixes.first.why, isNotEmpty);
  });

  test('a market name suggests a code type and never replaces the choice', () {
    expect(MarketAggregate.gravel.suggested, AggregateType.siliceous);
    expect(MarketAggregate.crushedStone.suggested, AggregateType.siliceous);
    expect(MarketAggregate.manufactured.suggested, AggregateType.mediumWeight);
    expect(MarketAggregate.crushedStone.labelAr, 'حجر مكسر');
    expect(MarketAggregate.crushedStone.noteAr, contains('كربوناتي'));
  });

  test('the grain bed is deterministic and never exceeds the nominal size', () {
    final a = grainBed(AggregateType.carbonate, nominalMaxMm: 20);
    final b = grainBed(AggregateType.carbonate, nominalMaxMm: 20);
    expect(a.length, 26);
    expect(a.first.xMm, b.first.xMm);
    expect(a.first.rotationDeg, b.first.rotationDeg);
    expect(a.every((g) => g.sizeMm <= 20.0), isTrue);
    expect(grainBedSideMm(nominalMaxMm: 20), 120);
    // A different type is a different picture.
    final rounded = grainBed(AggregateType.siliceous, nominalMaxMm: 20);
    expect(rounded.first.xMm, a.first.xMm);
    expect(
      grainShapeOf(AggregateType.carbonate).angularity,
      greaterThan(grainShapeOf(AggregateType.siliceous).angularity),
    );
  });

  _mediumWeightTests();
}

// Table 2-28 prints three rows and only two are transcribed. The medium-weight
// row used to be given the carbonate number by `kind == siliceous ? 300 : 250`,
// so a man who picked it got a checked-looking design on a number that belongs
// to another row. It is a REVIEW until the page says what its row says.
void _mediumWeightTests() {
  // The medium-weight row was refused as unread for a while. It is printed:
  // جدول ٢-٢٨، ص.٢-٤١ gives 200, 200, 250, 250, 300, 400 mm at 30 min, 1, 1.5,
  // 2, 3 and 4 hours, the same as the carbonate row at two hours and not
  // borrowed from it.
  test('medium weight reads its own printed row', () {
    final r = computeAggregate(
      const AggregateInputs(
        nominalMaxMm: 20,
        kind: AggregateType.mediumWeight,
        member: AggregateMember.column,
        smallestFormworkMm: 300,
        clearSpacingMm: 60,
        largestBarMm: 16,
      ),
    );
    expect(r.fire.state, CheckState.pass);
    expect(r.fire.columnMinLeastDimensionMm, 250);
    // The row's text follows the page's language now: the English key on an
    // English page, the dictionary's Arabic on an Arabic one. It used to go
    // through arOf() and print Arabic on both. The sentence is built when the
    // engine runs, so the Arabic case runs the engine again.
    expect(r.fire.text, contains('medium-weight'));
    useLanguageForSession('ar');
    final r2 = computeAggregate(
      const AggregateInputs(
        nominalMaxMm: 20,
        kind: AggregateType.mediumWeight,
        member: AggregateMember.column,
        smallestFormworkMm: 300,
        clearSpacingMm: 60,
        largestBarMm: 16,
      ),
    );
    expect(r2.fire.text, contains('متوسط الوزن'));
    clearLanguageOverride();
  });

  test('the column dimension check reads the medium-weight row', () {
    final c = columnDimensionCheck(
      leastMm: 250,
      kind: AggregateType.mediumWeight,
      fireHours: 2,
    );
    expect(c.requiredMm, 250);
    expect(c.pass, isTrue);
    expect(c.line, contains('متوسط الوزن'));
  });

  test('every printed fire period is read, and a period off the table is not', () {
    // The same row read down its columns: 2 h 250, 3 h 300, 4 h 400.
    expect(
      columnDimensionCheck(leastMm: 300, kind: AggregateType.carbonate, fireHours: 3)
          .requiredMm,
      300,
    );
    expect(
      columnDimensionCheck(leastMm: 400, kind: AggregateType.carbonate, fireHours: 4)
          .requiredMm,
      400,
    );
    // Siliceous is the row that moves: 300 at 2 h and 450 at 4 h.
    expect(
      columnDimensionCheck(leastMm: 300, kind: AggregateType.siliceous, fireHours: 2)
          .requiredMm,
      300,
    );
    expect(
      columnDimensionCheck(leastMm: 450, kind: AggregateType.siliceous, fireHours: 4)
          .requiredMm,
      450,
    );
    // 2.5 hours is not a column the table prints, so nothing is judged.
    final off = columnDimensionCheck(
      leastMm: 250,
      kind: AggregateType.carbonate,
      fireHours: 2.5,
    );
    expect(off.requiredMm, 0);
    expect(off.line, contains('لا يطبع عمودًا'));
  });

  test('carbonate still gets its own 250 and siliceous its 300', () {
    expect(
      columnDimensionCheck(
        leastMm: 250,
        kind: AggregateType.carbonate,
        fireHours: 2,
      ).requiredMm,
      250,
    );
    expect(
      columnDimensionCheck(
        leastMm: 300,
        kind: AggregateType.siliceous,
        fireHours: 2,
      ).requiredMm,
      300,
    );
  });

  group('جدول ٢-٢٩، ص.٢-٤١: الحوائط', () {
    // Three ratio rows and one cover row, 30 minutes to 4 hours. Read off the
    // print, and the workbook's Walls block matches it cell for cell.
    test('the three rows, all six periods', () {
      const hours = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];
      final under04 = [
        for (final h in hours) wallFireRow(ratioPercent: 0.3, fireHours: h)!,
      ];
      expect([for (final r in under04) r.thicknessMm], [150, 150, 200, 0, 0, 0]);
      expect([for (final r in under04) r.allowed],
          [true, true, true, false, false, false]);

      final mid = [
        for (final h in hours) wallFireRow(ratioPercent: 0.7, fireHours: h)!,
      ];
      expect([for (final r in mid) r.thicknessMm], [150, 150, 150, 200, 250, 250]);
      expect([for (final r in mid) r.allowed], List.filled(6, true));

      final over = [
        for (final h in hours) wallFireRow(ratioPercent: 1.5, fireHours: h)!,
      ];
      expect([for (final r in over) r.thicknessMm], [150, 150, 150, 150, 250, 250]);

      // One cover row for every ratio.
      expect([for (final r in over) r.coverMm], [20, 20, 25, 25, 30, 30]);
      expect([for (final r in mid) r.coverMm], [20, 20, 25, 25, 30, 30]);
    });

    test('a period the table does not print claims nothing', () {
      expect(wallFireRow(ratioPercent: 0.7, fireHours: 2.5), isNull);
    });

    test('the wall is no longer a review', () {
      expect(
        fireEffectOf(AggregateType.carbonate, AggregateMember.wall).state,
        CheckState.pass,
      );
    });
  });
}
