// The solid slab's minimum steel, at the grade where the old copy was wrong.
//
// designOneWayPanel carried its own four-term list. For fy <= 280 it took
// 0.6 / f_y, which is 0.2142 % at 280 - under the 0.25 % the page prints for
// ordinary mild steel, and the exact mistake the printed floor exists to
// prevent: at 240 the two coincide (0.6/240 = 0.25 %), so the ratio looks
// right at the one grade where it is checked and is short everywhere above it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';

void main() {
  test('fy 280 at 200 mm is 500 mm2/m, not 428.6', () {
    final panel = designOneWayPanel(
      spanM: 3,
      otherSpanM: 10,
      wu: 1.0,
      fcu: 30,
      fy: 280,
      thickness: 200,
      cover: 25,
      barDiameter: 12,
      continuity: 0,
    );
    expect(panel.asMinPerMetreMm2, closeTo(0.0025 * 1000 * 200, 1e-6));
    expect(panel.asMinPerMetreMm2, closeTo(500, 1e-6));
    // What the list computed before: the ratio 0.6/280 on the gross section.
    expect(0.6 * 1000 * 200 / 280, closeTo(428.571, 0.001));
    expect(panel.asPos, closeTo(500, 1e-6));
  });

  test('fy 420 at f_cu 40: 0.18 %, the deformed floor', () {
    final panel = designOneWayPanel(
      spanM: 3,
      otherSpanM: 10,
      wu: 1.0,
      fcu: 40,
      fy: 420,
      thickness: 200,
      cover: 25,
      barDiameter: 12,
      continuity: 0,
    );
    expect(panel.asMinPerMetreMm2, closeTo(0.0018 * 1000 * 200, 1e-6));
  });
}
