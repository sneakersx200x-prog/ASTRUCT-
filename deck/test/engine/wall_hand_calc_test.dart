// One wall, computed by hand from the clauses, against the engine.
//
// The RC Design Suite `Walls` sheet in b501q is empty: `Inputs!C105` says the
// structure is not laterally restrained, so the building has no shear walls and
// the sheet carries W1..W10 names with every column from C to AG blank, headed
// "NOT VERIFIED - DO NOT USE FOR FINAL DESIGN". There is no sheet output to
// compare against, so the check is against arithmetic done on paper from the
// clauses that have been read.
//
// Every number below carries where it came from: the clause, the page, and the
// arithmetic.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

// t = 250, L = 3000, H = 3500, fcu = 30, fy = 400, fys = 240, cover = 25,
// Pu = 1500 kN, M = 300 kN m, k = 0.80 (restrained against rotation at both
// ends, cl 6-56 p.6-61), end bars 4 x 16 mm at each end.
const _config = WallConfig(
  fcu: 30,
  fy: 400,
  fcd: 15,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: 25,
);

const _wall = WallInput(
  id: 'W1',
  t: 250,
  length: 3000,
  height: 3500,
  lf: 3500,
  bracing: 1,
  support: 1,
  qU: 0,
  exposureSection: ExposureSection.second,
  fireMin: 0,
  rhoPct: 0.25,
  puKn: 1500,
  m2Knm: 300,
  m1Knm: 300,
  k: 0.8,
  seismicWall: true,
  huMm: 3150,
  endBarCount: 4,
  endBarDiaMm: 16,
);

Check _row(WallDesign d, String id) => d.checks
    .firstWhere((c) => c.id == id, orElse: () => throw StateError('no $id'));

