// Concrete, the bill and the cost card, each added up by hand.
//
// The small model is 4 m x 5 m, two floors, a 150 mm slab, 400 mm columns and
// 250 mm beams:
//
//   slab  = 4 x 5 x 0.150 x 2 floors                     = 6.000 m3
//   beams = 0.250 x (0.400 - 0.150) x (4 - 0.4)          = 0.2250 m3  X line
//           0.250 x (0.400 - 0.150) x (5 - 0.4)          = 0.2875 m3  Y line
//           (0.2250 + 0.2875) x 2 floors                 = 1.0250 m3
//
// The lengths are between column faces because the columns already count their
// own section over their full height, and the slab already counts the strip
// over each beam.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/project_cost.dart';
import 'package:astruct/engine/design/quantities/project_materials.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/quantities/steel_quantities.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

const MixInputs hisBlock = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 4.0,
  sandPercent: 38.0,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.65,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 1.5,
  k: 1.64,
  maxWaterCement: 0.55,
  admixturePercent: 0.0,
);

const MaterialInputs hisMaterials = MaterialInputs(
  openingsPercent: 20,
  externalBrick: BrickType.red25x12x6,
  internalBrick: BrickType.hollowRed25x12x12,
  brickWastePercent: brickWastePercentFromSheet,
  externalThicknessMm: 250,
  internalThicknessMm: 120,
  wallHeightM: 2.6,
  internalWallLengthPerM2: 0.3,
  plasterThicknessMm: 20,
  floorMortarThicknessMm: 30,
  sandFillThicknessMm: 60,
  masonryMortar: MortarMix.oneToFour,
  plasterMortar: MortarMix.oneToThree,
  mix: hisBlock,
);

BuildingModel smallModel() => BuildingModel(
  xSpans: const <double>[4],
  ySpans: const <double>[5],
  floors: 2,
  slabThicknessM: 0.15,
  columnSideM: 0.4,
  beamWidthM: 0.25,
  beamWidthMmPerLine: const <String, double>{
    'X1': 250,
    'X2': 250,
    'Y1': 250,
    'Y2': 250,
  },
);

Project projectWithHisValues() {
  final p = Project(name: 'default model');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  hisMaterials.saveTo(p);
  return p;
}

