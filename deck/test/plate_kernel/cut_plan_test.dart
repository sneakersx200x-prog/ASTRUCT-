import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/src/bbs/cut_plan.dart';

// The cut plan: stock lengths are an input, the waste is printed per stock
// length, and a piece longer than the longest bar is named rather than cut.
void main() {
  test('a 9.50 m bar comes out of 12 m stock with no splice and 2.50 m offcut', () {
    final plan = CutPlan.of(const [
      CutItem(mark: 'C1-M', diameterMm: 16, lengthMm: 9500, count: 8),
    ]);
    final p = plan.byDiameter.single;
    expect(p.stockMm, 12000, reason: '9.50 m does not come from 6 m stock');
    expect(p.bars.length, 8);
    expect(p.wasteMm, closeTo(8 * 2500, 1e-9));
    // ignore: avoid_print
    print('CUT 16mm: ${p.bars.length} bars of ${p.stockMm} mm, waste '
        '${p.wasteMm.toStringAsFixed(0)} mm '
        '(${(p.wasteFraction * 100).toStringAsFixed(1)}%)');
  });

  test('two 5 m pieces waste the same either way, so the plan uses fewer bars', () {
    final plan = CutPlan.of(const [
      CutItem(mark: 'X', diameterMm: 12, lengthMm: 5000, count: 10),
    ]);
    final p = plan.byDiameter.single;
    // 12 m: two pieces a bar, 5 bars, 2 m offcut each = 10 m.
    // 6 m: one piece a bar, 10 bars, 1 m offcut each = 10 m.
    expect(p.wasteMm, closeTo(10000, 1e-9));
    expect(p.stockMm, 12000);
    expect(p.bars.length, 5);
    // ignore: avoid_print
    print('CUT 12mm: ${p.bars.length} bars of ${p.stockMm} mm, waste '
        '${p.wasteMm.toStringAsFixed(0)} mm');
  });

  test('a bar longer than the longest stock is named, not cut', () {
    final plan = CutPlan.of(const [
      CutItem(mark: 'LONG', diameterMm: 20, lengthMm: 13000, count: 2),
    ]);
    expect(plan.byDiameter, isEmpty);
    expect(plan.unusable.single, contains('LONG'));
    expect(plan.unusable.single, contains('longer than the longest stock'));
    // ignore: avoid_print
    print('CUT unusable: ${plan.unusable.single}');
  });

  test('both stock lengths are tried, and the one taken is marked', () {
    final plan = CutPlan.of(const [
      CutItem(mark: 'S', diameterMm: 10, lengthMm: 2900, count: 12),
    ]);
    for (final o in plan.options) {
      // ignore: avoid_print
      print('OPTION ${o.diameterMm}mm stock ${o.stockMm}: ${o.bars} bars, waste '
          '${o.wasteMm.toStringAsFixed(0)} mm'
          '${o.chosen ? "  <- taken" : ""}');
    }
    expect(plan.options.length, 2, reason: '6 m and 12 m are both tried');
    expect(plan.options.where((o) => o.chosen).length, 1);
  });

  test('the waste is the sum of the offcuts, not a percentage of nothing', () {
    final plan = CutPlan.of(const [
      CutItem(mark: 'A', diameterMm: 16, lengthMm: 9500, count: 8),
      CutItem(mark: 'B', diameterMm: 8, lengthMm: 1848, count: 64),
      CutItem(mark: 'C', diameterMm: 8, lengthMm: 1304, count: 64),
    ]);
    expect(plan.byDiameter.length, 2);
    for (final p in plan.byDiameter) {
      expect(p.wasteMm, closeTo(p.stockTotalMm - p.usedMm, 1e-9));
      // ignore: avoid_print
      print('CUT ${p.diameterMm}mm: ${p.bars.length} bars '
          '${p.stockMm} mm, ${p.pieceCount} pieces, waste '
          '${p.wasteMm.toStringAsFixed(0)} mm '
          '(${(p.wasteFraction * 100).toStringAsFixed(1)}%)');
    }
    expect(plan.wasteMm, closeTo(plan.stockTotalMm - plan.usedMm, 1e-9));
  });
}
