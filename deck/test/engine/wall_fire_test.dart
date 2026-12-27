// The wall's fire resistance, Table 2-29 on printed p.2-41.
//
// Three rows by the wall's steel percentage and six columns by the period, each
// cell a thickness and a cover:
//
//   rho < 0.40 % : 150, 150, 200, -, -, -     covers 20, 20, 25, 25, 30, 30
//   rho < 1.00 % : 150, 150, 150, 200, 250, 250
//   rho >= 1.00 %: 150, 150, 150, 150, 250, 250
//   periods      : 30, 60, 90, 120, 180, 240 minutes
//
// The dash is the table saying it has no wall there, which is a refusal and not
// a zero. A period the table does not print, or no period at all, is refused the
// same way.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';

WallConfig _c({double cover = 25}) => WallConfig(
  fcu: 25,
  fy: 400,
  fcd: 12.5,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: cover,
);

WallInput _w({int? fire = 60, double rho = 0.3, double t = 200}) => WallInput(
  id: 'W1',
  t: t,
  length: 3000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: 100,
  exposureClass: 2,
  fireMin: fire,
  rhoPct: rho,
  puKn: 500,
  m2Knm: 0,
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
  test('the low-steel row is read column by column', () {
    // rho 0.3 %: 30 and 60 ask 150 mm, 90 asks 200, and past that the table has
    // nothing.
    expect(designWall(_w(fire: 30), _c()).fireThicknessMm, 150);
    expect(designWall(_w(fire: 60), _c()).fireThicknessMm, 150);
    expect(designWall(_w(fire: 90), _c()).fireThicknessMm, 200);
    expect(designWall(_w(fire: 120), _c()).fireThicknessMm, isNull);
    expect(designWall(_w(fire: 120), _c()).fireOk, isNull);
    expect(designWall(_w(fire: 120), _c()).fireCheck, startsWith('REVIEW'));
    expect(designWall(_w(fire: 120), _c()).fireCheck, contains('p.2-41'));
  });

  test('the middle and high rows ask more at the long periods', () {
    expect(designWall(_w(fire: 180, rho: 0.6), _c()).fireThicknessMm, 250);
    expect(designWall(_w(fire: 120, rho: 0.6), _c()).fireThicknessMm, 200);
    expect(designWall(_w(fire: 240, rho: 1.5), _c()).fireThicknessMm, 250);
    expect(designWall(_w(fire: 120, rho: 1.5), _c()).fireThicknessMm, 150);
  });

  test('both the thickness and the cover have to pass', () {
    // 60 minutes at rho 0.3 % asks 150 mm and a 20 mm cover: a 200 mm wall with
    // 25 mm passes both.
    final ok = designWall(_w(fire: 60), _c());
    expect(ok.fireOk, isTrue);
    expect(ok.fireCheck, startsWith('OK'));
    // A 120 mm wall is under the 150 the table asks.
    final thin = designWall(_w(fire: 60, t: 120), _c());
    expect(thin.fireOk, isFalse);
    expect(thin.fireCheck, startsWith('FAIL'));
    // A 15 mm cover is under the 20.
    final bare = designWall(_w(fire: 60), _c(cover: 15));
    expect(bare.fireOk, isFalse);
  });

  test('no period, or one the table does not print, is refused', () {
    final none = designWall(_w(fire: null), _c());
    expect(none.fireOk, isNull);
    expect(none.fireCheck, startsWith('REVIEW'));
    final odd = designWall(_w(fire: 45), _c());
    expect(odd.fireOk, isNull);
    expect(odd.fireCheck, contains('Table 2-29'));
  });

  test('the steel percentage decides the row, so its absence is a refusal', () {
    final d = designWall(_w(fire: 60, rho: 0.0), _c());
    expect(d.fireOk, isNull);
    expect(d.fireCheck, startsWith('REVIEW'));
  });
}
