// The support moment is checked, and an uncomputable steel area is not printed
// as a number. Both were missing: M- was computed, printed and turned into As-,
// and nothing compared it with the limit. Past the section's capacity,
// flexureAs returns infinity, and the sheet printed that as an area with a bar
// spacing derived from it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';

PanelResult _panel({required double mNeg, required double asNeg}) =>
    PanelResult(
      spanM: 5.0,
      ratio: 1.0,
      applicable: true,
      note: '',
      mPos: 10,
      mNeg: mNeg,
      asPos: 240,
      asNeg: asNeg,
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
    );

void main() {
  test('a support moment within the limit passes the hogging check', () {
    final p = _panel(mNeg: 30, asNeg: 240);
    expect(p.flexureHogOk, isTrue);
    expect(p.steelFinite, isTrue);
  });

  test('a support moment over the limit fails it', () {
    final p = _panel(mNeg: 55, asNeg: 900);
    expect(p.flexureHogOk, isFalse);
  });

  test('an infinite steel area is reported as uncomputable, not as a number',
      () {
    // What flexureAs returns when the discriminant runs out.
    final p = _panel(mNeg: 400, asNeg: double.infinity);
    expect(p.flexureHogOk, isFalse);
    expect(p.steelFinite, isFalse);
  });
}
