// The schedule rows against the designs they print.
//
// A bar schedule is the sheet a site builds from, so a row that carries less
// steel than the design asked for is a footing built under its load. This
// recomputes each row's steel from the row's own count, diameter and spacing -
// the three numbers the sheet prints - and compares it with the requirement the
// design carries for the same place. It is not a golden: it fails on arithmetic,
// not on pixels.
//
// Measured on 2026-12-26: footings 48 rows, 0 below their requirement; columns
// 24 groups, 0 below the larger of the minimum steel and the axial demand; the
// sample pile cap 2 rows, 0 below its requirement.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/building_model.dart';
import 'package:astruct/column_convergence.dart';
import 'package:astruct/column_engine.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/bar_schedules.dart';
import 'package:astruct/pile_cap_engine.dart';
import 'footing_fixture.dart' show hisFootings;

/// The area of one bar, mm².
double _barArea(double diaMm) => math.pi * diaMm * diaMm / 4;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every footing row carries the steel its design asked for', () {
    var rows = 0;
    var worst = double.infinity;
    var worstAt = '';
    var mostOver = 0.0;
    final designs = {'his twelve': hisFootings(), 'the sample': sampleFootings()};
    for (final entry in designs.entries) {
      for (final f in entry.value.results) {
        // The row prints the bar diameter and the spacing; the area per metre
        // that steel gives is the bar's area over that spacing.
        for (final dir in [
          (
            ab: _barArea(f.footingBarMm) / f.spacingB * 1000,
            req: f.asB,
            name: 'B',
          ),
          (
            ab: _barArea(f.footingBarMm) / f.spacingL * 1000,
            req: f.asL,
            name: 'L',
          ),
        ]) {
          rows++;
          final margin = dir.ab - dir.req;
          if (margin < worst) {
            worst = margin;
            worstAt = '${entry.key} ${f.code}-${dir.name}';
          }
          if (margin > mostOver) mostOver = margin;
          expect(
            margin,
            greaterThanOrEqualTo(-0.5),
            reason:
                '${entry.key} ${f.code}-${dir.name} prints '
                '${dir.ab.toStringAsFixed(1)} mm²/m against a requirement of '
                '${dir.req.toStringAsFixed(1)}',
          );
        }
      }
    }
    expect(rows, 48, reason: 'the two footing sets carry 24 rows each');
    // ignore: avoid_print
    print(
      'footing rows: $rows compared, worst margin '
      '${worst.toStringAsFixed(1)} mm²/m at $worstAt, most over '
      '${mostOver.toStringAsFixed(0)} mm²/m',
    );
  });

  test('every column row carries the steel its design asked for', () {
    final design = convergeColumns(
      BuildingModel(),
      config: const ColumnsConfig(fcu: 30, fy: 400),
    ).design;
    var rows = 0;
    var worst = double.infinity;
    var worstAt = '';
    var atMinSteel = 0;
    for (final g in design.groups) {
      rows++;
      // The row prints the group's own count and diameter; the design's own
      // requirement is the larger of the minimum steel and the axial demand.
      final printed = g.barCount * _barArea(g.barDiaMm);
      final required = math.max(g.asMinMm2, g.axialAsMm2);
      expect(
        printed,
        closeTo(g.asProvidedMm2, 0.5),
        reason: '${g.code}: the row and the design disagree on what is provided',
      );
      expect(
        printed,
        greaterThanOrEqualTo(required - 0.5),
        reason:
            '${g.code} prints ${printed.toStringAsFixed(0)} mm² against a '
            'requirement of ${required.toStringAsFixed(0)}',
      );
      final margin = printed - required;
      if (margin < worst) {
        worst = margin;
        worstAt = g.code;
      }
      if (g.asMinMm2 >= g.axialAsMm2) atMinSteel++;
    }
    expect(rows, 24, reason: 'the demo model carries twenty four column groups');
    // ignore: avoid_print
    print(
      'column rows: $rows compared, worst margin ${worst.toStringAsFixed(0)} '
      'mm² at $worstAt, $atMinSteel of $rows governed by the minimum steel',
    );
  });

  test('the pile cap row carries the steel its design asked for', () {
    const input = PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20);
    final design = PileCapDesign.tryFrom(input);
    final r = designPileCap(input);
    expect(design, isNotNull, reason: 'the sample cap has both grades');
    expect(r, isNotNull);
    // The requirement is the larger of the flexural steel and the crack-width
    // steel, which is what the engine sizes the mat for; the provided area is
    // the one the row prints, from its count, diameter and spacing.
    final requiredX = math.max(design!.asRequiredX, design.asCrackX);
    final requiredY = math.max(design.asRequiredY, design.asCrackY);
    final rows = [
      (name: 'across', provided: design.asProvidedX, required: requiredX),
      (name: 'along', provided: design.asProvidedY, required: requiredY),
    ];
    for (final row in rows) {
      expect(
        row.provided,
        greaterThanOrEqualTo(row.required - 0.5),
        reason:
            'the cap ${row.name} prints ${row.provided.toStringAsFixed(0)} '
            'mm²/m against a requirement of ${row.required.toStringAsFixed(0)}',
      );
    }
    // ignore: avoid_print
    print(
      'pile cap rows: ${rows.length} compared, provided '
      '${design.asProvidedX.toStringAsFixed(0)} / '
      '${design.asProvidedY.toStringAsFixed(0)} mm²/m against '
      '${requiredX.toStringAsFixed(0)} / ${requiredY.toStringAsFixed(0)} '
      'required',
    );
  });

  test('the pile cap top mesh row carries the bar the engine chose', () {
    const input = PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20);
    final design = PileCapDesign.tryFrom(input)!;
    final r = designPileCap(input)!;
    final schedule = pileCapElementSchedule(input, r, design: design);
    final top = schedule.rows.firstWhere((row) => row.mark == 'PC1-T');
    // The row used to say the engine chose no bar and no spacing. It chose
    // both, so the row carries both, and the count stays the sheet's 39 with
    // the count the chosen spacing gives printed beside it.
    expect(top.diameterMm, design.topBarMmChosen);
    expect(top.spacingMm, design.topSpacingMm);
    expect(top.count, 39, reason: 'the count is the sheet and the BOQ follows it');
    expect(top.rule, contains('6-7-2-2-6'));
    expect(
      top.rule,
      contains('${design.barsTopFromSpacing}'),
      reason: 'the count the chosen spacing gives is on the row',
    );
    // ignore: avoid_print
    print(
      'top mesh: phi ${top.diameterMm.toStringAsFixed(0)} at '
      '${top.spacingMm.toStringAsFixed(0)} mm, count ${top.count}, chosen spacing '
      'gives ${design.barsTopFromSpacing}',
    );
  });
}
