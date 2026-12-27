// The two decisions a slab panel's design hangs on, each held on the boundary
// where it is invisible: which method a panel is designed by, and the widest
// spacing a slab bar may be called at.
//
// The method: cl 4-3-1-3, a panel is two-way while the long span does not
// exceed twice the short one. "Does not exceed" is <=, so a panel at exactly
// 2.0 is two-way. The comparison was a strict `<`, and a panel at exactly 2.0
// fell to the one-way side without anything on screen saying which method ran.
//
// The spacing: cl 6-2-1-2-3, 200 mm for the main steel of a solid slab. A panel
// asking for an area that would want 250 mm is called at 200 and provides more
// than it needs.
//
// The refusal: a panel whose steel no bar of the schedule provides at a
// buildable spacing is refused with the three numbers, not called at the
// tightest spacing as if it could be built. The largest bar is T16, 201.06 mm2,
// and the tightest spacing is 75 mm, so the most the schedule provides is
// 1000 / 75 * 201.06 = 2680.83 mm2/m. A panel needing 3000 is 319.17 mm2 short.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

TwoWayDesign? _panel({required double shortSpan, required double longSpan}) =>
    designTwoWaySolid(
      shortSpan: shortSpan,
      longSpan: longSpan,
      thicknessOverrideMm: 200,
      fcu: 25,
      fy: 400,
      wuKnm2: 1.4 * 6 + 1.6 * 2,
      wDeadKnm2: 6,
      wLiveKnm2: 2,
      coverMm: 20,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
    );

void main() {
  test('a panel at exactly twice its short span is two-way', () {
    final d = _panel(shortSpan: 3, longSpan: 6)!;
    expect(d.ratio, 2.0);
    expect(d.twoWay, isTrue);
  });

  test('a panel past twice its short span is one-way', () {
    final d = _panel(shortSpan: 3, longSpan: 6.15)!;
    expect(d.ratio, greaterThan(2.0));
    expect(d.twoWay, isFalse);
  });

  test('no slab bar is called wider than the clause allows', () {
    // 300 mm2/m would want T10 at 250; the cap is 200 and 200 still provides
    // more than 300.
    final line = chooseBar(300).line!;
    expect(line.spacingMm, kSlabMaxSpacingMm);
    expect(kSlabMaxSpacingMm, 200);
    expect(line.providedMm2, greaterThanOrEqualTo(300));
    // A panel with no required area is not called at the old 250 either.
    expect(chooseBar(0).line!.spacingMm, kSlabMaxSpacingMm);
    for (final required in [0.0, 100.0, 300.0, 600.0, 1200.0, 2600.0]) {
      expect(
        chooseBar(required).line!.spacingMm,
        lessThanOrEqualTo(kSlabMaxSpacingMm),
        reason: 'required $required',
      );
    }
  });

  test('the schedule still reaches its tightest buildable spacing', () {
    // 2680 mm2/m is what T16 at 75 mm provides, and 75 is still allowed.
    final c = chooseBar(2680);
    expect(c.refused, isFalse);
    expect(c.line!.diameter, 16);
    expect(c.line!.spacingMm, kSlabMinSpacingMm);
  });

  test('a panel no bar can carry is refused with its three numbers', () {
    final c = chooseBar(3000);
    expect(c.refused, isTrue);
    expect(c.line, isNull);
    expect(c.requiredMm2, 3000);
    final most = 1000 / 75 * 3.141592653589793 * 16 * 16 / 4;
    expect(c.maxProvidedMm2, closeTo(most, 1e-6));
    expect(c.shortfallMm2, closeTo(3000 - most, 1e-6));
    expect(c.shortfallMm2, greaterThan(0));
  });

  test('a designed panel carries a refusal instead of an unbuildable bar', () {
    final d = _panel(shortSpan: 3, longSpan: 6)!;
    // A panel that can be built has four bars and no refusal.
    if (d.barRefusal == null) {
      expect(d.bars, hasLength(4));
      for (final b in d.bars) {
        expect(b.spacingMm, lessThanOrEqualTo(kSlabMaxSpacingMm));
        expect(b.spacingMm, greaterThanOrEqualTo(kSlabMinSpacingMm));
      }
    } else {
      expect(d.bars, isEmpty);
      expect(d.barRefusal!.shortfallMm2, greaterThan(0));
      expect(d.steelKgPerM2Provided, 0);
    }
  });
}
