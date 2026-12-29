// The walls family, closed: a wall designed end to end with no sheet anywhere.
//
// Every expected number below is arithmetic on the clause the engine quotes.
// The wall is 200 mm thick, 3.0 m long and 3.0 m high, braced on two edges
// (bracing 1), carrying 500 kN with no end moments:
//
//   r        = H / Lf            = 3000 / 3000                = 1.00
//   k (6-54) = 1.5 - r           = 1.5 - 1                     = 0.50
//   He       = k * H             = 0.5 * 3000                  = 1500 mm
//   lambda   = He / t            = 1500 / 200                  = 7.50
//   kind     = lambda < 15       short wall (bracing 1)
//   Ac       = t * L             = 200 * 3000                  = 600 000 mm2
//   kH/32t   = 3000 / (32 * 200) = 0.46875
//   kFactor  = 1 - 0.46875^2                                   = 0.7802734
//   Areq     = Pu*1000 / (0.8*0.35*fcu*kFactor)
//            = 500 000 / (7 * 0.7802734)                       = 91 543.0 mm2
//   As,min   = 0.5 % of Areq     = 457.7 mm2
//   As,max   = 4 % of Ac         = 24 000 mm2
//   Pcap     = 0.8*0.35*fcu*Ac*kFactor / 1000
//            = 7 * 600 000 * 0.7802734 / 1000                  = 3277.15 kN
//   util     = Pu / Pcap         = 500 / 3277.15               = 0.1526
//   d'       = cover + dcs + dc/2 = 25 + 8 + 8                 = 41 mm
//   z        = L - 2 d'          = 3000 - 82                   = 2918 mm
//   As,prov  = rho % * Ac        = 0.3 % * 600 000             = 1800 mm2
//   per face = 1800 / 2                                        = 900 mm2
//   emin     = max(0.05 L, 20)   = 150 mm, so Md >= 500*150/1000 = 75 kNm
//
// The steel the wall needs per face is 900 mm2 and the engine places T10 at
// 250 mm, which is 942 mm2 - and 250 mm is the cap of min(3t, 300) = 300.
//
// The seismic rows are the comparison of 6-8-3-3 with 6-5, and on this wall 6-5
// governs: the Table 6-14 row asks 0.40 % of Ac = 2400 mm2, 6-8-3-3-1 asks
// 0.25 % = 1500 mm2, and the wall as entered carries 1800 - over the seismic
// floor and under the 6-5 requirement, so the row fails and says which one it
// was.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_engine.dart'
    show SixFiveSteel, sixFiveSteel;
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

const _config = WallConfig(
  fcu: 25,
  fy: 400,
  fcd: 12.5,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: 25,
);

