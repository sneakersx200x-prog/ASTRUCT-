// The steel a building takes: five items, each from the design that produced
// it, and a total that is their sum.
//
// The fixture is his building: 15 x 12 m on a 5 + 5 + 5 by 6 + 6 grid, five
// floors, 400 mm columns, 250 mm beams, a 140 mm slab, fcu 30 and fy 400, and
// the sheet's own loads (the model's reference set, 12.853 kN/m2).
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart' show LateralCase;
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/steel_quantities.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

// The building's own config, complete: a config without its cover, its storey
// heights and its bar diameter designs nothing, and the footings stand on the
// columns this config designed.
const ColumnsConfig _columnsConfig = ColumnsConfig(
    brace: BraceState.unbraced,
  fcu: 30,
  fy: 400,
  nFloors: 5,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
  coverMm: 25,
  barDiaMm: 16,
  hGroundM: 3.1,
  hTypicalM: 3.1,
  beamMaxDepthMm: 650,
);

const FootingsConfig _footingsConfig = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.44496908375492,
  // The two densities the footings screen opens with, marked there as
  // reference values: a design built here states them, the way the
  // screen states them, and the pad weight and the overburden are then
  // the same numbers the app designs on.
  soilDensity: 18,
  concreteDensity: 25,
);

BuildingModel hisBuilding({int floors = 5}) {
  final Project project = Project(name: '15x12');
  project.put(StorageKey.slabFcu, 30);
  project.put(StorageKey.slabFy, 400);
  project.put(StorageKey.coverSlab, 20);
  // The slab's own thickness and the building's loads: a slab designed on no
  // thickness and no load has no design, and the schedule then has no mark to
  // print. They are the same reference building's numbers as the rest.
  project.put(StorageKey.loadsGConc, 25.0);
  project.put(StorageKey.loadsFinishes, 1.995);
  project.put(StorageKey.loadsPlaster, 0.4);
  project.put(StorageKey.loadsPartitions, 1.0);
  project.put(StorageKey.loadsExtra, 0.0);
  project.put(StorageKey.loadsRoofFinishes, 2.0);
  project.put(StorageKey.loadsLive, 2.0);
  project.put(StorageKey.loadsRoofLive, 2.0);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: floors,
    slabThicknessM: 0.14,
    columnSideM: 0.4,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 400,
    ),
  );
}

class Built {
  Built(this.model, this.columns, this.footings, this.schedule, this.panels, this.tieBeams);
  final BuildingModel model;
  final ColumnsDesign columns;
  final FootingsDesign footings;
  final BarSchedule schedule;
  final List<({String id, TwoWayDesign design})> panels;
  final TieBeamDesign tieBeams;

  SteelQuantities get steel => SteelQuantities.of(
    model: model,
    columns: columns,
    footings: footings,
    schedule: schedule,
    tieBeams: tieBeams,
    fy: 400,
    storeys: model.floors,
    panels: panels,
  );
}

Built build({int floors = 5}) {
  final model = hisBuilding(floors: floors);
  final columns = modelColumnDesign(model, const <LateralCase>[], _columnsConfig);
  final footings = footingsForModel(
    model,
    config: _footingsConfig,
    // One design, not two: the config the columns were designed with, so the
    // footing stands on the column the columns screen printed.
    columnsConfig: _columnsConfig,
    lateralCases: const <LateralCase>[],
  );
  final panels = slabPanelsForModel(model);
  final schedule = scheduleForModel(
    model,
    panels: panels.panels.map((p) => p.forSchedule).toList(),
  );
  final tieBeams = tieBeamsForModel(
    model,
    footings,
    config: const TieBeamConfig(fcu: 30, fy: 400),
  );
  return Built(
    model,
    columns,
    footings,
    schedule,
    <({String id, TwoWayDesign design})>[
      for (final p in panels.panels) (id: p.id, design: p.design),
    ],
    tieBeams,
  );
}

