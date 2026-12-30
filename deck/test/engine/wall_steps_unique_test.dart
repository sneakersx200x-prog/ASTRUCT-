// One row per step, and the bars printed once.
//
// The walls engine builds its rows as a list, and a merge that kept both the old
// detail inside step 9 and the new detail rows printed the same arrangement
// twice on the engineer's page - with the suite green, because nothing counted.
// Counting is what this file does: every key appears once, and the two detail
// rows are the only place a bar call is printed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/walls_engine.dart' as guide;

guide.WallInput _wall({bool? seismic = false}) => guide.WallInput(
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

void main() {
  test('no step key is printed twice', () {
    for (final seismic in <bool?>[false, true, null]) {
      final steps = guide.WallsEngine.run(_wall(seismic: seismic));
      final counts = <String, int>{};
      for (final s in steps) {
        counts[s.key] = (counts[s.key] ?? 0) + 1;
      }
      final twice = counts.entries.where((e) => e.value > 1).toList();
      expect(twice, isEmpty,
          reason: 'a step key is printed more than once: $twice');
    }
  });

  test('the bar call is printed by the detail rows and nowhere else', () {
    final steps = guide.WallsEngine.run(_wall());
    final call = 'T10@250';
    final printing = steps
        .where((s) => (s.value ?? s.reason ?? '').contains(call))
        .map((s) => s.key)
        .toList();
    expect(printing, ['vertical_bars']);
    final horizontal = steps
        .where((s) => (s.value ?? s.reason ?? '').contains('T8@150'))
        .map((s) => s.key)
        .toList();
    expect(horizontal, ['horizontal_bars']);
  });

  test('the seismic bar rows compare the arrangement instead of repeating it', () {
    final steps = guide.WallsEngine.run(_wall());
    final vBar = steps.firstWhere((s) => s.key == 'seismic_vertical_bar');
    expect(vBar.value, contains('6-8-3-3-1-ب'));
    expect(vBar.value, contains('vertical detail row'));
  });
}
