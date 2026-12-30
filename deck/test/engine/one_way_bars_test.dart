// The one-way panel hands out a bar, not an area.
//
// It carried asPos and asNeg and stopped: the schedule had no diameter and no
// spacing to print, the drawing had nothing to draw, and a spacing check had
// nothing to read. A solid slab designed to an area with no bar is steel that
// is not on the drawing.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

PanelResult _panel({double spanM = 4.2, int continuity = 2}) => designOneWayPanel(
  spanM: spanM,
  otherSpanM: 9.0,
  wu: 12.0,
  fcu: 30,
  fy: 400,
  thickness: 140,
  cover: 20,
  barDiameter: 10,
  continuity: continuity,
  liveKnm2: 3.0,
  waiverRow: DeflectionTableRow.solid,
  teeFactor: 1.0,
);

void main() {
  test('a one-way panel chooses its bars, and each one covers its area', () {
    final PanelResult d = _panel();
    expect(d.applicable, isTrue, reason: d.note);
    final List<BarLine> bars = d.bars;
    expect(bars, isNotEmpty, reason: 'a designed panel with no bar on it');
    // Bottom steel is always there; the top over the support is there for a
    // continuous panel.
    expect(bars.length, 2, reason: 'continuous at both ends: bottom and top');
    expect(bars[0].providedMm2, greaterThanOrEqualTo(d.asPos - 1e-6));
    expect(bars[1].providedMm2, greaterThanOrEqualTo(d.asNeg - 1e-6));
    for (final BarLine b in bars) {
      // cl 6-2-1-2-3 item 4: the widest spacing in the moment regions.
      expect(b.spacingMm, lessThanOrEqualTo(200 + 1e-9));
      expect(b.spacingMm, greaterThan(0));
      expect(b.diameter, greaterThan(0));
      expect(b.call, contains('@'));
    }
    expect(d.barRefusal, isNull);
  });

  test('a simply supported panel has bottom steel only', () {
    final PanelResult d = _panel(continuity: 0);
    expect(d.applicable, isTrue, reason: d.note);
    expect(d.asNeg, 0);
    expect(d.bars.length, 1);
  });
}
