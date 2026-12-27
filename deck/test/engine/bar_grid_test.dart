// The spacing grid is an argument, and there are only two of them.
//
// A spacing rounded up puts less steel in the section than the design asked for,
// so every spacing rounds down - but it used to round down to whichever grid the
// file happened to have typed into it: 25 mm in the schedules, 5 mm in the
// footing engine and in the stair's detailing. Two silent copies of one rule.
// Now the grid is named at the call site, and this test is what keeps a third
// copy from appearing: a literal `/ 25).floor() * 25` in any other file fails.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/bar_spacing.dart';

void main() {
  test('there are two grids, and they are the two the app uses', () {
    expect(BarGrid.values.length, 2);
    expect(BarGrid.setout25.mm, 25);
    expect(BarGrid.practice5.mm, 5);
  });

  test('a spacing rounds down to its own grid, never up', () {
    // 111 mm is what phi 8 gives for 452 mm2/m. On the 25 mm grid it becomes
    // 100 (more steel than asked), never 125 (eleven per cent short).
    expect(roundDownToGrid(111, BarGrid.setout25), 100);
    expect(roundDownToGrid(111, BarGrid.practice5), 110);
    expect(roundDownToGrid(49, BarGrid.setout25), 25);
    expect(roundDownToGrid(49, BarGrid.practice5), 45);
    expect(roundDownToGrid(25, BarGrid.setout25), 25);
    expect(roundDownToGrid(200, BarGrid.practice5), 200);

    // The same rule on the two real calls: whatever the grid, the area the
    // spacing carries is at least the area it was chosen for.
    for (final grid in BarGrid.values) {
      for (final area in [85.0, 255.0, 452.0, 565.0, 1200.0]) {
        final s = spacingFor(area, 12, capMm: 300, grid: grid);
        expect(s % grid.mm, 0, reason: 'not on the ${grid.mm} mm grid: $s');
        expect(providedMm2PerM(12, s) + 1e-9, greaterThanOrEqualTo(area),
            reason: 'grid ${grid.mm}, area $area, spacing $s');
      }
    }
  });

  test('no file outside bar_spacing.dart rounds a spacing to 5 or 25 mm', () {
    // The literal forms this guard knows how to see. A third grid, or a copy of
    // one of these two, matches one of them and is named by file.
    final gridArithmetic = RegExp(
      r'/\s*(5|25)\s*\)\s*\.\s*(floor|floorToDouble|round|ceil)\(\)\s*\*\s*(5|25)',
    );
    final offenders = <String>[];
    for (final e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('input/tools/bar_spacing.dart')) continue;
      final lines = e.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (gridArithmetic.hasMatch(lines[i])) {
          offenders.add('${e.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'a spacing grid outside bar_spacing.dart, in: $offenders');
  });
}
