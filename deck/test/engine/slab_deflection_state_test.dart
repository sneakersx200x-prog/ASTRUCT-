// The sheet's verdict has to know the difference between a deflection that was
// waived and one that was never computed. Before this, both printed SAFE.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/results/slab_deflection_state.dart';

PanelResult _panel({required bool waiver}) => PanelResult(
      spanM: 5.0,
      ratio: 1.0,
      applicable: true,
      note: '',
      mPos: 10,
      mNeg: 8,
      asPos: 240,
      asNeg: 240,
      asMinPerMetreMm2: 240,
      muLim: 40,
      q: 0.4,
      qcu: 0.7,
      minThickness: const SlabMinThickness(
        requiredMm: 125,
        ratioMm: 125,
        absoluteMm: 80,
        twoWay: false,
        continuity: 1,
      ),
      thickness: 140,
      waiverApplies: waiver,
      waiverRequiredMm: 130,
    );

void main() {
  test('no waiver and no calculation: not computed, never SAFE', () {
    final p = _panel(waiver: false);
    expect(p.deflectionState, SlabDeflectionState.notComputed);
    expect(p.deflectionLine, contains('not computed'));
  });

  test('a waiver is exempt, and says the thickness is why', () {
    final p = _panel(waiver: true);
    expect(p.deflectionState, SlabDeflectionState.exempt);
    expect(p.deflectionLine, contains('waived'));
    expect(p.deflectionLine, contains('table 4-10'));
  });

  test('the two states do not print the same line', () {
    expect(_panel(waiver: false).deflectionLine,
        isNot(_panel(waiver: true).deflectionLine));
  });
}