void main() {
  final d = designWall(_wall, _config);

  test('the gross section is the arithmetic on the print', () {
    // Ac = t x L = 250 x 3000
    expect(d.ac, closeTo(750000, 1e-6));
  });

  test('vertical distributed steel: 0.25 % of Ac, 6-8-3-3-1 (أ) p.6-91', () {
    // 0.0025 x 750000 = 1875 mm2 over both faces; per face 937.5 mm2. The row
    // measures the distributed steel against that floor alone: the 6-5 minimum
    // is on the total, and it is the row below that carries it.
    expect(d.asPerFace, closeTo(937.5, 1e-6));
    expect(_row(d, 'seismic_vertical').value, closeTo(1875, 1e-6));
    expect(_row(d, 'seismic_vertical').limit, closeTo(1875, 1e-6));
    expect(_row(d, 'seismic_vertical').verdict, CheckVerdict.pass);
  });

  test('bar and spacing: not below 10 mm, not above 200 mm, 6-8-3-3-1 (ب)', () {
    // 6-8-3-3-1 (ب): bar >= 10 mm, spacing <= 200 mm; 6-5-2-2-1 allows 250 mm,
    // so the seismic clause governs here and the row names it.
    expect(d.barDiaMm, closeTo(10, 1e-9));
    expect(d.barSpacingMm, closeTo(150, 1e-9));
    expect(_row(d, 'vertical_bar_spacing').limit, closeTo(200, 1e-9));
  });

  test('horizontal distributed steel: 0.25 % and 200 mm, 6-8-3-3-2 (أ) (ب)', () {
    // 0.0025 x 750000 = 1875 mm2 over both faces; 10 mm at 200 mm is
    // 78.54 x 1000/200 = 392.7 mm2/m per face, 1178.1 over the 3 m length.
    expect(d.horizontalBarDiaMm, closeTo(10, 1e-9));
    expect(d.horizontalBarSpacingMm, closeTo(200, 1e-9));
    expect(d.horizontalProvidedPerFaceMm2, closeTo(1178.1, 0.1));
  });

  test('horizontal area: the larger of 6-5-2-2-2 and 6-8-3-3-2 (أ)', () {
    // 6-5-2-2-2 p.6-62 asks 0.30 % of Ac for fy 240 and 0.25 % from fy 350;
    // 6-8-3-3-2 (أ) p.6-91 asks 0.25 %. With fy 400 the two are 0.25 % =
    // 1875 mm2 over both faces. The bars carry 1178.1 a face, 2356.2 over the
    // length, and the row reads the same requirement the bars were detailed
    // from rather than computing a second one.
    expect(_row(d, 'horizontal_area').limit, closeTo(1875, 1e-6));
    expect(_row(d, 'horizontal_area').value, closeTo(2356.2, 0.1));
    expect(_row(d, 'horizontal_area').verdict, CheckVerdict.pass);
  });

  test('ties: 8 mm or 0.25 x the vertical bar, and only above 1 %', () {
    // 6-8-3-3-2 (ج) p.6-91: closed ties not below 8 mm or 0.25 x the vertical
    // bar, whichever is larger - max(8, 0.25 x 10) = 8 mm - and only when the
    // distributed vertical steel is above 1 % of the section. Here it is
    // 0.25 %, so the clause does not apply.
    expect(_row(d, 'seismic_ties').verdict, CheckVerdict.notApplicable);
  });

  test('minimum eccentricity: 0.05 x 3000 = 150 mm, 6-4-3', () {
    // 6-4-3: e_min = 0.05 h or 20 mm, the larger. In the wall's plane h = L =
    // 3000, so 150 mm. M from that is 1500 x 0.150 = 225 kN m, below the
    // 300 kN m applied, so the design moment stays 300.
    expect(d.emin, closeTo(150, 1e-6));
    expect(d.md, closeTo(300, 1e-6));
  });

  test('axial capacity, Eq 6-56: the printed equation, factor by factor', () {
    // 6-56 p.6-61: Pu = 0.8 [0.35 fcu Ac (1 - (kH/32t)^2)].
    //   kH/32t = 0.80 x 3500 / (32 x 250) = 2800/8000 = 0.35
    //   1 - 0.35^2 = 0.8775
    //   0.8 x 0.35 x 30 x 750000 x 0.8775 / 1000 = 5528.25 kN
    // 1500/5528.25 = 0.2713. The 0.808 that a k of 1.00 gives is not the
    // clause's k: 0.80 is, for a wall restrained against rotation at both ends.
    expect(d.capacityKn, closeTo(5528.25, 0.5));
    expect(d.utilisation, closeTo(0.2713, 1e-3));
    expect(_row(d, 'axial_6_56').verdict, CheckVerdict.pass);
  });

  test('the two vertical rows measure the same total, each against its own floor',
      () {
    // Distributed 1875 + the two ends 1608.5 = 3483.5 mm2.
    //   steel_min: against the 6-5 minimum, Table 6-14 row 0.40 % of Ac =
    //     3000 mm2, never below 0.50 % of A_creq (1017.5 mm2 here).
    //   total_vertical_floor_6_5: against 0.40 % of Ac = 3000 mm2, the code's
    //     absolute floor on the total vertical steel (6-5-2-2-1, p.6-61), which
    //     holds for every wall and not only a seismic one.
    // Same quantity, same limit here, and both pass - the rows no longer
    // measure the distributed steel against a floor for the whole section.
    expect(_row(d, 'steel_min').value, closeTo(3483.5, 0.1));
    expect(_row(d, 'steel_min').limit, closeTo(3000, 1e-6));
    expect(_row(d, 'steel_min').verdict, CheckVerdict.pass);
    expect(_row(d, 'total_vertical_floor_6_5').value, closeTo(3483.5, 0.1));
    expect(_row(d, 'total_vertical_floor_6_5').limit, closeTo(3000, 1e-6));
    expect(_row(d, 'total_vertical_floor_6_5').verdict, CheckVerdict.pass);
  });

  test('concentrated steel: 4 x 16 = 804 mm2 against 0.2 % of Ac = 1500', () {
    // 6-8-3-3-3 (ب) (ج) p.6-91: at each end, 0.2 % of the gross section inside
    // the critical region and 0.1 % outside it, bar not below 12 mm.
    //   one end: 4 x pi/4 x 16^2 = 804.2 mm2
    //   0.2 % x 750000 = 1500 mm2, 0.1 % = 750 mm2
    // The end bars run the full height, so the critical region governs: 804.2
    // is below 1500 and the row fails. 8 x 16 = 1608.5 per end would pass, and
    // both ends at 0.2 % is the 0.40 % the total row measures.
    expect(_row(d, 'seismic_concentrated').value, closeTo(804.2, 0.1));
    expect(_row(d, 'seismic_concentrated').limit, closeTo(1500, 1e-6));
    expect(_row(d, 'seismic_concentrated').verdict, CheckVerdict.fail);
  });
}
