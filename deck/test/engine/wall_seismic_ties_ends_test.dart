import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';

// 6-8-3-3-2 (ج) and 6-8-3-3-3, both printed p.6-91.
//
// Two rows the engine used to leave as a sentence. The tie row printed the
// diameter the clause asks for and no spacing, so nothing a fixer could set
// out; the concentrated row said in so many words that the clause prints no
// ratio, which is false - 6-8-3-3-3 (ج) prints two of them, 0.2 per cent of the
// gross section inside the critical region and 0.1 per cent outside it, and
// 6-8-3-3-3 (ب) prints the 12 mm bar.

const _cfg = WallConfig(
  fcu: 35,
  fy: 400,
  fcd: 15,
  dc: 16,
  dcs: 8,
  ka: 0.8,
  cbd: 0.85,
  cover: 25,
);

WallInput _wall({
  double rho = 0.25,
  int? endBarCount,
  double? endBarDiaMm,
  bool? seismic = true,
}) => WallInput(
  id: 'W1',
  t: 200,
  length: 4000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  rhoPct: rho,
  puKn: 200,
  m2Knm: 150,
  m1Knm: 150,
  k: 1,
  seismicWall: seismic,
  endBarCount: endBarCount,
  endBarDiaMm: endBarDiaMm,
);

void main() {
  test('6-8-3-3-2 (ج): over 1 % the row carries a tie a fixer can set out', () {
    final w = designWall(_wall(rho: 1.2), _cfg);
    // 0.25 x 12 = 3 mm, under the 8 mm floor, so the tie is 8 mm.
    expect(w.seismicTieCheck, startsWith('REQUIRED'));
    expect(w.seismicTieCheck, contains('T8@500'));
    expect(w.seismicTieCheck, contains('4 points per m2'));
    expect(w.seismicTieCheck, contains('6-8-3-3-2 (ج), p.6-91'));
  });

  test('the tie diameter follows the vertical bar when 0.25 d_b is larger', () {
    final w = designWall(_wall(rho: 1.2), _cfg);
    expect(w.seismic!.tieMinMm, 8.0);
    // The clause's own arithmetic: 0.25 x 32 = 8 mm, equal to the floor.
    expect(w.seismic!.tieFromBar, isFalse);
  });

  test('under 1 % there is no tie, and the row says why', () {
    final w = designWall(_wall(rho: 0.25), _cfg);
    expect(w.seismicTieCheck, startsWith('not required'));
    expect(w.seismicTieCheck, contains('1 %'));
  });

  test('6-8-3-3-3 (ج): the ratio is printed, not denied', () {
    final w = designWall(_wall(), _cfg);
    // Ac = 200 x 4000 = 800 000 mm2; 0.2 % = 1600 mm2 at each end, 0.1 % = 800.
    expect(w.seismicConcentratedCheck, isNot(contains('prints no ratio')));
    expect(w.seismicConcentratedCheck, contains('1600'));
    expect(w.seismicConcentratedCheck, contains('800'));
    expect(w.seismicConcentratedCheck, contains('12 mm'));
    expect(w.seismicConcentratedCheck, contains('6-8-3-3-3'));
  });

  test('a row with no end bars asks for the field, it does not pass', () {
    final w = designWall(_wall(), _cfg);
    expect(w.seismicConcentratedCheck, startsWith('FIELD MISSING'));
  });

  test('eight 16 mm bars at each end pass: 1608 mm2 against 1600', () {
    final w = designWall(_wall(endBarCount: 8, endBarDiaMm: 16), _cfg);
    expect(w.seismicConcentratedCheck, startsWith('OK'));
  });

  test('four 16 mm bars at each end fail at 804, and the number is printed', () {
    final short = designWall(_wall(endBarCount: 4, endBarDiaMm: 16), _cfg);
    expect(short.seismicConcentratedCheck, startsWith('FAIL'));
    expect(short.seismicConcentratedCheck, contains('804'));
  });

  test('two 16 mm bars at each end fail, and the shortfall is printed', () {
    final w = designWall(_wall(endBarCount: 2, endBarDiaMm: 16), _cfg);
    expect(w.seismicConcentratedCheck, startsWith('FAIL'));
    expect(w.seismicConcentratedCheck, contains('402'));
  });

  test('a 10 mm end bar fails the 12 mm floor even with the area', () {
    final w = designWall(_wall(endBarCount: 21, endBarDiaMm: 10), _cfg);
    expect(w.seismicConcentratedCheck, startsWith('FAIL'));
    expect(w.seismicConcentratedCheck, contains('10 mm against 12 mm'));
  });
  // The schedule is where the steel is cut from, so the rows and the engine's
  // own answer are the same answer. A wall whose tie is a sentence on the wall
  // sheet and no row on the schedule is a tie nobody bends.
  test('the schedule carries the tie and the end bars as steel', () {
    final w = designWall(_wall(rho: 1.2, endBarCount: 8, endBarDiaMm: 16), _cfg);
    final rows = wallElementSchedule(w).rows;
    final t = rows.firstWhere((r) => r.mark.endsWith('-T'));
    expect(t.diameterMm, w.tieDiaMm);
    expect(t.spacingMm, w.tieSpacingMm);
    expect(t.count, greaterThan(0));
    final e = rows.firstWhere((r) => r.mark.endsWith('-E'));
    expect(e.diameterMm, 16);
    expect(e.count, 16, reason: 'eight at each of the two ends');
  });

  test('a wall with no ties carries no tie row, and says nothing false', () {
    final w = designWall(_wall(rho: 0.25), _cfg);
    final rows = wallElementSchedule(w).rows;
    expect(w.tieDiaMm, isNull);
    expect(rows.where((r) => r.mark.endsWith('-T')), isEmpty);
  });

  test('a wall with no end bars carries no end row, and the sheet says why', () {
    final w = designWall(_wall(), _cfg);
    // A plate is not published with a row nobody can cut, so an end bar the
    // wall does not hold is no row at all - and the wall's own row carries the
    // FIELD MISSING that names 6-8-3-3-3 and the two ratios.
    expect(
      wallElementSchedule(w).rows.where((r) => r.mark.endsWith('-E')),
      isEmpty,
    );
    expect(w.seismicConcentratedCheck, startsWith('FIELD MISSING'));
  });
}
