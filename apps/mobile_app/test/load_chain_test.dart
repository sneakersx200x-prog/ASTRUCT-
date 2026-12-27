import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/load_model.dart';

import 'design_beam_weight.dart';

import 'package:astruct/loads_engine.dart';
import 'package:astruct/load_chain.dart';

import 'full_project_fixture.dart';

// Every expected number here is worked by hand from the grid, not read back
// from the chain. The grid is 3 bays of 5 m by 2 bays of 6 m at 12.853 kN/m2:
// six panels of 30 m2, twelve columns, five floors.
void main() {
  // The design and the screens read the project: with no grades, cover, loads
  // or building they refuse, and a refusal is not what these tests check.
  setUp(installFullProject);
  tearDown(clearFullProject);
  BuildingModel model({double w = 12.853, int floors = 5}) => BuildingModel(
    xSpans: const [5, 5, 5],
    ySpans: const [6, 6],
    floors: floors,
  );

  List<ChainFooting> allFootings(BuildingModel m) => [
    for (final c in m.columns)
      ChainFooting(
        code: c.id,
        columnId: c.id,
        sizeBM: 2.0,
        sizeLM: 2.0,
        designedPuKN: m.loadAtBaseOn(c) ?? 0,
      ),
  ];

  test('two openings that overlap take their union out of the panel, not their '
      'sum', () {
    final m = model(floors: 1);
    // Two 2 x 3 m holes in the first panel, sharing a 1 x 3 m strip: 6 + 6 - 3
    // = 9 m2 of missing slab, where summing them said 12.
    const openings = [
      SlabOpening(x0: 1, y0: 1, x1: 3, y1: 4, label: 'skylight'),
      SlabOpening(x0: 2, y0: 1, x1: 4, y1: 4, label: 'duct'),
    ];
    final chain = LoadChain.build(m, openings: openings);
    expect(chain.openingAreaM2, closeTo(9, 1e-9));
    // And the panel is the gross less that union: 30 - 9 = 21 m2.
    expect(chain.panelAreaM2, closeTo(180 - 9, 1e-9));
    // The union function on its own, on the same two holes.
    expect(openingsUnionArea(openings, 0, 0, 5, 6), closeTo(9, 1e-9));
    // Disjoint holes are still their sum: the same two, moved apart.
    const apart = [
      SlabOpening(x0: 0, y0: 0, x1: 2, y1: 3),
      SlabOpening(x0: 3, y0: 0, x1: 5, y1: 3),
    ];
    expect(openingsUnionArea(apart, 0, 0, 5, 6), closeTo(12, 1e-9));
  });

  test('the beam, the wall and the column enter the design chain at the dead '
      'factor', () {
    // A one-storey building, so the three weights are one of each and the
    // arithmetic is the chain's own.
    final m = model(floors: 1);
    final loads = m.loads;
    final lengths = {for (final c in m.columns) c.id: 3.1};
    final serviceAreal = (loads.totalDeadKnm2 ?? 0) + (loads.liveKnm2 ?? 0);
    final design = LoadChain.build(
      m,
      columnLengthsM: lengths,
      wallKnm2: loads.wallKnm2,
      wallHeightM: loads.wallHeightM,
    );
    // The same chain with the areal load before the factors: the service one.
    final service = LoadChain.build(
      m,
      columnLengthsM: lengths,
      wallKnm2: loads.wallKnm2,
      wallHeightM: loads.wallHeightM,
      arealKnm2Override: serviceAreal,
      weighAtDesignFactors: false,
    );
    // The three stages are found by the label the chain gives them, not by a
    // constant this file cannot see.
    String stageId(LoadChain c, String label) =>
        c.elements.firstWhere((e) => e.label == label).id;
    double from(LoadChain c, String label) =>
        c.links.where((l) => l.from == stageId(c, label)).fold(0.0, (a, l) => a + l.loadKN);

    // All three are dead load, so the design chain carries each of them at the
    // dead factor and the service chain at 1.0. Before this they were the same
    // number in both chains, which is how a column came to be designed on its
    // slab at 1.4D + 1.6L and on everything standing above it at 1.0.
    expect(
      from(design, 'Beam self weight'),
      closeTo(from(service, 'Beam self weight') * loads.deadFactor, 1e-9),
      reason: 'the beams own weight is dead load',
    );
    expect(
      from(design, 'Walls'),
      closeTo(from(service, 'Walls') * loads.deadFactor, 1e-9),
      reason: 'the wall is dead load',
    );
    expect(
      from(design, 'Column self weight'),
      closeTo(from(service, 'Column self weight') * loads.deadFactor, 1e-9),
      reason: 'the column is dead load',
    );
    // Each weight is a real number, so none of the three comparisons above is
    // 0 against 0.
    for (final id in ['Beam self weight', 'Walls', 'Column self weight']) {
      expect(from(service, id), greaterThan(0), reason: id);
    }
  });

  test('a panel splits into two triangles and two trapezoids that add up', () {
    final chain = LoadChain.build(model());
    // 5 x 6 m panel: short side 5, long 6, ratio 1.2 so it is two-way.
    // triangle = 5^2/4 = 6.25 m2 each, trapezoid = 5(12 - 5)/4 = 8.75 m2 each.
    final fromS1 = chain.links.where((l) => l.from == 'S1').toList();
    expect(fromS1.length, 4);
    final areas = [for (final l in fromS1) l.areaM2]..sort();
    expect(areas[0], closeTo(6.25, 1e-9));
    expect(areas[1], closeTo(6.25, 1e-9));
    expect(areas[2], closeTo(8.75, 1e-9));
    expect(areas[3], closeTo(8.75, 1e-9));
    // 6.25 + 6.25 + 8.75 + 8.75 = 30 m2, the panel's whole area.
    expect(areas.fold(0.0, (a, b) => a + b), closeTo(30.0, 1e-9));
    // And the force follows the area: 8.75 x 12.853 = 112.46375 kN
    final trapezoid = fromS1.firstWhere((l) => (l.areaM2 - 8.75).abs() < 1e-9);
    expect(trapezoid.loadKN, closeTo(112.46375, 1e-9));
  });

  test('a long panel is a one-way strip and the short span carries it', () {
    // 3 m by 9 m: ratio 3, so one-way across the 3 m direction.
    final chain = LoadChain.build(
      BuildingModel(xSpans: const [3], ySpans: const [9], floors: 1),
    );
    final fromS1 = chain.links.where((l) => l.from == 'S1').toList();
    expect(fromS1.length, 2);
    for (final l in fromS1) {
      expect(l.areaM2, closeTo(13.5, 1e-9)); // half of 27
      expect(l.basis, contains('one-way'));
    }
    // The two beams it goes to are the ones running in Y, on X lines 1 and 2.
    expect(fromS1.map((l) => l.to).toSet(), {'B3', 'B4'});
  });

  test('every column receives exactly its own tributary area', () {
    final m = model();
    final chain = LoadChain.build(m);
    for (final c in m.columns) {
      final got = chain.pathsTo(c.id).fold(0.0, (a, p) => a + p.areaM2);
      expect(
        got,
        closeTo(c.tributaryM2, 1e-9),
        reason: '${c.id} (${c.kind}) should receive ${c.tributaryM2} m2',
      );
    }
    // The areas add up to the plan: 15 x 12 = 180 m2.
    final total = [
      for (final c in m.columns)
        chain.pathsTo(c.id).fold(0.0, (a, p) => a + p.areaM2),
    ].fold(0.0, (a, b) => a + b);
    expect(total, closeTo(180.0, 1e-9));
  });

  test('the area of S1 that reaches C1 through B7 is a quarter of the panel', () {
    final chain = LoadChain.build(model());
    // S1's trapezoid share of 8.75 m2 goes to B10, and half of it lands on C1.
    final path = chain.pathOf(panelId: 'S1', beamId: 'B10', columnId: 'C1');
    expect(path, isNotNull);
    expect(path!.areaM2, closeTo(4.375, 1e-9));
    // 4.375 x 12.853 = 56.231875 kN
    expect(path.loadKN, closeTo(56.231875, 1e-9));
  });

  test('what the slabs put in is what the soil takes', () {
    final m = model();
    final chain = LoadChain.build(m, footings: allFootings(m));
    // 6 panels x 30 m2 x 12.853 = 2313.54 kN a floor, 11567.7 kN over five.
    // What the beams add a floor is worked from the design's depth, and what
    // the columns and the soil take is the two together: 12913.95 when the
    // beam was 500 mm deep, 13195.2 when it is 700.
    // The beams' weight is dead load, so the chain carries it at the dead
    // factor now: 5 x (2313.54 + 1.4 x 252.375) = 13334.325, where it used to
    // be 12829.575 with the beams at 1.0.
    final beams = m.deadFactor * beamWeightPerFloor(m);
    final total = 5 * ((chain.panelTotalKN ?? 0) + beams);
    expect(chain.panelTotalKN, closeTo(2313.54, 1e-9));
    expect(chain.columnTotalBaseKN, closeTo(total, 1e-9));
    expect(chain.soilTotalKN, closeTo(total, 1e-9));
    expect(chain.beamWeightKN, closeTo(beams, 1e-9));
    expect(chain.differenceKN, closeTo(0, 1e-9));
    expect(chain.noPathKN, closeTo(0, 1e-9));
    // The panels balance to the kN. The chain is not "conserved" here: no
    // column length was given, so the columns' own weight is not in it, and a
    // chain missing an input is not a chain that passed - its stages say "not
    // computed" and it is not called balanced.
    expect(chain.complete, isFalse);
    expect(chain.conserved, isNull);
  });

  test('a column with no footing is named, not dropped', () {
    final m = model();
    final only = allFootings(m).take(4).toList();
    final chain = LoadChain.build(m, footings: only);
    // What the four footings take is an allocation inside the chain - the
    // reactions of their columns plus the beams' weight - so the test does not
    // re-derive it. What it holds is the law: the part that reaches soil plus
    // the part that has no path make the whole, and both are non-zero.
    // At the dead factor, as the chain carries it: the beams' weight is dead.
    final total =
        5 * ((chain.panelTotalKN ?? 0) + m.deadFactor * beamWeightPerFloor(m));
    expect(chain.soilTotalKN, greaterThan(0));
    expect(chain.noPathKN, greaterThan(0));
    expect(chain.soilTotalKN + chain.noPathKN, closeTo(total, 1e-6));
    expect(chain.differenceKN, closeTo(0, 1e-6));
    // Not conserved: no column length was given, so the columns' own weight is
    // missing from the base and the chain says so rather than passing.
    expect(chain.conserved, isNull);
  });

  test('a line\'s reactions are the solver\'s, and they add up to its load', () {
    final m = model();
    final chain = LoadChain.build(m);
    // The first X line: B1, B2, B3 between columns C1, C4, C7, C10.
    final lineLoad = ['B1', 'B2', 'B3'].fold(
      0.0,
      (a, id) => a + chain.arrivingAt(id).fold(0.0, (x, l) => x + l.loadKN),
    );
    final reactions = [
      for (final c in ['C1', 'C4', 'C7', 'C10'])
        chain
            .arrivingAt(c)
            .where((l) => ['B1', 'B2', 'B3'].contains(l.from))
            .fold(0.0, (a, l) => a + l.loadKN),
    ];
    // Equilibrium: the line carries its panels' 3 x 80.33125 = 240.99375 kN
    // plus its own weight, which is the net depth below the slab over its three
    // 5 m spans and five floors. At 500 mm deep that was 33.75 kN; at 700 it is
    // 52.5, and the supports take the sum either way.
    final depthMm = m.beamDepthPerLine['X1'] ?? m.beamDepthM * 1000;
    final net = depthMm / 1000 - m.slabThicknessM;
    // At the dead factor: the line's own weight is dead load, and the chain
    // now says so. 1.4 x 33.75 = 47.25 where the line is 500 mm deep.
    final own =
        3 * m.beamWidthM * (net > 0 ? net : 0.0) * 25.0 * 5 * m.deadFactor;
    expect(lineLoad, closeTo(240.99375 + own, 1e-6));
    expect(reactions.fold(0.0, (a, b) => a + b), closeTo(lineLoad, 1e-6));
    // And they are not four equal quarters: a continuous beam's interior
    // supports take more than its ends, which is the whole reason half-and-half
    // was wrong.
    expect(reactions[1], greaterThan(reactions[0]));
    expect(reactions[2], greaterThan(reactions[3]));
  });

  test('every element in the middle balances, and the checks say so', () {
    final m = model();
    final chain = LoadChain.build(m, footings: allFootings(m));
    for (final c in chain.checks) {
      expect(
        c.differenceKN.abs(),
        lessThanOrEqualTo(LoadChain.toleranceKN),
        reason: '${c.elementId}: ${c.inKN} in, ${c.outKN} out',
      );
    }
    expect(chain.checks, isNotEmpty);
  });

  test('the design load a footing was given is kept beside the chain load', () {
    final m = model();
    final footings = [
      for (final c in m.columns)
        ChainFooting(
          code: c.id,
          columnId: c.id,
          sizeBM: 2.0,
          sizeLM: 2.0,
          // A made-up Pu: the point is that the two are not merged.
          designedPuKN: 999,
        ),
    ];
    final chain = LoadChain.build(m, footings: footings);
    expect(chain.designedPuFor('C1'), 999);
    final base = chain.arrivingAt('C1').fold(0.0, (a, l) => a + l.loadKN);
    // C1 is an end support of two continuous lines, so it takes less than its
    // 7.5 m2 tributary would at the areal load: its panels' share plus the
    // weight of the beam it carries, a floor. The base is that over five, and
    // it leaves the column to its footing; the footing's own made-up 999 is
    // kept beside it and never merged into it.
    expect(base, greaterThan(0));
    expect(chain.designedPuFor('C1'), 999);
    final toFooting = chain.leavingFrom('C1').single;
    expect(toFooting.loadKN, closeTo(5 * base, 1e-9));
  });
  _completenessTests(model, allFootings);
}

