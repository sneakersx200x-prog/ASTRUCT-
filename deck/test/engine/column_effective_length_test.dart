// ECP 203-2025, cl 1-5-4-6, printed p.6-45: the effective length H0 of a
// column is its clear height times a ratio, and the ratio comes from table 6-1
// (braced) or table 6-2 (unbraced), read by the end case at the top and at the
// bottom.
//
// The engine carried 1.2 as a constant, on every column, in every building.
// 1.2 is not a ratio table 6-1 prints for a braced building at all: it is
// table 6-2's (1,1), the loosest of the three cells a braced building can be
// in. A braced column at (1,1) takes 0.75 and was given 1.2 - 60 % more H0 than
// the paper prints, which is waste. An unbraced column at (4,1) takes 2.20 and
// was given 1.2 - 45 % less H0 than the paper prints, which is a slenderness
// below the real one. These tests are the table, cell by cell, and the refusal
// for the three cells the page prints as a dash.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

EffectiveLength _ratio({
  required bool braced,
  required ColumnEndCase top,
  required ColumnEndCase bottom,
}) => effectiveLengthRatio(braced: braced, top: top, bottom: bottom);

ColumnsDesign _design({
  ColumnEndCase? top = ColumnEndCase.one,
  ColumnEndCase? bottom = ColumnEndCase.one,
  double reactionKN = 2000,
}) => ColumnsDesign(
  ColumnsConfig(
    fcu: 30,
    fy: 400,
    nFloors: 5,
    brace: BraceState.unbraced,
    topEndCase: top,
    bottomEndCase: bottom,
  ),
  [
    ColumnLocation(
      id: 1,
      type: ColumnType.interior,
      reactionKN: reactionKN,
        deadKN: null,
      mxKNm: 300,
      myKNm: 150,
    ),
  ],
);