const _wall = WallInput(
  id: 'W1',
  t: 200,
  length: 3000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: 20,
  exposureSection: ExposureSection.second,
  fireMin: 0,
  rhoPct: 0.3,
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
  test('the slenderness chain is the clause arithmetic', () {
    final d = designWall(_wall, _config);
    expect(d.r, closeTo(1.0, 1e-12));
    expect(d.k2, closeTo(0.5, 1e-12));
    expect(d.he, closeTo(1500, 1e-12));
    expect(d.lambda, closeTo(7.5, 1e-12));
    expect(d.shortLimit, 15.0);
    expect(d.kind, 'حائط قصير');
    expect(d.slendernessCheck, startsWith('OK'));
    // A short wall has no added eccentricity, so Madd is zero rather than
    // missing.
    expect(d.delta, 0.0);
    expect(d.madd, 0.0);
  });

  test('the axial capacity and the steel limits are the clause arithmetic', () {
    final d = designWall(_wall, _config);
    const kFactor = 1 - 0.46875 * 0.46875;
    expect(d.ac, 600000.0);
    expect(d.areq, closeTo(500000 / (0.8 * 0.35 * 25 * kFactor), 1e-6));
    expect(d.asMinTotalMm2, closeTo(0.005 * 500000 / (0.28 * 25 * kFactor), 1e-9));
    expect(d.asMax, 24000.0);
    expect(
      d.capacityKn,
      closeTo(0.8 * 0.35 * 25 * 600000 * kFactor / 1000, 1e-9),
    );
    expect(d.utilisation, closeTo(500 / d.capacityKn!, 1e-12));
    expect(d.capacityCheck, startsWith('OK'));
  });

  test('the section, the steel and the bars come out of that capacity', () {
    final d = designWall(_wall, _config);
    expect(d.dPrime, 41.0);
    expect(d.z, 2918.0);
    expect(d.asProvided, 1800.0);
    expect(d.asPerFace, 900.0);
    // The moment floor: 0.05 of the length, and Pu times it.
    expect(d.emin, 150.0);
    expect(d.md, closeTo(75, 1e-9));
    // What the engine placed for the 900 mm2 a face the wall needs.
    expect(d.asProvidedPerFaceMm2, greaterThanOrEqualTo(900));
    expect(d.barSpacingMm, lessThanOrEqualTo(300));
    expect(d.steelSpacingCheck, startsWith('OK'));
    expect(d.steelMaxCheck, startsWith('OK'));
  });

  test('the seismic minimums are compared against 6-5 and say who governs', () {
    final d = designWall(_wall, _config);
    final s = d.seismic!;
    expect(s.verticalSeismicMm2, closeTo(1500, 1e-9)); // 0.25 % of Ac
    // table 6-14 p.6-62, the 0.40 % total on the bending row: the row's own
    // 0.25 is the tension face, and the printed condition is the total.
    expect(s.verticalTotalRequiredMm2, closeTo(2400, 1e-9));
    // The wall is not under the limit, and the old expectation measured the
    // wrong quantity: it compared the DISTRIBUTED 1800 mm2 against the 2400 mm2
    // total. The total is 1800 plus the concentrated 4 x 16 mm at both ends =
    // 3408.5 mm2, over 2400, so the wall is adequate. The 0.25 per cent row is
    // the one that measures the distributed steel, and it passes on 1800
    // against its own 1500.
    expect(s.verticalOk, isTrue);
    expect(d.seismicVerticalCheck, startsWith('OK'));
    expect(d.seismicVerticalCheck, contains('6-5 governs'));
    // 12 mm at 200 mm is inside the 6-8-3-3-1 limits.
    expect(d.seismicVerticalBarCheck, startsWith('OK'));
  });

  // Table 6-14 p.6-62 carries a printed total on its bending row that the row's
  // own number does not cover. On 28 Dec 2026 the engine took the 0.25 as a
  // total, so a wall in bending could sit under the printed 0.40. The
  // interpolation between 0.15 and 0.18 is printed in 6-5-2-2-1 and stays.
  test('table 6-14: the printed total governs, and the gap takes 0.18', () {
    SixFiveSteel at({
      required double fcu,
      required double fy,
      required double n,
      required double m,
    }) =>
        sixFiveSteel(
          t: 200,
          lw: 3000,
          n: n,
          m: m,
          fcu: fcu,
          fy: fy,
          k: 0.5,
          hw: 3000,
        );

    // The gap is interpolated, and the interpolation is printed: 6-5-2-2-1
    // ص.6-61 says «تؤخذ النسبة من العلاقة الخطية» between 0.15 and 0.18, so
    // f_cu = 35 gives 0.165, not the higher column.
    final gap = at(fcu: 35, fy: 400, n: 0, m: 200);
    expect(gap.caseRatio, closeTo(0.165, 1e-9));
    expect(gap.asMinCase, closeTo(990, 1e-9));

    // The bending row: 0.25 on the tension face, 0.40 as the printed total,
    // and the larger of the two is the minimum.
    final bending = at(fcu: 30, fy: 240, n: 0, m: 200);
    expect(bending.caseRatio, 0.25);
    expect(bending.asMinCase, closeTo(1500, 1e-9));
    expect(bending.asMinTotal040Mm2, closeTo(2400, 1e-9));
    expect(bending.asMinTotalMm2, closeTo(2400, 1e-9));
    expect(bending.totalFloorGoverns, isTrue);

    // Full compression: the row itself is a total, 0.40 for every grade.
    final compression = at(fcu: 30, fy: 240, n: 2000, m: 1);
    expect(compression.caseRatio, 0.40);
    expect(compression.asMinTotal040Mm2, 0.0);
    expect(compression.asMinTotalMm2, closeTo(2400, 1e-9));
  });

  test('a slender wall picks up delta, Madd and the largest of the four moments',
      () {
    const slender = WallInput(
      id: 'W2',
      t: 150,
      length: 3000,
      height: 12000,
      lf: 3000,
      bracing: 1,
      support: 1,
      qU: 20,
      exposureSection: ExposureSection.second,
      fireMin: 0,
      rhoPct: 0.6,
      puKn: 500,
      m2Knm: 100,
      m1Knm: 50,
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
    final d = designWall(slender, _config);
    // r = 4, k = 1/sqrt(1 + 16), He = k*12000, lambda = He/150.
    final r = 12000 / 3000;
    final k = 1 / _sqrt(1 + r * r);
    final he = k * 12000;
    final lambda = he / 150;
    expect(d.r, closeTo(r, 1e-12));
    expect(d.k2, closeTo(k, 1e-12));
    expect(d.lambda, closeTo(lambda, 1e-9));
    expect(d.kind, 'حائط نحيف');
    expect(d.delta, closeTo(lambda * lambda * 150 / 2000, 1e-9));
    expect(d.madd, closeTo(500 * d.delta! / 1000, 1e-9));
    // Mi = max(0.4 M1 + 0.6 M2, 0.4 M1) = max(80, 20) = 80, and Md is the
    // largest of M2, Mi + Madd, M1 + Madd/2 and Pu*emin/1000.
    expect(d.mi, closeTo(80, 1e-9));
    final md = [
      100.0,
      d.mi! + d.madd!,
      50.0 + d.madd! / 2,
      500 * 150 / 1000,
    ].reduce((a, b) => a > b ? a : b);
    expect(d.md, closeTo(md, 1e-9));
  });
}

double _sqrt(double v) {
  var x = v;
  for (var i = 0; i < 60; i++) {
    x = 0.5 * (x + v / x);
  }
  return x;
}
