// Two ceilings the print states and the engine had lost, and one refusal that
// used to look like a design.
//
// Eq [4-27], printed p.4-18 (PDF 98): «q_umax = 0.70 √(f_cu/γ_c) N/mm²، وبحد
// أقصى ٤٫٤ ن/مم²» - and Table 4-3's own last row is the cap: f_cu 60 prints
// 4.40 where the uncapped expression gives 4.43. The panelled-beam engine and
// the pile cap both took the uncapped value, and q_umax is the ceiling a
// section is refused above: at f_cu 60 the refusal never fired.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/input/tools/k_limits.dart';

void main() {
  test('q_umax is the expression, capped at 4.4', () {
    // Table 4-3's printed rows: 20 -> 2.56, 30 -> 3.13, 40 -> 3.60, 60 -> 4.40.
    expect(qUmaxFor(20), closeTo(2.56, 0.005));
    expect(qUmaxFor(30), closeTo(3.13, 0.005));
    expect(qUmaxFor(40), closeTo(3.60, 0.005));
    // The cap: the expression gives 4.43 at 60 and 4.78 at 70; the print says
    // 4.40 and no more.
    expect(0.70 * _sqrt(60 / 1.5), greaterThan(4.4));
    expect(qUmaxFor(60), 4.4);
    expect(qUmaxFor(70), 4.4);
  });

  test('a beam at fcu 60 carries the capped q_umax, not 4.43', () {
    final r = designBeam(
      width: 250,
      depth: 600,
      fcu: 60,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 100,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
    );
    expect(r.qUmax, 4.4);
  });

  test('no section is null, not a design full of zeroes', () {
    ContinuousBeamResult span(double w) =>
        ContinuousBeam([BeamSpan(lengthM: 6, wKnm: w)]).solve();

    // 800 kN/m over 6 m: no section up to 1400 mm deep and 400 wide carries it.
    final none = designBeamLine(
      span(800),
      const BeamDesignInputs(fcu: 30, fy: 420),
    );
    expect(none, isNull);

    // And a beam that does carry its load still comes back as a design, so the
    // null is the refusal and not the function giving up.
    final some = designBeamLine(
      span(40),
      const BeamDesignInputs(fcu: 30, fy: 420),
    );
    expect(some, isNotNull);
    expect(some!.depthMm, greaterThan(0));
  });
}

double _sqrt(double v) {
  var g = v > 1 ? v / 2 : 1.0;
  for (var i = 0; i < 60; i++) {
    final n = 0.5 * (g + v / g);
    if ((n - g).abs() < 1e-12) return n;
    g = n;
  }
  return g;
}
