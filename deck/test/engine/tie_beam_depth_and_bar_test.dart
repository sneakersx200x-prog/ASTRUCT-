// The bar and the effective depth are each the other's input.
//
// d is measured to the centre of the bar, and the bar is chosen from the steel
// the moment needs, which is computed from d. The engine used to choose the bar
// on d with no bar taken off it (h - cover - link = 442 on a 500 mm tie) and
// then report a design at that depth - a depth no bar drawn on the section sits
// at, and 8 mm more than the truth on a φ16. It now re-measures the depth to
// the bar it chose and chooses again, at most three passes.
//
// The case below is one where the two answers differ: on a 250 x 500 tie over
// 20 m the first pass needs six φ16, and at d measured to a φ16 the same
// moment needs more than six, so the bar moves up. Before the two passes the
// row read φ16 x 6.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';

TieBeamDesign _design({
  required double depthMm,
  required double clearM,
  double widthMm = 250,
}) {
  const double side = 1.0;
  final List<TieBeamPoint> points = <TieBeamPoint>[
    const TieBeamPoint(
      column: 'C1',
      i: 0,
      j: 0,
      xM: 0,
      yM: 0,
      footingWidthM: side,
      footingLengthM: side,
    ),
    TieBeamPoint(
      column: 'C2',
      i: 1,
      j: 0,
      xM: clearM + side,
      yM: 0,
      footingWidthM: side,
      footingLengthM: side,
    ),
  ];
  return designTieBeams(
    points,
    config: TieBeamConfig(
      widthMm: widthMm,
      depthMm: depthMm,
      fcu: 30,
      fy: 400,
    ),
  );
}

void main() {
  test('the bar is the one the depth was measured to', () {
    final TieBeamRun r = _design(depthMm: 500, clearM: 20).runs.first;
    // The bar chosen on d = h - c - link was six φ16. Measured to a φ16 the
    // demand no longer fits in six, and the design moves up a size.
    expect(r.barMm, 19, reason: 'the bar did not move to the one d is measured to');
    expect(r.barCount, 5);
    // The steel the row states covers the steel the design asked for: the
    // check is the value, not the sentence above it.
    final double provided = r.barCount * 3.14159265358979 * r.barMm * r.barMm / 4;
    expect(provided, greaterThanOrEqualTo(r.asPerFaceMm2));
  });

  test('a section the minimum governs settles on the bar it always had', () {
    // 250 x 500 over 6 m: its own weight alone, so cl 6-7-1's 0.15 % governs
    // and the bar never depended on the depth. The two passes must leave it
    // where the sheet's own tie sits.
    final TieBeamRun r = _design(depthMm: 500, clearM: 6).runs.first;
    expect(r.barMm, 12);
    expect(r.barCount, 2);
    expect(r.asPerFaceMm2, closeTo(187.5, 1e-9));
  });
}
