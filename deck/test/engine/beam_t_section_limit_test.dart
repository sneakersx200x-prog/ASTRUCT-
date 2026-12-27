// The singly reinforced limit of a T beam, on the width of its compression
// zone - cl 4-2-1-2-1, Eq [4-1], printed p.4-4, with b_e from cl 6-3-1-8,
// printed p.6-38.
//
// The engine took the limit on the web for every section, while the steel of a
// T beam is designed on the flange: one width for the limit and another for the
// steel. On a 250 web, d 459, fcu 30, fy 420 that is 153.33 kN.m against 398.66
// on a 650 flange - a beam carrying 184 kN.m read as 20 per cent over its limit
// and the search grew its depth to escape a number that was not its own.
//
// Three cases, each pinned below: the block inside the flange (the flange
// rectangle), the block below it (the true T, flange overhangs plus web block),
// and a rectangle, which must not move at all.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/input/tools/k_limits.dart';

/// 250 web, 500 deep, T16/T16/T8, cover 25: dB = 459.
BeamResult _beam({
  double depth = 500,
  double muPos = 184.42,
  double flangeWidth = 650,
  double flangeThickness = 150,
  double fy = 420,
  double fcu = 30,
}) => designBeam(
  width: 250,
  depth: depth,
  fcu: fcu,
  fy: fy,
  cover: 25,
  bottomBar: 16,
  topBar: 16,
  stirrup: 8,
  muPos: muPos,
  muNegLeft: 0,
  muNegRight: 0,
  qSupport: 0,
  flangeWidth: flangeWidth,
  flangeLimitMm: flangeWidth,
  flangeThicknessMm: flangeThickness,
);

void main() {
  test('a T beam that read as over the web limit is inside the flange limit', () {
    final r = _beam();
    // 0.217248 x 13.4 x 650 x 459^2 / 1e6 = 398.66 kN.m on the flange, against
    // 153.33 on the web - the number that used to be printed here.
    expect(r.muLimBottom, closeTo(398.66, 0.1));
    expect(r.muLimBottom, greaterThan(184.42));
    expect(r.flexureOk, isTrue);
    // The block stays inside the slab: a_max = 0.248 x 459 = 113.8 mm against
    // t_f 150 mm.
    final row = r.flangeConditions.firstWhere(
      (c) => c.clause.contains('4-2-1-2'),
    );
    expect(row.met, isTrue);
    expect(row.text, contains('inside t_f'));
  });

  test('the same section as a rectangle keeps its own limit, untouched', () {
    final r = _beam(flangeWidth: 0, flangeThickness: 0);
    // 0.217248 x 13.4 x 250 x 459^2 / 1e6 = 153.33 kN.m, the number the
    // rectangle has always printed.
    expect(r.muLimBottom, closeTo(153.33, 0.1));
    expect(r.muLimBottom,
        closeTo(kKlimFor(420) * 13.4 * 250 * 459 * 459 / 1e6, 1e-9));
    // And it is over that limit, so the rectangle still fails - the fix did not
    // reach into the rectangular path.
    expect(r.flexureOk, isFalse);
  });

  test('a T beam that is genuinely over its flange limit still fails', () {
    final r = _beam(muPos: 600);
    expect(r.muLimBottom, closeTo(398.66, 0.1));
    expect(r.flexureOk, isFalse);
    // A flanged section past its limit has no compression-steel route in this
    // engine: cl 4-2-1-2-4-د is written for a rectangle.
    expect(r.asPrimePos, 0);
  });

  test('when the block leaves the flange the row says so, and the limit is the '
      'true T', () {
    // 600 deep: dB = 559, a_max = 0.248 x 559 = 138.6 mm against t_f 125 mm.
    final r = _beam(depth: 600, flangeThickness: 125);
    // flange overhangs 13.4 x 400 x 125 x (559 - 62.5) = 332.66 kN.m plus the
    // web block 13.4 x 250 x 138.6 x (559 - 69.3) = 227.41 kN.m.
    expect(r.muLimBottom, closeTo(560.07, 0.5));
    expect(r.muLimBottom, isNot(closeTo(591.29, 1.0)));
    final row = r.flangeConditions.firstWhere(
      (c) => c.clause.contains('4-2-1-2'),
    );
    expect(row.met, isFalse);
    expect(row.text, contains('left the flange'));
  });

  test('the hogging limit stays on the web: the flange is at the top', () {
    final r = _beam(muPos: 0, muNegLeft: 0, muNegRight: 0);
    // dT = 500 - 25 - 8 - 16 - 12.5 = 438.5; the bottom has no flange, so the
    // limit is the web's whatever the slab above it is.
    expect(r.muLimTop,
        closeTo(kKlimFor(420) * 13.4 * 250 * r.dTop * r.dTop / 1e6, 1e-9));
  });
}