void main() {
  group('the concrete measure', () {
    test('the slab is the floor area at its thickness, over the floors', () {
      final slab = slabPart(smallModel());
      expect(slab.volumeM3, closeTo(6.0, 1e-12));
      expect(slab.designed, isTrue);
    });

    test('a beam is its width by the depth below the slab by the clear span',
        () {
      // Four beam lines on a one-bay grid: two running in X, each 4 m, and two
      // in Y, each 5 m.
      final beams = beamPart(smallModel(), <String, double>{
        'X1': 400,
        'X2': 400,
        'Y1': 400,
        'Y2': 400,
      });
      // (2 x 0.250 x 0.250 x 3.6) + (2 x 0.250 x 0.250 x 4.6) = 0.450 + 0.575
      // = 1.025 m3 a floor, 2.050 m3 over two floors.
      expect(beams.volumeM3, closeTo(2.05, 1e-12));
    });

    test('a line with no designed depth leaves the beams unmeasured, named',
        () {
      final beams = beamPart(smallModel(), <String, double>{'X1': 400});
      expect(beams.volumeM3, isNull, reason: 'a partial measure is not a total');
      expect(beams.missing, contains('3 of 4'));
      expect(beams.missing, contains('Y1'));
    });

    test('a slab with no thickness is missing, not zero', () {
      final none = BuildingModel(
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        slabThicknessM: 0,
      );
      final slab = slabPart(none);
      expect(slab.volumeM3, isNull);
      expect(slab.missing, contains('thickness'));
    });
  });


  group('the slabs, panel by panel', () {
    final project = projectWithHisValues();
    project.setValue('cover', 'slab', 20);
    final model = BuildingModel(
      inputs: ProjectInputs(
        project: project,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final slabs = slabPanelsForModel(model);

    test('every panel of the grid is designed, with its own continuity', () {
      expect(slabs.missing, isEmpty);
      expect(slabs.refused, isEmpty);
      expect(slabs.panels.length, 6, reason: '3 x 2 bays');
      // An interior panel's edges are all shared; the corner's are not.
      final interior = slabs.panels.firstWhere((p) => p.i == 1 && p.j == 1);
      expect(interior.design.continuousEdgeCount, greaterThan(0));
    });

    test('a panel with no slab cover is named, not designed on a stand-in', () {
      final bare = Project(name: 'bare');
      bare.setValue('slab', 'fcu', 30);
      bare.setValue('slab', 'fy', 400);
      final none = slabPanelsForModel(
        BuildingModel(inputs: ProjectInputs(project: bare)),
      );
      expect(none.panels, isEmpty);
      expect(none.missing, contains('the slab cover'));
    });

    test('one panel\'s bars are four rows, added up by hand', () {
      final d = slabs.panels.first.design;
      final rows = slabBarSchedule(d).whereType<SlabBarRow>().toList();
      expect(
        rows.map((r) => r.role).join(' | '),
        'bottom, short | top, short | bottom, long | top, long',
      );
      // B1: 38 bars of 10 mm at 5,750 mm on the sheet's 5 mm grid:
      // 38 x 5.750 x 0.6167 = 134.7 kg.
      expect(rows[0].number, 38);
      expect(rows[0].cutMm, closeTo(5750, 1e-9));
      expect(rows[0].weightKg, closeTo(38 * 5.75 * 0.6167, 0.1));
      // The panel's four rows are its whole steel: 404.8 kg over 30 m2.
      final total = rows.fold<double>(0.0, (a, r) => a + r.weightKg);
      expect(total, closeTo(404.8, 0.5));
    });

    test('the bill carries the slabs over every floor, once', () {
      final footings = footingsForModel(
        model,
        config: const FootingsConfig(
          qAllow: 250,
          foundingDepth: 1.5,
          fcu: 30,
          fy: 400,
          serviceRatio: 1.44496908375492,
        ),
      );
      final columns = modelColumnDesign(
        model,
        ColumnsConfig(fcu: 30, fy: 400, nFloors: model.floors),
      );
      final schedule = scheduleForModel(model);
      final board = QuantityBoard.of(
        model: model,
        columns: columns,
        footings: footings,
        schedule: schedule,
        panels: slabs.panels.map((p) => p.forSchedule).toList(),
      );
      final perFloor = scheduleWithPanels(
        schedule,
        slabs.panels.map((p) => p.forSchedule).toList(),
      ).slabSteelKg;
      expect(
        board.steel.rowsOf('Slabs').fold<double>(
          0.0,
          (a, r) => a + r.totalKg,
        ),
        closeTo(perFloor * model.floors, 1e-9),
      );
      expect(board.steel.missing, isEmpty, reason: 'every family is measured');
      expect(board.steelKg, closeTo(board.steel.totalKg, 1e-12));

      // The comparison lines: the same design by the sheet's own formula,
      // printed beside the execution line and never added into the total.
      final comparison = board.steel.sheetMethod.single;
      expect(comparison.executionKg, closeTo(13398.3, 0.5));
      expect(comparison.sheetMethodKg, closeTo(10202.3, 0.5));
      expect(comparison.ratio, closeTo(1.31, 0.01));
      expect(comparison.differenceKg, closeTo(3196.0, 1.0));
      // The whole difference against the sheet's formula splits in two, and
      // the two halves are the whole: the method, then the thickness.
      final method = comparison.methodDifferenceKg;
      final thickness = comparison.thicknessDifferenceKg!;
      expect(method, closeTo(3023.1, 1.0));
      expect(thickness, closeTo(1657.6, 1.0));
      expect(
        method + thickness,
        closeTo(comparison.sheetDifferenceKg!, 1.0),
        reason: 'the split has no remainder',
      );
      final section = board.sectionById('steel')!;
      expect(section.comparisons.length, 2);
      expect(
        section.partsSum,
        closeTo(board.steelKg, 1e-9),
        reason: 'a comparison line is not a part of the bill',
      );
    });
  });

  group('the bill of quantities', () {
    final project = projectWithHisValues();
    final model = BuildingModel(
      inputs: ProjectInputs(
        project: project,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final footings = footingsForModel(
      model,
      config: const FootingsConfig(
        qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
      ),
    );
    final columns = modelColumnDesign(
      model,
      ColumnsConfig(fcu: 30, fy: 400, nFloors: model.floors),
    );
    final schedule = scheduleForModel(model);
    final board = QuantityBoard.of(
      model: model,
      columns: columns,
      footings: footings,
      schedule: schedule,
    );

    test('the project designed, so the bill has parts to add', () {
      expect(footings.results.length, 12);
      expect(columns.groups, isNotEmpty);
      expect(schedule.rows, isNotEmpty);
    });

    test('every total is the sum of the parts printed beside it', () {
      for (final s in board.sections) {
        final total = s.totalLine;
        if (total == null) continue;
        expect(
          total.amount,
          closeTo(s.partsSum, 1e-9),
          reason: 'the ${total.label} line is not the parts under it',
        );
      }
    });

    test('a comparison line is never added to the total beside it', () {
      // The trap this guards: the slabs appear as a comparison pair
      // ("execution" and "the sheet's method") while their steel is already
      // inside the main line. A reader who adds the pair to the total gets a
      // number that is neither the bill nor the design, and nothing on the page
      // stops him. So the total must equal the parts, and must NOT equal the
      // parts plus the comparisons.
      for (final s in board.sections) {
        final total = s.totalLine;
        if (total == null) continue;
        final comparisons = s.comparisons.fold<double>(
          0.0,
          (a, l) => a + l.counted,
        );
        if (comparisons == 0) continue;
        expect(
          total.amount,
          closeTo(s.partsSum, 1e-9),
          reason: '${s.heading}: the total is not the parts',
        );
        final withComparisons = (total.amount ?? 0) - (s.partsSum + comparisons);
        expect(
          withComparisons.abs() > 1e-6,
          isTrue,
          reason:
              '${s.heading}: the comparisons are being added to the total - '
              'they are a second reading of the same members, not more members',
        );
      }
    });

    test('every line says whether it is measured or allowed', () {
      // A coefficient read as a measurement is a number nobody can re-add going
      // into a price. The waste is the only coefficient among the steel items,
      // and the two coefficients the bill carries are listed in one place with
      // where they come from.
      final steel = board.sectionById('steel')!;
      final coefficients = steel.lines
          .where((l) => l.basis == QuantityBasis.coefficient)
          .map((l) => l.id)
          .toList();
      expect(coefficients.join(','), 'steel_waste');
      for (final line in steel.lines.where((l) => !l.isComparison)) {
        expect(
          line.basis == QuantityBasis.measured ||
              line.basis == QuantityBasis.coefficient,
          isTrue,
          reason: '${line.id} has no basis',
        );
      }
      // Every allowance names where it comes from: a rate with no source is a
      // number the bill cannot defend.
      expect(board.approximations.length, greaterThanOrEqualTo(2));
      for (final a in board.approximations) {
        expect(a.length, greaterThan(30), reason: 'no source in: $a');
        expect(
          a.contains('Tables!C81') || a.contains('sheet'),
          isTrue,
          reason: 'an allowance with no source: $a',
        );
      }
    });

    test('one call builds the same bill the designs built by hand', () {
      // The screen's entry point: a model and nothing else. It must be the same
      // bill, to the kilogram - a second path that decides which design feeds
      // the bill would disagree with this one the day either changed.
      final byCall = QuantityBoard.forModel(
        model.copyWith(),
        columnsConfig: ColumnsConfig(fcu: 30, fy: 400, nFloors: model.floors),
        footingsConfig: const FootingsConfig(
          qAllow: 250,
          foundingDepth: 1.5,
          fcu: 30,
          fy: 400,
          serviceRatio: 1.44496908375492,
        ),
      );
      expect(byCall.concreteM3, closeTo(board.concreteM3, 1e-9));
      expect(byCall.steelKg, closeTo(board.steelKg, 1e-6));
      expect(byCall.inventory.counted.length, board.inventory.counted.length);
      expect(
        byCall.inventory.notRepresented.length,
        board.inventory.notRepresented.length,
      );
    });

    test('the concrete total is the parts, and the bill\'s own number', () {
      expect(board.concreteM3, closeTo(board.concrete.totalM3, 1e-12));
      expect(
        board.concreteM3,
        closeTo(
          footings.totalConcreteM3 +
              footings.results.fold<double>(0.0, (a, r) => a + r.leanM3) +
              columns.concreteM3 +
              slabPart(model).volumeM3! +
              // The sections the design produced, carried into the model: the
              // measure reads designed sections, never the inputs he typed.
              beamPart(
                model.withDesign(),
                model.beamDepthPerLine,
              ).volumeM3!,
          1e-9,
        ),
      );
    });

    test('the steel by family adds up to the bill, and the families sum', () {
      // The same rows added up the other way: what each element's own schedule
      // comes to. The families must add up to the bill, because they are the
      // same rows and not a second measure of them.
      final byElement = board.steel.byElement;
      expect(byElement.length, greaterThan(1));
      final total = byElement.fold<double>(0.0, (a, f) => a + f.totalKg);
      expect(total, closeTo(board.steel.totalKg, 1e-6));
      // And item by item, the families are the bill's items.
      for (final item in SteelItem.values) {
        final sum = byElement.fold<double>(0.0, (a, f) => a + f.kgOf(item));
        if (item == SteelItem.waste) {
          // The allowance is a share of each family, worked out in the family.
          continue;
        }
        expect(sum, closeTo(board.steel.kgOf(item), 1e-6), reason: item.name);
      }
    });

    test('the steel is the five items, and the allowance is on four of them',
        () {
      final steel = board.steel;
      // main: the footings' mesh + the columns' bars over their own heights +
      // the schedule's bars over the floors. Each is the design's own number.
      final footingMesh =
          footings.results.fold<double>(0.0, (a, r) => a + r.kgMesh);
      final columnMain =
          columns.groups.fold<double>(0.0, (a, g) => a + g.mainNetKg);
      expect(
        steel.kgOf(SteelItem.main),
        closeTo(footingMesh + columnMain + schedule.steelKg * model.floors, 1e-9),
      );
      // stirrups: the column ties, and the beam tie the schedule left out.
      final columnTies =
          columns.groups.fold<double>(0.0, (a, g) => a + g.stirrupSteelKg);
      // The schedule is one storey, so the beam tie is multiplied by the floor
      // count in the same place the bars are.
      final beamTies = schedule.rows.fold<double>(
            0.0,
            (a, r) => a + r.stirrupKg * r.spanCount,
          ) *
          model.floors;
      expect(
        steel.kgOf(SteelItem.stirrups),
        closeTo(columnTies + beamTies, 1e-9),
      );
      // laps: the column's storey splice, inside its own steel and split out.
      final columnLaps =
          columns.groups.fold<double>(0.0, (a, g) => a + g.lapKg);
      expect(steel.kgOf(SteelItem.laps), closeTo(columnLaps, 1e-9));
      // anchorage: the footings' dowels plus the beams' Ld + 0.30 d.
      final dowels =
          footings.results.fold<double>(0.0, (a, r) => a + r.kgDowels);
      expect(steel.kgOf(SteelItem.anchorage), greaterThan(dowels));
      // the allowance is a percentage of the four measured items, once.
      expect(
        steel.kgOf(SteelItem.waste),
        closeTo(steel.measuredKg * 0.08, 1e-9),
      );
      expect(steel.totalKg, closeTo(steel.measuredKg + steel.kgOf(SteelItem.waste), 1e-9));
      expect(board.steelKg, closeTo(steel.totalKg, 1e-12));
    });

    test('a beam bar is cut at its net length plus its anchorage, by hand', () {
      // 2 T16 over one 5 m span, Ld 800 mm from the row's own code length:
      // anchorage = 2 bars x 2 ends x (0.800 + 0.30 x 0.016) x 16^2/162.2
      //           = 2 x 2 x 0.8048 x 1.5783 = 5.081 kg
      final row = ScheduleRow(
        mark: 'B1',
        member: 'Beam B1',
        section: '250×500',
        bottomBars: '2 T16',
        topBars: '2 T12 cont',
        topLayers: 1,
        stirrups: 'T8@200',
        steelKg: 2 * 5 * 1.5783 + 2 * 5 * 0.8881,
        status: '',
        ldBottomMm: 800,
        ldTopMm: 800,
        availableMm: 0,
        ldCodeMm: 800,
        ldRequiredMm: 800,
        ldLeftMm: 0,
        anchorage: '',
        bars: const <ScheduleBarGroup>[
          ScheduleBarGroup(
            position: 'bottom',
            count: 2,
            diameterMm: 16,
            lengthM: 5,
            netKg: 15.783,
          ),
          ScheduleBarGroup(
            position: 'top continuous',
            count: 2,
            diameterMm: 12,
            lengthM: 5,
            netKg: 8.881,
          ),
        ],
        stirrupKg: 6.5,
        spanCount: 1,
        spanM: 5,
      );
      final steel = SteelQuantities.of(
        model: model,
        columns: ColumnsDesign(const ColumnsConfig(), const <ColumnLocation>[]),
        footings: FootingsDesign(
          const FootingsConfig(),
          const <FootingInput>[],
        ),
        schedule: BarSchedule(rows: <ScheduleRow>[row], note: ''),
        fy: 400,
        storeys: 1,
      );
      final beam = steel.rowsOf('Beams').single;
      expect(beam.kgOf(SteelItem.main), closeTo(row.steelKg, 1e-9));
      expect(beam.kgOf(SteelItem.stirrups), closeTo(6.5, 1e-9));
      // 2 x 2 x 0.8048 x 1.5783 = 5.0809 for the bottom, and the same rule on
      // the T12: 2 x 2 x (0.800 + 0.0036) x 0.8877 = 2.8525.
      expect(beam.kgOf(SteelItem.anchorage), closeTo(5.0803 + 2.8537, 0.01));
      expect(beam.kgOf(SteelItem.laps), 0,
          reason: '5 m plus anchorage is inside the 12 m stock');
    });

    test('a family with no design is named, and adds nothing', () {
      final slabs = board
          .sectionById('steel')!
          .parts
          .firstWhere((l) => l.id == 'steel_missing_slabs');
      expect(slabs.amount, isNull);
      expect(slabs.missing, contains('no slab panel has been designed'));
      expect(slabs.counted, 0);
      final cap = board.concrete.byId('pile_cap')!;
      expect(cap.designed, isFalse);
      expect(cap.missing, isNotNull);
      // A family the engine does not design at all: its own line, with the
      // sheet's figure named, so a negative in the comparison has a reason.
      final ties = board
          .sectionById('steel')!
          .parts
          .firstWhere((l) => l.id == 'steel_tie_beams');
      expect(ties.amount, isNull);
      expect(ties.missing, contains('622.50'));
    });

    test('a bill with nothing designed has no totals at all', () {
      final empty = QuantityBoard.of(
        model: smallModel(),
        columns: ColumnsDesign(
          const ColumnsConfig(),
          const <ColumnLocation>[],
        ),
        footings: FootingsDesign(const FootingsConfig(), const <FootingInput>[]),
        schedule: const BarSchedule(rows: <ScheduleRow>[], note: ''),
      );
      expect(empty.concreteM3, closeTo(6.0, 1e-12), reason: 'the slab still is');
      expect(empty.steelKg, closeTo(0, 1e-12));
      expect(empty.steel.missing, isNotEmpty, reason: 'every family is named');
      expect(
        empty.sectionById('steel')!.totalLine!.amount,
        isNull,
        reason: 'no part of the steel was measured, so there is no total',
      );
      expect(empty.notMeasured, isNotEmpty);
    });

    test('the materials take the bill\'s concrete, with the sheet\'s 3 %', () {
      final materials = projectMaterials(
        model: model,
        board: board,
        inputs: MaterialInputs.read(project),
      );
      expect(materials.computed, isTrue, reason: materials.missing.join('; '));
      expect(
        materials.concreteVolumeM3,
        closeTo(board.concreteM3 * 1.03, 1e-12),
      );
      expect(materials.takeoff!.cementBags, greaterThan(0));
    });

    test('a project with no material inputs gets no bill, and the names', () {
      final bare = Project(name: 'bare');
      final materials = projectMaterials(
        model: model,
        board: board,
        inputs: MaterialInputs.read(bare),
      );
      expect(materials.computed, isFalse);
      expect(materials.missing, contains('the openings percentage'));
      expect(materials.missing, contains('the concrete mix'));
    });

    test('nothing is priced by default, and an unpriced line is not zero', () {
      final materials = projectMaterials(
        model: model,
        board: board,
        inputs: MaterialInputs.read(project),
      );
      final card = CostCard.of(
        board: board,
        materials: materials,
        project: project,
      );
      expect(card.total, isNull);
      expect(card.noPrices, isTrue);
      expect(card.unpricedCount, 6);
      expect(card.lines.every((l) => l.amount == null), isTrue);
      expect(card.lines.first.quantity, closeTo(board.concreteM3, 1e-12));

      project.setValue(CostCard.module, CostItem.concrete.priceKey, 1200.0);
      final priced = CostCard.of(
        board: board,
        materials: materials,
        project: project,
      );
      expect(priced.total, closeTo(board.concreteM3 * 1200, 1e-9));
      expect(priced.unpricedCount, 5);
      expect(priced.noQuantityCount, 0);
    });
  });
}
