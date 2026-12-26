// 6-8-3-7, by hand.
//
// The clause divides the member by l_n/h and the two ends of that ratio are two
// different members. The numbers below are worked by hand in each test and the
// expectation is the hand figure, not the engine's own output copied back.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/coupling_beam_engine.dart';

CouplingBeamInput beam({
  double clearSpan = 1000,
  double depth = 400,
  double width = 250,
  double? bar,
  int? bars,
  double? d,
  double angle = 45,
}) => CouplingBeamInput(
  clearSpanMm: clearSpan,
  totalDepthMm: depth,
  widthMm: width,
  fcu: 30,
  fy: 400,
  diagonalBarDiameterMm: bar,
  diagonalBarsPerSet: bars,
  effectiveDepthMm: d,
  diagonalAngleDeg: angle,
);

void main() {
  test('l_n/h at 4 is the ordinary route, and nothing is computed twice', () {
    final r = couplingBeam(beam(clearSpan: 1600, depth: 400));
    expect(r.ratio, closeTo(4.0, 1e-9));
    expect(r.route, CouplingRoute.ordinary);
    expect(r.qU, isNull);
    expect(r.notes.first, contains('6-1-3-8-2'));
  });

  test('l_n/h at 2 is the diagonal route', () {
    // 6T16 at 45 degrees: A_sd = 1206.37 mm2, q_u = 6.783 N/mm2, over the
    // 3.1305 limit - so the route is right and the member is still not a design.
    final r = couplingBeam(
      beam(clearSpan: 800, depth: 400, bar: 16, bars: 6, d: 350),
    );
    expect(r.ratio, closeTo(2.0, 1e-9));
    expect(r.route, CouplingRoute.diagonals);
    expect(r.computed, isFalse);
  });

  test('a member inside the limit is computed', () {
    // 4T16 at 45 degrees but a deeper web: d = 600 mm takes q_u to 2.638
    // against the same 3.1305 limit, so this one passes.
    final r = couplingBeam(
      beam(clearSpan: 800, depth: 650, bar: 16, bars: 4, d: 600),
    );
    expect(r.qU, closeTo(2.638, 0.005));
    expect(r.limitBinds, isFalse);
    expect(r.computed, isTrue);
  });

  test('between 2 and 4 the clause allows either, and says so', () {
    final r = couplingBeam(beam(clearSpan: 1000, depth: 400, bar: 16, bars: 4, d: 350));
    expect(r.route, CouplingRoute.either);
    expect(r.notes.first, contains('between 2 and 4'));
  });

  test('eq 6-66 by hand: four T16, b 250, d 350, 45 degrees', () {
    // A_sd = 4 x pi x 16^2/4 = 804.25 mm2
    // q_u  = (2 x 804.25) / (250 x 350) x (400 / 1.15) x sin 45
    //      = 0.018383 x 347.826 x 0.707107 = 4.522 N/mm2
    // limit = 0.7 x sqrt(30 / 1.5) = 0.7 x 4.47214 = 3.1305 N/mm2
    final r = couplingBeam(beam(clearSpan: 800, depth: 400, bar: 16, bars: 4, d: 350));
    expect(r.oneSetAreaMm2, closeTo(804.25, 0.01));
    expect(r.qU, closeTo(4.522, 0.005));
    expect(r.limit, closeTo(3.1305, 0.0005));
    // The limit governs, so this is not a design: the number is printed with
    // its failure and the member is not computed. The engine does not pick a
    // bigger bar on the engineer's behalf.
    expect(r.limitBinds, isTrue);
    expect(r.computed, isFalse);
    expect(r.stops.any((s) => s.contains('eq [6-66] is exceeded')), isTrue);
    // The way out, computed from the same equation: d >= 505.5 mm with this
    // steel (2 x 804.25 x 347.826 x 0.7071 / (250 x 3.1305)), or at most
    // 556.9 mm2 in a set at d = 350 - 2.8 bars of T16, under the clause's four.
    final stop = r.stops.firstWhere((s) => s.contains('eq [6-66] is exceeded'));
    // Hand: 1608.49 x 347.826 x 0.70711 / (250 x 3.1305) = 505.4 mm, and
    // 3.1305 x 250 x 350 / (2 x 347.826 x 0.70711) = 556.9 mm2. The engine
    // prints them to two decimals from its own unrounded intermediates.
    expect(stop, contains('505.4'));
    expect(stop, contains('556.8'));
  });

  test('three bars in a set is stopped by the clause, not computed', () {
    final r = couplingBeam(beam(clearSpan: 800, depth: 400, bar: 16, bars: 3, d: 350));
    expect(r.computed, isFalse);
    expect(r.stops.any((s) => s.contains('at least four')), isTrue);
  });

  test('a missing effective depth stops it rather than assuming one', () {
    final r = couplingBeam(beam(clearSpan: 800, depth: 400, bar: 16, bars: 4));
    expect(r.computed, isFalse);
    expect(r.stops.any((s) => s.contains('effective depth')), isTrue);
  });
}
