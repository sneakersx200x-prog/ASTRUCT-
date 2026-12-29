import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/claude/bar_schedule_table.dart';
import 'package:astruct/plate_kernel/src/bbs/bbs_from_kernel.dart';

BarRow _row(String mark, double dia, int count, double cut) => BarRow(
      mark: mark,
      diameterMm: dia,
      count: count,
      cutLengthMm: cut,
      shape: 'no code reference',
      bends: 0,
      element: 'C1',
    );

// The plan reads the kernel's rows; the mark is the kernel's mark.
void main() {
  test('the mark in the CSV is the kernel mark, not a new one', () {
    final csv = bbsCsvFromKernel([
      _row('7', 16, 8, 9500),
      _row('12', 8, 64, 1848),
    ]);
    final lines = csv.trim().split('\n');
    // ignore: avoid_print
    for (final l in lines) {
      print('KERNEL $l');
    }
    expect(lines[1].startsWith('7,16,'), isTrue);
    expect(lines[2].startsWith('12,8,'), isTrue);
  });

  test('the plan over kernel rows adds up to the same steel', () {
    final plan = cutPlanFromKernel([
      _row('7', 16, 8, 9500),
      _row('12', 8, 64, 1848),
    ]);
    for (final d in plan.byDiameter) {
      // ignore: avoid_print
      print('KERNEL ${d.diameterMm}mm: ${d.bars.length} bars of '
          '${d.stockMm}, waste ${d.wasteMm.toStringAsFixed(0)} mm');
    }
    final pieces = plan.byDiameter
        .expand((d) => d.bars)
        .expand((b) => b.pieces)
        .fold<double>(0, (a, p) => a + p);
    expect(pieces, closeTo(8 * 9500 + 64 * 1848, 1e-6));
  });
}