void main() {
  test('table 6-1, braced buildings, nine cells', () {
    // Row = top end case, column = bottom end case, printed on p.6-45.
    expect(_ratio(braced: true, top: ColumnEndCase.one, bottom: ColumnEndCase.one).ratio, 0.75);
    expect(_ratio(braced: true, top: ColumnEndCase.one, bottom: ColumnEndCase.two).ratio, 0.80);
    expect(_ratio(braced: true, top: ColumnEndCase.one, bottom: ColumnEndCase.three).ratio, 0.90);
    expect(_ratio(braced: true, top: ColumnEndCase.two, bottom: ColumnEndCase.one).ratio, 0.80);
    expect(_ratio(braced: true, top: ColumnEndCase.two, bottom: ColumnEndCase.two).ratio, 0.85);
    expect(_ratio(braced: true, top: ColumnEndCase.two, bottom: ColumnEndCase.three).ratio, 0.95);
    expect(_ratio(braced: true, top: ColumnEndCase.three, bottom: ColumnEndCase.one).ratio, 0.90);
    expect(_ratio(braced: true, top: ColumnEndCase.three, bottom: ColumnEndCase.two).ratio, 0.95);
    expect(_ratio(braced: true, top: ColumnEndCase.three, bottom: ColumnEndCase.three).ratio, 1.00);
  });

  test('table 6-2, unbraced buildings, the nine printed cells', () {
    expect(_ratio(braced: false, top: ColumnEndCase.one, bottom: ColumnEndCase.one).ratio, 1.20);
    expect(_ratio(braced: false, top: ColumnEndCase.one, bottom: ColumnEndCase.two).ratio, 1.30);
    expect(_ratio(braced: false, top: ColumnEndCase.one, bottom: ColumnEndCase.three).ratio, 1.60);
    expect(_ratio(braced: false, top: ColumnEndCase.two, bottom: ColumnEndCase.one).ratio, 1.30);
    expect(_ratio(braced: false, top: ColumnEndCase.two, bottom: ColumnEndCase.two).ratio, 1.50);
    expect(_ratio(braced: false, top: ColumnEndCase.two, bottom: ColumnEndCase.three).ratio, 1.80);
    expect(_ratio(braced: false, top: ColumnEndCase.three, bottom: ColumnEndCase.one).ratio, 1.60);
    expect(_ratio(braced: false, top: ColumnEndCase.three, bottom: ColumnEndCase.two).ratio, 1.80);
    expect(_ratio(braced: false, top: ColumnEndCase.four, bottom: ColumnEndCase.one).ratio, 2.20);
  });

  test('a dash is not a number: the pair goes to the general route', () {
    // top 3 with bottom 3, top 4 with bottom 2, top 4 with bottom 3.
    //
    // The dash is the page saying this pair is not in the table - and the same
    // page prints Eq [6-33a] for it. With no alpha stated the column still has
    // no H0, but the sentence now names the alpha it is waiting for instead of
    // claiming the building is outside the tables' range.
    for (final pair in [
      (ColumnEndCase.three, ColumnEndCase.three),
      (ColumnEndCase.four, ColumnEndCase.two),
      (ColumnEndCase.four, ColumnEndCase.three),
    ]) {
      final e = _ratio(braced: false, top: pair.$1, bottom: pair.$2);
      expect(e.ok, isFalse, reason: 'top ${pair.$1.number} bottom ${pair.$2.number}');
      expect(e.refusalKey, kEffectiveLengthGeneralNoAlpha);
      final withAlpha = effectiveLengthRatio(
        braced: false,
        top: pair.$1,
        bottom: pair.$2,
        alphaTop: 2,
        alphaBottom: 3,
      );
      // Unbraced, so the route is 6-34: 1.0 + 0.15 (2 + 3) = 1.75, and
      // 2.0 + 0.3 (2) = 2.60. The smaller is 1.75.
      expect(withAlpha.ratio, closeTo(1.75, 1e-12),
          reason: 'top ${pair.$1.number} bottom ${pair.$2.number}: 6-34a');
    }
  });

  test('a case-4 end is not in table 6-1, and the general route is used', () {
    // Table 6-1 stops at case 3, so a case-4 top has no cell there; the page
    // prints Eq [6-33a] for it, and the ratio comes from that. With no alpha
    // the refusal names alpha, which is the question the engineer can answer.
    final top = _ratio(braced: true, top: ColumnEndCase.four, bottom: ColumnEndCase.one);
    expect(top.ok, isFalse);
    expect(top.refusalKey, kEffectiveLengthGeneralNoAlpha);
    for (final braced in [true, false]) {
      final bottom =
          _ratio(braced: braced, top: ColumnEndCase.one, bottom: ColumnEndCase.four);
      expect(bottom.ok, isFalse);
      expect(bottom.refusalKey, kEffectiveLengthGeneralNoAlpha);
    }
  });

  test('ends nobody stated have no ratio at all', () {
    final e = effectiveLengthRatio(braced: true, top: null, bottom: null);
    expect(e.ok, isFalse);
    expect(e.refusalKey, kEffectiveLengthUnstated);
  });

  test('1.2 was table 6-2 (1,1), and no braced cell is 1.2', () {
    final cell = _ratio(braced: false, top: ColumnEndCase.one, bottom: ColumnEndCase.one);
    expect(cell.ratio, 1.2);
    // 1.2 on a braced column: 1.2 / 0.75 = 1.60, so 60 % more H0 than printed.
    final braced = _ratio(braced: true, top: ColumnEndCase.one, bottom: ColumnEndCase.one);
    expect(1.2 / braced.ratio!, closeTo(1.60, 1e-9));
    // And 1.2 on the loosest unbraced cell: 2.20 / 1.2 = 1.833, so 45.5 % less.
    final loose = _ratio(braced: false, top: ColumnEndCase.four, bottom: ColumnEndCase.one);
    expect(loose.ratio! / 1.2, closeTo(1.8333333, 1e-6));
  });

  test('the ratio names the table and the pair it came from', () {
    final e = _ratio(braced: true, top: ColumnEndCase.two, bottom: ColumnEndCase.three);
    expect(e.source, kEffectiveLengthTableBraced);
    expect(e.topCase, ColumnEndCase.two);
    expect(e.bottomCase, ColumnEndCase.three);
    final u = _ratio(braced: false, top: ColumnEndCase.four, bottom: ColumnEndCase.one);
    expect(u.source, kEffectiveLengthTableUnbraced);
  });

  test('a longer effective length is a slenderer column, in the design itself', () {
    final short = _design();
    final long = _design(top: ColumnEndCase.four);
    expect(short.groups, isNotEmpty);
    expect(long.groups, isNotEmpty);
    // lam = H0/H x clear x 1000, and clear is the same column in both:
    // the ratio of the two lambda values is the ratio of the two cells,
    // 2.20 / 1.20 = 1.8333, unless the section grew under it.
    expect(long.groups.first.lambda, greaterThan(short.groups.first.lambda));
    expect(short.config.effectiveLength.ratio, 1.20);
    expect(long.config.effectiveLength.ratio, 2.20);
  });

  test('no stated ends, no design: the columns come back empty and say why', () {
    final d = _design(top: null, bottom: null);
    expect(d.groups, isEmpty);
    expect(d.effectiveLengthRefused, isTrue);
    expect(d.effectiveLength.refusalKey, kEffectiveLengthUnstated);
  });
}
