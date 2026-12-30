// The pile decision and the cap, from the model and the soil.
//
// What these cases hold, in the order the engine decides it: the type comes
// from the bearing layer, the capacity from the layers, the count from the
// column's service load over that capacity, the cap's size from the count and
// the practice spacing, and every one of them stops by name when the project
// has not entered what it needs.

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/input/tools/foundation_steel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import '../fixtures/cover_fixture.dart';

Borehole _clayHole() => const Borehole(
  id: 'BH1',
  xM: 0,
  yM: 0,
  gwtDepthM: 6,
  layers: <SoilLayer>[
    SoilLayer(
      fromM: 0,
      toM: 2,
      kind: SoilKind.fill,
      sptN: 4,
      gammaKnm3: 17,
    ),
    SoilLayer(
      fromM: 2,
      toM: 9,
      kind: SoilKind.clay,
      cuKpa: 60,
      gammaKnm3: 18,
    ),
    SoilLayer(
      fromM: 9,
      toM: 20,
      kind: SoilKind.sand,
      sptN: 25,
      phiDeg: 32,
      gammaKnm3: 19,
    ),
  ],
);

Borehole _sandHole() => const Borehole(
  id: 'BH1',
  xM: 0,
  yM: 0,
  gwtDepthM: 20,
  layers: <SoilLayer>[
    SoilLayer(
      fromM: 0,
      toM: 15,
      kind: SoilKind.sand,
      sptN: 8,
      phiDeg: 29,
      gammaKnm3: 18,
    ),
  ],
);

PileDesignConfig _config({
  List<Borehole>? soil,
  double foundingDepthM = 2,
  double? serviceRatio = 1.45,
  double? aggregateMm = 20,
}) => PileDesignConfig(
  exposureSection: ExposureSection.second,
  soil: soil ?? <Borehole>[_clayHole()],
  foundingDepthM: foundingDepthM,
  aggregateMm: aggregateMm,
  fcu: 30,
  fy: 400,
  serviceRatio: serviceRatio,
);

