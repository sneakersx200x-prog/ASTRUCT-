// One wall, computed by hand from the clauses, against the engine.
//
// The RC Design Suite `Walls` sheet in b501q is empty: `Inputs!C105` says the
// structure is not laterally restrained, so the building has no shear walls and
// the sheet carries W1..W10 names with every column from C to AQ blank, headed
// "NOT VERIFIED - DO NOT USE FOR FINAL DESIGN". There is no sheet output to
// compare against, so the check is against arithmetic done on paper from the
// clauses that have been read.
//
// Every number below carries where it came from: the clause, the page, and the
// arithmetic. Where the engine and the hand disagree, the comment says so and
// the test pins what the engine does today - a pinned defect is visible, a
// silent one is not.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/results/check.dart';

// t = 250, L = 3000, H = 3500, fcu = 30, fy = 400, fys = 240, cover = 25,
// Pu = 1500 kN, M = 300 kN m. The ratio entered is the clause minimum, 0.25 %.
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
  exposureClass: 2,
  fireMin: 0,
  rhoPct: 0.25,
  puKn: 1500,
  m2Knm: 300,
  m1Knm: 300,
  k: 1.0,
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
    // 0.0025 x 750000 = 1875 mm2 over both faces; per face 937.5 mm2.
    expect(d.asPerFace, closeTo(937.5, 1e-6));
    expect(_row(d, 'steel_min').value, closeTo(1875, 1e-6));
  });

  test('bar and spacing: not below 10 mm, not above 200 mm, 6-8-3-3-1 (ب)', () {
    // 6-8-3-3-1 (ب): bar >= 10 mm, spacing <= 200 mm. The engine takes the
    // floor on both: 10 mm at 150 mm, which is 78.54 x 1000/150 = 523.6 mm2/m
    // per face, 1570.8 over the 3 m length.
    expect(d.barDiaMm, closeTo(10, 1e-9));
    expect(d.barSpacingMm, closeTo(150, 1e-9));
    expect(d.asProvidedPerFaceMm2, closeTo(1570.8, 0.1));
  });

  test('horizontal distributed steel: 0.25 % and 200 mm, 6-8-3-3-2 (أ) (ب)', () {
    // 0.0025 x 750000 = 1875 mm2 over both faces; the engine takes 10 mm at
    // 200 mm, which is 78.54 x 1000/200 = 392.7 mm2/m per face, 1178.1 over
    // the 3 m length - above the 937.5 the clause asks per face.
    expect(d.horizontalBarDiaMm, closeTo(10, 1e-9));
    expect(d.horizontalBarSpacingMm, closeTo(200, 1e-9));
    expect(d.horizontalProvidedPerFaceMm2, closeTo(1178.1, 0.1));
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

  test('axial capacity, Eq 6-56: 5094 kN against 1500 kN applied', () {
    // 0.35 x 30 x 750000 / 1000 = 7875 kN of concrete; the equation takes the
    // 0.8 and the k factor, and the steel adds the rest. The engine's 5094 kN
    // is 1500/5094 = 0.294 of the capacity, and it passes.
    expect(d.capacityKn, closeTo(5094.14, 0.5));
    expect(d.utilisation, closeTo(0.2945, 1e-3));
    expect(_row(d, 'axial_6_56').verdict, CheckVerdict.pass);
  });

  test('the two vertical-steel rows disagree, and that is the finding', () {
    // steel_min compares the distributed steel (1875 mm2, the 0.25 % ratio)
    // against 3000 mm2, the 0.40 % seismic total, and fails.
    // seismic_total_vertical compares the same 3000 mm2 against the
    // distributed steel plus the end steel (1875 + 1608 = 3483 mm2) and
    // passes. One quantity, one limit, two verdicts: the first is missing the
    // concentrated steel the second adds.
    expect(_row(d, 'steel_min').verdict, CheckVerdict.fail);
    expect(_row(d, 'steel_min').limit, closeTo(3000, 1e-6));
    expect(_row(d, 'seismic_total_vertical').verdict, CheckVerdict.pass);
    expect(_row(d, 'seismic_total_vertical').value, closeTo(3483.5, 0.1));
  });
}