// The rule the whole chain follows: an input that is not there makes the
// stages that need it null, and a null stage is never called balanced.
void _completenessTests(
  BuildingModel Function({double w, int floors}) model,
  List<ChainFooting> Function(BuildingModel) allFootings,
) {
  test('with every length given, the chain is complete and conserved', () {
    final m = model();
    final chain = LoadChain.build(
      m,
      footings: allFootings(m),
      columnLengthsM: {for (final c in m.columns) c.id: 16.729},
    );
    expect(chain.complete, isTrue);
    expect(chain.conserved, isTrue);
    expect(chain.stages.every((s) => s.totalKN != null), isTrue);
  });

  test('without the lengths, the stages that need them are null', () {
    final m = model();
    final chain = LoadChain.build(m, footings: allFootings(m));
    final stages = {for (final s in chain.stages) s.name: s};
    expect(chain.complete, isFalse);
    expect(chain.conserved, isNull);
    expect(stages["Columns' own weight"]!.totalKN, isNull);
    expect(stages["Columns' own weight"]!.notComputed, contains('no length'));
    expect(stages['Footings']!.totalKN, isNull);
    expect(stages['Soil']!.totalKN, isNull);
    // The stages that do not need a length still have their numbers.
    expect(stages['Slab']!.totalKN, isNotNull);
    expect(stages['Columns']!.totalKN, isNotNull);
  });

  test(
    'no slab load, no chain: the first stage is null and so is the last',
    () {
      // No loads entered: the chain has nothing to start from.
      final m = BuildingModel(
        xSpans: const [5, 5, 5],
        ySpans: const [6, 6],
        floors: 5,
        loads: LoadModel.of(
          const LoadsInputs(gConc: 25, tSlab: 140),
          slabThicknessM: 0.14,
          wallKnm2: 11.024 / 2.96,
          wallHeightM: 2.96,
        ),
      );
      final chain = LoadChain.build(
        m,
        footings: allFootings(m),
        columnLengthsM: {for (final c in m.columns) c.id: 16.729},
      );
      final stages = {for (final s in chain.stages) s.name: s};
      expect(stages['Slab']!.totalKN, isNull);
      expect(stages['Slab']!.notComputed, contains('design load'));
      expect(stages['Beams']!.totalKN, isNull);
      expect(chain.conserved, isNull);
    },
  );
}
