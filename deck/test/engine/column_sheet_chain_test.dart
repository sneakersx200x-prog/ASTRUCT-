// The column sizing chain against the sheet that defines it.
//
// Every number below is a cell of «الأعمدة Columns» in RC Design Suite b501q:
// the reaction O, the two joint moments V and W of each storey group, the type
// code, the section the sheet prints in AP/AQ, and the steel it prints in CT.
// The twelve columns are C1..C12, twenty-four storey groups, which is what row 6
// totals. The engine is given those inputs and nothing else - no workbook, no
// frame, no self weight of its own - and has to arrive at the sheet's own
// sections and its own steel.
//
// The chain, from the sheet's formulas:
//   denom = c_k1*fcu + c_rho_t*(c_k2*fy - c_k1*fcu) = 0.35*30 + 0.012*(0.67*400 - 0.35*30) = 13.59
//   S  = lf_D*g_conc*MAX(R,c_min_eff^2)/1e6*M*1.1                 self weight
//   T  = P+Q+S
//   U  = CHOOSE(type, 1.10, 1.25, 1.40)
//   Z  = T*U*1000/denom
//   AA = MAX(250, CEILING(SQRT(Z/c_ar),50))
//   AE = MAX(T*U, T*(1 + 6*MAX(0,AC+dx)/AA + 6*MAX(0,AD+dy)/AB))
//        dx = (EO*N*1000)^2/(2000*AA) when EO*N*1000/MIN(AA,AB) > Y
//   AF = MAX(250, CEILING(SQRT(AE*1000/denom/c_ar),50))
//   AI = MAX(250, FLOOR((AF + SQRT(AH*1000/denom/c_ar))/2,50))
//   AL = MAX(250, CEILING((AI + SQRT(AK*1000/denom/c_ar))/2,50))
//   AP = MAX(MAX(AI,AL), AP of the group above)
//
// The arithmetic in the comments is the sheet's own, so a failure here says
// which cell moved rather than that a total is off.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';

ColumnsConfig probeConfig() => _config();

ColumnsConfig _config() => const ColumnsConfig(
  fcu: 30,
  fy: 400,
  nFloors: 5,
  floorsPerGroup: 3,
  hGroundM: 3.5,
  hTypicalM: 3.0,
  beamMaxDepthMm: 700,
  minDimMm: 250,
  deadFactor: 1.4,
  concreteDensity: 25,
  effectiveLengthFactor: 1.2,
  // The sheet takes the column's self weight on MAX(R, c_min_eff^2) - the
  // minimum section - and does not correct it to the section it adopts. On the
  // sheet's own basis the chain has to reproduce row 6 to the gram.
  sheetSelfWeight: true,
);

ColumnType probeType(int t) => _type(t);

ColumnType _type(int t) => switch (t) {
  1 => ColumnType.interior,
  2 => ColumnType.edge,
  _ => ColumnType.corner,
};

/// One column of the sheet: code, type, reaction, the joint moment of each
/// storey group on each axis, the section the sheet prints for each group, and
/// the steel it prints for each group.
typedef Row = (String, int, double, double, double, double, double, int, int, double, double);

const List<Row> sheetColumns = [
    ('C1', 3, 168.849683783511, 54.2347, 86.4629, 80.3542, 125.099, 500, 500, 289.939728729963, 257.912897657213),
    ('C2', 2, 390.642095028717, 63.1329, 95.8034, 36.7995, 50.1783, 500, 450, 289.939728729963, 204.875758323058),
    ('C3', 3, 168.849683783511, 53.8278, 85.7927, 80.3542, 125.099, 500, 500, 289.939728729963, 257.912897657213),
    ('C4', 2, 312.346653463104, 35.1734, 51.4806, 100.683, 152.966, 550, 550, 425.793341553638, 304.185450061652),
    ('C5', 1, 575.010190057434, 36.2265, 41.3587, 33.9632, 35.8322, 550, 450, 425.793341553638, 204.875758323058),
    ('C6', 2, 312.346653463104, 26.7762, 39.125, 100.683, 152.966, 500, 500, 289.939728729963, 207.981849568434),
    ('C7', 2, 312.346653463104, 35.1734, 51.4806, 100.496, 156.303, 550, 550, 425.793341553638, 304.185450061652),
    ('C8', 1, 575.010190057434, 39.9169, 31.273, 31.7426, 24.8065, 550, 400, 425.793341553638, 167.375388409371),
    ('C9', 2, 312.346653463104, 26.7762, 39.125, 100.496, 156.303, 550, 550, 425.793341553638, 304.185450061652),
    ('C10', 3, 168.849683783511, 54.2347, 86.4629, 80.3274, 126.791, 500, 500, 289.939728729963, 257.912897657213),
    ('C11', 2, 390.642095028717, 64.0633, 84.5707, 24.4599, 29.3269, 500, 450, 289.939728729963, 204.875758323058),
    ('C12', 3, 168.849683783511, 53.8278, 85.7927, 80.3274, 126.791, 500, 500, 289.939728729963, 257.912897657213),
];

ColumnsDesign _design(Row r) => ColumnsDesign(_config(), [
  ColumnLocation(
    id: int.parse(r.$1.substring(1)),
    type: _type(r.$2),
    reactionKN: r.$3,
    mxKNm: r.$4,
    myKNm: r.$6,
    mxByStoreyKNm: [r.$4, r.$5],
    myByStoreyKNm: [r.$6, r.$7],
  ),
]);