void main() {
  test('the count is the service load over the capacity, never a table', () {
    final r = decidePile(config: _config(), factoredKN: 3000);
    final d = r.decision;
    expect(d, isNotNull, reason: '${r.missing} ${r.refused}');

    // The service load is the factored one over the project's ratio.
    expect(d!.serviceKN, closeTo(3000 / 1.45, 1e-9));
    // The count is the ceiling of the load over the capacity at the length the
    // tip is set at, so one pile less would be over the capacity.
    expect(d.count, (d.serviceKN / d.capacityKN).ceil());
    expect(d.count, greaterThanOrEqualTo(1));
    // Stiff clay at the founding level is the under-reamed pile's own case.
    expect(d.type, PileType.underReamed);
    expect(d.typeFromSoil, isTrue);
    // The tip is below the founding level and inside the borehole.
    expect(d.tipDepthM, greaterThan(2));
    expect(d.tipDepthM, lessThanOrEqualTo(20));
    expect(d.tipLayer, isNotNull);
  });

  test('a heavier column takes more piles, and the count is the only thing '
      'that moves', () {
    final light = decidePile(config: _config(), factoredKN: 1500).decision!;
    final heavy = decidePile(config: _config(), factoredKN: 6000).decision!;
    expect(heavy.count, greaterThan(light.count));
    // Same soil, same diameter: the capacity of one pile is the soil's number
    // and does not follow the load.
    expect(heavy.diameterMm, light.diameterMm);
    expect(heavy.type, light.type);
  });

  test('loose sand takes the driven pile, and the diameter is labelled '
      'practice', () {
    final d = decidePile(config: _config(soil: <Borehole>[_sandHole()]), factoredKN: 2000)
        .decision!;
    expect(d.type, PileType.drivenPrecast);
    expect(d.diameterFromSoil, isTrue);
    expect(
      d.notes.any((String n) => n.contains('practice')),
      isTrue,
      reason: 'a diameter this file chose has to say it is practice',
    );
  });

  test('nothing is designed on a missing input, and each is named', () {
    final noSoil = decidePile(
      config: _config(soil: const <Borehole>[]),
      factoredKN: 3000,
    );
    expect(noSoil.decision, isNull);
    expect(noSoil.missing, contains('the boreholes'));

    final noRatio = decidePile(
      config: _config(serviceRatio: null),
      factoredKN: 3000,
    );
    expect(noRatio.decision, isNull);
    expect(
      noRatio.missing.any((String m) => m.contains('dead-to-live')),
      isTrue,
    );

    // The sample soil is refused rather than designed on.
    final sample = decidePile(
      config: _config(
        soil: const <Borehole>[
          Borehole(id: 'S', xM: 0, yM: 0, gwtDepthM: 10, isSample: true, layers: <SoilLayer>[
            SoilLayer(fromM: 0, toM: 10, kind: SoilKind.clay, cuKpa: 50),
          ]),
        ],
      ),
      factoredKN: 3000,
    );
    expect(sample.decision, isNull);
    expect(sample.refused.first, contains('sample'));
  });

  test('the cap is sized on the piles it holds, and the rows are centred', () {
    final four = pileCapGeometry(
      count: 4,
      diameterMm: 600,
      coverMm: 75,
      bottomBarMm: 20,
    );
    expect(four.cols, 2);
    expect(four.rows, 2);
    // 3 diameters between centres: practice, and the row the engine checks.
    expect(four.spacingMm, 1800);
    expect(four.leastSpacingMm, closeTo(1800, 1e-9));
    // The edge is the pile's radius plus the cover and one bar.
    expect(four.edgeMm, 300 + 75 + 20);
    expect(four.widthMm, 1800 + 2 * four.edgeMm);
    expect(four.lengthMm, 1800 + 2 * four.edgeMm);
    // Symmetric about the cap's centre: the column stands on the group.
    final cx = four.fractions.map((f) => f.$1).reduce((a, b) => a + b) / 4;
    final cy = four.fractions.map((f) => f.$2).reduce((a, b) => a + b) / 4;
    expect(cx, closeTo(0.5, 1e-9));
    expect(cy, closeTo(0.5, 1e-9));

    // Five piles: three and two, each row centred, so the centroid is still
    // the column's own position.
    final five = pileCapGeometry(
      count: 5,
      diameterMm: 600,
      coverMm: 75,
      bottomBarMm: 20,
    );
    expect(five.cols, 3);
    expect(five.rows, 2);
    final fx = five.fractions.map((f) => f.$1).reduce((a, b) => a + b) / 5;
    final fy = five.fractions.map((f) => f.$2).reduce((a, b) => a + b) / 5;
    expect(fx, closeTo(0.5, 1e-9));
    expect(fy, closeTo(0.5, 1e-9));
    // A cap with more piles is wider than one with fewer.
    expect(five.widthMm, greaterThan(four.widthMm));
  });

  test('one cap per designed column, on the column\'s own load', () {
    const config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final design = workbookReferenceDesign(config);
    final out = pileCapsFromColumns(design, config: _config());

    expect(out.missing, isEmpty);
    expect(out.refused, isEmpty, reason: '${out.refused}');
    expect(out.caps, isNotEmpty);
    // One cap per column, not one per group.
    expect(out.caps.length, design.byLocation.length);

    for (final c in out.caps) {
      final base = design.byLocation
          .firstWhere((l) => l.first.code.split('-').first == c.column)
          .first;
      // The cap stands on the column's own factored load and its own section.
      expect(c.input.puKn, base.puKN);
      expect(c.input.columnXMm, base.bMm);
      expect(c.input.columnYMm, base.hMm);
      // The count, the positions and the capacity are the decision's, not a
      // second answer worked out here.
      expect(c.input.pileCount, c.geometry.count);
      expect(c.input.pileFractions!.length, c.geometry.count);
      expect(c.input.pileCapacityKn, c.capacityKN);
      // The pile loads in the design are the count's, and the cap's checks ran.
      expect(c.result, isNotNull);
      expect(c.result!.pileLoads.length, c.geometry.count);
      // The least spacing the design measured is the geometry's own. A cap of
      // one pile has no spacing to measure, and the design says so with null.
      if (c.geometry.count > 1) {
        expect(
          c.result!.minSpacing,
          closeTo(c.geometry.leastSpacingMm!, 1e-6),
        );
      }
      // The thickness starts at the code's floor and only ever grows.
      expect(
        c.thicknessMm,
        greaterThanOrEqualTo(kPileCapMinThicknessMm),
      );
    }
  });

  test('a column the frame never reached gets no cap, and is named', () {
    const config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final design = workbookReferenceDesign(config);
    // The soil's own gaps stop the design before any column is refused: the
    // whole set says which input it waits for.
    final out = pileCapsFromColumns(
      design,
      config: _config(serviceRatio: null),
    );
    expect(out.caps, isEmpty);
    expect(out.missing, isNotEmpty);
    expect(out.refused, isEmpty);
  });

  test('a one-pile cap is a bent bar, not a failed section', () {
    // The bar cannot be straight in a cap 790 mm square on a 450 mm column:
    // 95 mm from the column face to the edge against an L_d of 972. That is a
    // hook on the detail, so the row is REVIEW with both numbers and the tail
    // it owes - never FAIL, which said the concrete was wrong, and never PASS,
    // which hid a bar that does not fit straight.
    const config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final design = workbookReferenceDesign(config);
    final out = pileCapsFromColumns(design, config: _config());
    final one = out.caps.firstWhere((PileCapAtColumn c) => c.count == 1);
    expect(one.closes, isTrue, reason: 'no row is over its limit');
    expect(one.fails, isFalse);
    expect(one.needsReview, isTrue);
    final CapCheck anchor = one.result!.checks.firstWhere(
      (CapCheck k) => k.name.contains('ANCHORAGE'),
    );
    expect(anchor.verdict, CapVerdict.review);
    expect(anchor.demand, one.result!.ld);
    expect(anchor.capacity, one.result!.ldAvailable);
    expect(one.result!.anchorTailMm, greaterThan(0));
    expect(one.result!.barTotalLengthMm, greaterThan(one.result!.ldAvailable));
  });

  test('the caps that close and the caps that fail are counted apart', () {
    // The three numbers a report owes: how many caps close, how many close
    // with a review row, and how many are over a limit. A cap in the first two
    // has no failing row; only the third does.
    const config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final design = workbookReferenceDesign(config);
    final out = pileCapsFromColumns(design, config: _config());
    final closed = out.caps
        .where((PileCapAtColumn c) => c.closes && !c.needsReview)
        .length;
    final review = out.caps.where((PileCapAtColumn c) => c.needsReview).length;
    final failed = out.caps.where((PileCapAtColumn c) => c.fails).length;
    expect(closed + review + failed, out.caps.length);
    // Two, and by name. The strut and node rows did not exist before the pile
    // cap patch, and the page said the print carried no limit for the node at
    // all - so "no cap fails" was true of a check that never ran. With the rows
    // real, C9 and C16 are over the limit at the node under the column
    // (2634 kN against 2513 on a 500x500 column). That is the answer, not a
    // regression: the two caps are named here so the next reader cannot make
    // the number zero again without deleting a name.
    expect(failed, 2);
    expect(
      out.caps.where((PileCapAtColumn c) => c.fails).map((PileCapAtColumn c) => c.column).toList()..sort(),
      <String>['C16', 'C9'],
    );
    expect(closed, greaterThan(0));
    // Every cap whose rows are all within closes, and none of them sits at the
    // old ceiling: the loop stopped where the section was enough.
    for (final PileCapAtColumn c in out.caps) {
      expect(c.thicknessMm, lessThan(1500));
      expect(c.thicknessSteps, lessThan(20));
    }
  });
}
