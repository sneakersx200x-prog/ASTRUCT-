// Two steps the live engine did not have: the wall's type and the gate on the
// simplified method.
//
// Type, 6-8-1-1 on printed p.6-78: the clause defines a shear wall by its
// section, an element whose length is five times its thickness or more. The
// hw/lw >= 2 split is the engine's own classification - no page prints it - and
// the row says so rather than hanging a clause number on it. "Low-rise" here is
// hw/lw, which is not the sheet's short wall of lambda < 15.
//
// Method, cl 6-5-2-1-2 on printed p.6-60: the simplified method is allowed only
// while the resultant is inside the core (e <= t/6), the vertical steel reaches
// As,min, and the thickness clears the gate. When it is not allowed the wall is
// designed as a column section by the general route 6-5-2-1-1 and Eq 6-56 does
// not apply, so the gate is a verdict and not a footnote.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';

const _c = WallConfig(
  fcu: 25,
  fy: 400,
  fcd: 12.5,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: 25,
);

WallInput _w({
  double height = 3000,
  double length = 3000,
  double t = 200,
  double puKn = 500,
  double m2 = 0,
  double rho = 0.3,
}) => WallInput(
  id: 'W1',
  t: t,
  length: length,
  height: height,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: 100,
  exposureClass: 2,
  fireMin: 60,
  rhoPct: rho,
  puKn: puKn,
  m2Knm: m2,
  m1Knm: 0,
  k: 1.0,
  seismicWall: false,
  huMm: 2700,
  barDiaMm: 12,
  barSpacingMm: 200,
  hBarDiaMm: 12,
  hBarSpacingMm: 200,
  endBarCount: 4,
  endBarDiaMm: 16,
);

void main() {
  test('the type is the section ratio, and the engine says the split is its own',
      () {
    final squat = designWall(_w(height: 3000, length: 3000), _c);
    expect(squat.wallAspect, closeTo(1.0, 1e-12));
    expect(squat.ductileWall, isFalse);
    // lw/t = 3000/200 = 15, so 6-8-1-1's section test says it is a shear wall.
    expect(squat.isShearWallBySection, isTrue);
    expect(squat.wallTypeCheck, contains("engine's own split"));
    expect(squat.wallTypeCheck, contains('6-8-1-1'));
    expect(squat.wallTypeCheck, contains('15.00'));

    final elongated = designWall(_w(height: 6000, length: 3000), _c);
    expect(elongated.wallAspect, closeTo(2.0, 1e-12));
    expect(elongated.ductileWall, isTrue);
  });

  test('a wall thinner than a fifth of its length is not a shear wall by section',
      () {
    // lw/t = 3000/700 = 4.29 < 5.
    final d = designWall(_w(t: 700), _c);
    expect(d.isShearWallBySection, isFalse);
    expect(d.wallTypeCheck, contains('< 5, so it is not'));
  });

  test('the simplified method is allowed when all three conditions hold', () {
    final d = designWall(_w(m2: 0), _c);
    expect(d.eccentricityMm, 0);
    expect(d.insideCore, isTrue);
    expect(d.simplifiedMethodAllowed, isTrue);
    expect(d.methodCheck, startsWith('OK'));
    expect(d.methodCheck, contains('6-5-2-1-2'));
  });

  test('an eccentricity outside the core refuses the method and says so', () {
    // e = M/P = 60/500 * 1000 = 120 mm against t/6 = 33 mm.
    final d = designWall(_w(m2: 60), _c);
    expect(d.eccentricityMm, closeTo(120, 1e-9));
    expect(d.insideCore, isFalse);
    expect(d.simplifiedMethodAllowed, isFalse);
    expect(d.methodCheck, startsWith('FAIL'));
    expect(d.methodCheck, contains('outside the core'));
    expect(d.methodCheck, contains('6-5-2-1-1'));
  });

  test('a wall with no height or length is refused, not guessed', () {
    final d = designWall(
      const WallInput(id: 'W1', t: 200, rhoPct: 0.3, puKn: 500, m2Knm: 0, m1Knm: 0),
      _c,
    );
    expect(d.wallAspect, isNull);
    expect(d.ductileWall, isNull);
    expect(d.wallTypeCheck, startsWith('REVIEW'));
  });
}