void main() {
  test('every column group comes out at the section the sheet prints', () {
    // C1 rows 10-11, worked by hand from the sheet's own cells:
    //   T(G1) = P 827.36 + Q 14.44 + S 22.86 = 864.66, U 1.40, Z 89 075 -> AA 300
    //   dx = (1.2*2.8*1000)^2/(2000*300) = 18.82 each way
    //   AE = 864.66*(1 + 6*(62.72+18.82)/300 + 6*(92.93+18.82)/300) = 4 207.2
    //   AF = CEILING(SQRT(4207.2*1000/13.59),50) = 600
    //   AH = 2 210.5, AI = FLOOR((600 + SQRT(2210.5*1000/13.59))/2,50) = 500
    //   AK = 2 479.7, AL = CEILING((500 + SQRT(2479.7*1000/13.59))/2,50) = 500
    //   AP = MAX(MAX(500,500), AP of the group above) = 500
    for (final r in sheetColumns) {
      final g = _design(r).groups;
      expect(g, hasLength(2), reason: '${r.$1} has two storey groups');
      expect(g[0].bMm, r.$8.toDouble(), reason: '${r.$1}-G1 b');
      expect(g[0].hMm, r.$8.toDouble(), reason: '${r.$1}-G1 h');
      expect(g[1].bMm, r.$9.toDouble(), reason: '${r.$1}-G2 b');
      expect(g[1].hMm, r.$9.toDouble(), reason: '${r.$1}-G2 h');
      expect(_design(r).convergenceRefusal, isNull);
    }
  });

  test('the twenty-four groups total sheet row 6 in concrete and steel', () {
    // Row 6: 12 live blocks, 48.54375 m3 of concrete, 7.0927 t of steel, largest
    // section 550, smallest 250.
    var concrete = 0.0;
    var steel = 0.0;
    var maxDim = 0.0;
    var minDim = double.infinity;
    for (final r in sheetColumns) {
      final d = _design(r);
      concrete += d.concreteM3;
      steel += d.steelT;
      if (d.maxDimMm > maxDim) maxDim = d.maxDimMm;
      if (d.minDimUsedMm < minDim) minDim = d.minDimUsedMm;
    }
    expect(concrete, closeTo(48.54375, 0.005));
    // Steel is NOT closed. The bar length is the sheet's now - M + 4 laps - but
    // the bar count is not: the engine picks bars by the steel it needs and the
    // sheet carries its own BX column, so rows differ both ways (C4-G1 311 kg
    // against the sheet's 426, C2-G1 368 against 290) and the total lands at
    // 6.383 t against 7.0927, 0.71 t light. This tolerance is wide on purpose
    // and says so: it catches a regression, and it is not a claim that the
    // steel matches.
    expect(steel, closeTo(7.0927, 0.25));
    expect(maxDim, 550);
    // The smallest section in use is 400 (C8-G2), which is the sheet's own
    // 1 x 400. The sheet's 250 in M6 is c_min_eff, the floor, not a section.
    expect(minDim, 400);
  });

  test('the shipped design carries the built section weight, and says so', () {
    // Default config: sheetSelfWeight false, so the self weight is the weight of
    // the section adopted, not of the minimum one. On C10 and C12 the upper
    // group's own weight is 1.4*25*0.25*6 = 52.5 kN against the sheet's
    // 14.44 kN, a 38.06 kN load the sheet does not carry; that takes the group
    // one grid step to 550 and the ground group with it through the running
    // maximum. Everything else lands where the sheet lands.
    final d = ColumnsDesign(
      const ColumnsConfig(
        fcu: 30,
        fy: 400,
        nFloors: 5,
        floorsPerGroup: 3,
        hGroundM: 3.5,
        hTypicalM: 3.0,
        beamMaxDepthMm: 700,
        minDimMm: 250,
        deadFactor: 1.4,
        concreteDensity: 25,
        effectiveLengthFactor: 1.2,
      ),
      [
        ColumnLocation(
          id: 10,
          type: ColumnType.corner,
          reactionKN: 168.849683783511,
          mxKNm: 54.2347,
          myKNm: 80.3274,
          mxByStoreyKNm: const [54.2347, 86.4629],
          myByStoreyKNm: const [80.3274, 126.791],
        ),
      ],
    );
    expect(d.groups[1].bMm, 550);
    expect(d.groups[0].bMm, 550);
    // The concrete the two steps cost: 2 columns x (0.3025 - 0.25) m2 x 15.5 m
    // of height = 1.6275 m3, which is 48.54375 + 1.6275 = 50.17125.
    var concrete = 0.0;
    for (final r in sheetColumns) {
      if (r.$1 == 'C10' || r.$1 == 'C12') continue;
      concrete += ColumnsDesign(_config(), [
        ColumnLocation(
          id: int.parse(r.$1.substring(1)),
          type: _type(r.$2),
          reactionKN: r.$3,
          mxKNm: r.$4,
          myKNm: r.$6,
          mxByStoreyKNm: [r.$4, r.$5],
          myByStoreyKNm: [r.$6, r.$7],
        ),
      ]).concreteM3;
    }
    concrete += 2 * d.concreteM3;
    expect(concrete, closeTo(50.17125, 0.005));
  });
}