void main() {
  setUp(() => currentLanguage = 'ar');
  final built = build();
  final steel = built.steel;

  test('the fixture is his building, designed', () {
    expect(built.model.floors, 5);
    expect(built.columns.groups, isNotEmpty);
    expect(built.footings.results, isNotEmpty);
    expect(built.schedule.rows, isNotEmpty);
    expect(built.schedule.slabMarks, isNotEmpty);
  });

  test('the five items are the total, and the allowance is 8 per cent', () {
    final measured =
        steel.kgOf(SteelItem.main) +
        steel.kgOf(SteelItem.stirrups) +
        steel.kgOf(SteelItem.laps) +
        steel.kgOf(SteelItem.anchorage);
    expect(steel.measuredKg, closeTo(measured, 1e-6));
    expect(
      steel.kgOf(SteelItem.waste),
      closeTo(measured * steelWastePercentFromSheet / 100, 1e-6),
      reason: 'the allowance is Tables!C81, applied once to the four items',
    );
    expect(steel.totalKg, closeTo(measured + steel.kgOf(SteelItem.waste), 1e-6));
  });

  test('the beam stirrups are the beams\' own ties, not a second count', () {
    // One span's links, from the beam's own design, over its spans and floors:
    // the number the schedule used to leave outside its total.
    var fromSchedule = 0.0;
    for (final row in built.schedule.rows) {
      fromSchedule += row.stirrupKg * row.spanCount * built.model.floors;
    }
    final beams = steel.rowsOf('Beams');
    final stirrups = beams.fold<double>(
      0.0,
      (a, r) => a + r.kgOf(SteelItem.stirrups),
    );
    expect(stirrups, greaterThan(0));
    expect(stirrups, closeTo(fromSchedule, 1e-6));
  });

  test('only a bar that stops is anchored, and only at the end that stops', () {
    // cl 4-2-5-3-a: the extension is Ld + 0.30 d, per bar, per stopped end.
    //
    // A bar that runs through the support is developed by its continuity: the
    // span between centre lines already holds half a support at each end, so
    // charging Ld there counts the same length twice. The row's note said 'each
    // end that stops' while the number charged every end of every group, and
    // the test agreed with the number - 1,737 kg on the reference building.
    final row = built.schedule.rows.first;
    var expected = 0.0;
    for (final g in row.bars) {
      if (g.count <= 0 || g.diameterMm <= 0) continue;
      if (!g.position.startsWith('extra')) continue;
      final ldM = row.ldCodeMm / 1000;
      final extension = ldM + 0.30 * g.diameterMm / 1000;
      expected +=
          g.count * 2 * extension * (g.diameterMm * g.diameterMm / 162.2) *
          row.spanCount * built.model.floors;
    }
    final beamRow = steel.rowsOf('Beams').firstWhere(
      (r) => r.member == row.mark,
    );
    expect(beamRow.kgOf(SteelItem.anchorage), closeTo(expected, 1e-6));
    // And the row has a bar that does not stop: if it did, this test would
    // pass on a rule it never exercised.
    expect(row.bars.any((g) => !g.position.startsWith('extra')), isTrue);
  });

  test('a 5 m span carries no splice: the stock is 12 m', () {
    for (final row in built.schedule.rows) {
      for (final g in row.bars) {
        expect(
          g.lengthM + 2 * (row.ldCodeMm / 1000),
          lessThan(barStockLengthM),
          reason: '${row.mark} ${g.position} is cut inside one stock length',
        );
      }
    }
    final beamLaps = steel
        .rowsOf('Beams')
        .fold<double>(0.0, (a, r) => a + r.kgOf(SteelItem.laps));
    expect(beamLaps, 0);
  });

  test('a column splits into its bars and the lap they carry', () {
    final engine = built.columns.groups.fold<double>(
      0.0,
      (a, g) => a + g.mainSteelKg + g.stirrupSteelKg,
    );
    final rows = steel.rowsOf('Columns');
    final counted = rows.fold<double>(
      0.0,
      (a, r) =>
          a +
          r.kgOf(SteelItem.main) +
          r.kgOf(SteelItem.laps) +
          r.kgOf(SteelItem.stirrups),
    );
    expect(counted, closeTo(engine, 1e-6));
    final laps = rows.fold<double>(0.0, (a, r) => a + r.kgOf(SteelItem.laps));
    expect(laps, greaterThan(0), reason: 'the storey splice is a real length');
    // A lap a bar at every floor it passes, at the clause's lap for the bar: the column is
    // cast storey by storey and the splice sits at the slab level, so the count
    // is the storeys and the length is the clause's.
    final group = built.columns.groups.first;
    final kgPerM = group.barDiaMm * group.barDiaMm / 162.2;
    final perBarLapM = group.lapKg / (group.barCount * kgPerM);
    final lapCount = perBarLapM /
        columnLapPerBarM(barDiaMm: group.barDiaMm, fy: 400, fcu: 30);
    expect(lapCount, closeTo(lapCount.roundToDouble(), 1e-6));
    expect(lapCount, closeTo(3, 1e-6),
        reason: 'the first group is three storeys: 3.5 + 3.0 + 3.0');
    expect(group.lapKg, closeTo(group.mainSteelKg - group.mainNetKg, 1e-9));
  });

  test('the slab card is the sheet\'s area formula, the cut lengths beside it',
      () {
    final slabs = steel.rowsOf('Slabs');
    expect(slabs, isNotEmpty);
    final card = slabs.fold<double>(0.0, (a, r) => a + r.kgOf(SteelItem.main));
    var formula = 0.0;
    for (final p in built.panels) {
      final d = p.design;
      formula +=
          (d.asPosShort +
              d.asPosLong +
              0.4 * (d.asNegShort + d.asNegLong)) *
          0.00785 *
          d.shortSpan *
          d.longSpan;
    }
    formula *= built.model.floors;
    expect(card, closeTo(formula, 1e-6));
    final line = steel.sheetMethod.single;
    expect(line.executionKg, greaterThan(line.sheetMethodKg));
    expect(line.ratio, greaterThan(1.2));
  });

  test('the tie beams are a family of their own', () {
    final ties = steel.rowsOf('Tie beams');
    expect(ties.length, 1, reason: 'the sheet prints 622.50 kg for this family');
    expect(ties.single.totalKg, closeTo(built.tieBeams.steelKg, 1e-6));
  });

  test('a family with no design is named, never counted as zero', () {
    final bare = SteelQuantities.of(
      model: built.model,
      columns: built.columns,
      footings: built.footings,
      schedule: const BarSchedule(rows: <ScheduleRow>[], note: ''),
      fy: 400,
      storeys: 5,
    );
    expect(bare.rowsOf('Beams'), isEmpty);
    expect(bare.missing.map((g) => g.element), contains('Beams'));
    expect(bare.missing.map((g) => g.element), contains('Slabs'));
  });
}
