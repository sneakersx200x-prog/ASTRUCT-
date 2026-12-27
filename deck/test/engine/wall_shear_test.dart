// The wall's shear, cl 6-8-3-5 on printed pp.6-92/6-93 (PDF 285/286).
//
// The engine never checked shear: his Walls sheet has no shear column, so no
// demand ever reached a check, and a wall was given a verdict on every
// requirement except the one that cracks it.
//
// The numbers below are the clause's, worked by hand for a 200 x 3000 wall,
// fcu 25, fy 400, rho 0.30 %:
//
//   sqrt(f_cu/gamma_c) = sqrt(25/1.5)                       = 4.0825
//   alpha_c at hw/lw = 1.0                                  = 0.18
//   mu_st f_y/gamma_s = 0.003 * 400/1.15                    = 1.04348
//   q_max = 0.9 * 0.18 * 4.0825 + 1.04348                   = 1.70484 N/mm2
//   cap   = 0.55 * 4.0825                                   = 2.24537, not reached
//   A_c   = 200 * 3000                                      = 600 000 mm2
//   q_u   = Q_u / A_c: 100 kN -> 0.16667 N/mm2
//   0.05 f_cu A_c = 0.05 * 25 * 600 000                     = 750 kN
//
// A wall with the required ductility takes one and a quarter on the demand
// (6-8-3-5-b), and the concrete in its critical region may be ignored only while
// N is below that 750 kN: at N = 500 kN the capacity is the steel term alone
// (1.04348), at N = 900 kN it stays q_max.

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
  double? qU,
  bool? seismic,
  double puKn = 500,
  double rho = 0.3,
  double height = 3000,
  double length = 3000,
}) => WallInput(
  id: 'W1',
  t: 200,
  length: length,
  height: height,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: qU,
  exposureClass: 2,
  fireMin: 0,
  rhoPct: rho,
  puKn: puKn,
  m2Knm: 0,
  m1Knm: 0,
  k: 1.0,
  seismicWall: seismic,
  huMm: 2700,
  barDiaMm: 12,
  barSpacingMm: 200,
  hBarDiaMm: 12,
  hBarSpacingMm: 200,
  endBarCount: 4,
  endBarDiaMm: 16,
);

const double _sq = 4.082482904638631; // sqrt(25/1.5)
const double _steel = 0.003 * 400 / 1.15;

void main() {
  test('no Q_u is a refusal, not a pass', () {
    final d = designWall(_w(), _c);
    expect(d.shearOk, isNull);
    expect(d.shearCapacity, isNull);
    expect(d.shearCheck, startsWith('REVIEW'));
    expect(d.shearCheck, contains('Q_u'));
    expect(d.shearCheck, contains('6-8-3-5'));
  });

  test('a wall with no vertical steel is outside the clause, not passed', () {
    final d = designWall(_w(qU: 100, rho: 0), _c);
    expect(d.shearOk, isNull);
    expect(d.shearCheck, contains('6-5-3'));
  });

  test('the capacity is the clause arithmetic', () {
    final d = designWall(_w(qU: 100), _c);
    expect(d.shearAlphaC, closeTo(0.18, 1e-12));
    expect(d.shearQMax, closeTo(0.9 * 0.18 * _sq + _steel, 1e-9));
    expect(d.shearCapped, isFalse);
    expect(d.shearQAct, closeTo(100 * 1000 / 600000, 1e-12));
    expect(d.shearOk, isTrue);
  });

  test('alpha_c steps down with the aspect ratio', () {
    // hw/lw = 6000/3000 = 2.0 -> 0.133; 5250/3000 = 1.75 -> midway.
    expect(
      designWall(_w(qU: 100, height: 6000), _c).shearAlphaC,
      closeTo(0.133, 1e-12),
    );
    expect(
      designWall(_w(qU: 100, height: 5250), _c).shearAlphaC,
      closeTo(0.18 - 0.047 * 0.5, 1e-12),
    );
  });

  test('a ductile wall takes one and a quarter, and drops the concrete', () {
    final d = designWall(_w(qU: 100, seismic: true), _c);
    expect(d.shearDemand, closeTo(1.25 * 100000 / 600000, 1e-12));
    // N = 500 kN is below 0.05 f_cu A_c = 750 kN, so the capacity is the steel
    // term alone.
    expect(d.shearConcreteDropped, isTrue);
    expect(d.shearCapacity, closeTo(_steel, 1e-9));
    expect(d.shearOk, isTrue);
  });

  test('a heavily loaded ductile wall keeps its concrete', () {
    final d = designWall(_w(qU: 100, seismic: true, puKn: 900), _c);
    expect(d.shearConcreteDropped, isFalse);
    expect(d.shearCapacity, closeTo(d.shearQMax!, 1e-12));
  });

  test('a ductile wall can fail where a non-ductile one passes', () {
    final plain = designWall(_w(qU: 900), _c);
    final ductile = designWall(_w(qU: 900, seismic: true), _c);
    expect(plain.shearOk, isTrue);
    expect(ductile.shearOk, isFalse);
    expect(ductile.shearDemand!, greaterThan(ductile.shearCapacity!));
    expect(ductile.shearCheck, startsWith('FAIL'));
    expect(ductile.shearCheck, contains('p.6-93'));
  });

  test('the cap governs when the steel term is large', () {
    // rho 3 % puts mu_st f_y/gamma_s at 10.4, far above the 2.245 cap.
    final d = designWall(_w(qU: 100, rho: 3.0), _c);
    expect(d.shearCapped, isTrue);
    expect(d.shearQMax, closeTo(0.55 * _sq, 1e-9));
  });
}
