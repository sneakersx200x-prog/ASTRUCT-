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
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/project_cost.dart';
import 'package:astruct/engine/design/quantities/project_materials.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import '../../fixtures/cover_fixture.dart';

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

BuildingModel smallModel() => BuildingModel.forTests(
  xSpans: const <double>[4],
  ySpans: const <double>[5],
  floors: 2,
  slabThicknessM: 0.15,
  columnSideM: 0.4,
  beamWidthM: 0.25,
);

Project projectWithHisValues() {
  final p = Project(name: 'default model');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  // The bar diameter the column design counts its bars in, from the field that
  // sits beside the two grades.
  p.setValue('slab', 'barDia', 16);
  hisMaterials.saveTo(p);
  // The bracing, which the model does not carry and the column design will not
  // guess: the small model is a bare frame with no shear walls stated, so it is
  // unbraced, and it says so the way a project does.
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  return p;
}

void main() {
  group('the concrete measure', () {
    test('the slab is the floor area at its thickness, over the floors', () {
      final slab = slabPart(smallModel());
      expect(slab.volumeM3, closeTo(6.0, 1e-12));
      expect(slab.designed, isTrue);
    });

    test('a beam is its width by its whole depth by the clear span, the sheet '
        'way', () {
      // Four beam lines on a one-bay grid: two running in X, each 4 m, and two
      // in Y, each 5 m.
      final beams = beamPart(smallModel(), <String, double>{
        'X1': 400,
        'X2': 400,
        'Y1': 400,
        'Y2': 400,
      });
      // The whole section, which is how the sheet measures: the strip the beam
      // shares with the slab is counted in the slab and here as well.
      // (2 x 0.250 x 0.400 x 3.6) + (2 x 0.250 x 0.400 x 4.6) = 0.720 + 0.920
      // = 1.640 m3 a floor, 3.280 m3 over two floors.
      expect(beams.volumeM3, closeTo(3.28, 1e-12));
      // The other measure, for the comparison line: each cubic metre once.
      final below = beamPart(
        smallModel(),
        <String, double>{'X1': 400, 'X2': 400, 'Y1': 400, 'Y2': 400},
        fullSection: false,
      );
      expect(below.volumeM3, closeTo(2.05, 1e-12));
    });

    test('a line with no designed depth leaves the beams unmeasured, named',
        () {
      final beams = beamPart(smallModel(), <String, double>{'X1': 400});
      expect(beams.volumeM3, isNull, reason: 'a partial measure is not a total');
      expect(beams.missing, contains('3 of 4'));
      expect(beams.missing, contains('Y1'));
    });

    test('a slab with no thickness is missing, not zero', () {
      final none = BuildingModel.forTests(
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        slabThicknessM: 0,
      );
      final slab = slabPart(none);
      expect(slab.volumeM3, isNull);
      expect(slab.missing, contains('thickness'));
    });
  });

  group('the bill of quantities', () {
    final project = projectWithHisValues();
    final model = BuildingModel.forTests(
      inputs: ProjectInputs(
        project: project,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final footings = footingsForModel(
      model,
      lateralCases: const [],
      config: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
      soilDensity: 18,
      concreteDensity: 25,
    ).fcu,
      fy: const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
      soilDensity: 18,
      concreteDensity: 25,
    ).fy,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    final columns = modelColumnDesign(
      model,
      const [], ColumnsConfig(
    brace: BraceState.unbraced,
        fcu: 30,
        fy: 400,
        nFloors: model.floors,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
        // The building the bill is for, stated: a config without its cover, its
        // storey heights and its bar diameter designs nothing.
        coverMm: 25,
        barDiaMm: 16,
        hGroundM: 3.5,
        hTypicalM: 3.0,
        beamMaxDepthMm: 700,      ),
    );
    final schedule = scheduleForModel(model);
    final board = QuantityBoard.of(
      model: model,
      columns: columns,
      footings: footings,
      schedule: schedule,
    );

    test('the bill says what moves its concrete, on this building', () {
      final section = board.sectionById('concrete_sensitivity');
      expect(section, isNotNull);
      expect(section!.lines.length, 3);
      // The slab: the area the bill measures, at 10 mm more thickness.
      final slab = section.lines.firstWhere((l) => l.id == 'sensitivity_slab');
      expect(slab.amount, isNotNull);
      expect(slab.amount!, closeTo(9.0, 0.01),
          reason: '900 m2 at 10 mm is 9.0 m3');
      // Every line carries the step it was moved by, in its label.
      for (final l in section.lines) {
        expect(l.label, contains('±'));
      }
      // The three lines are not summed into the concrete total.
      expect(
        board
            .sectionById('concrete')!
            .lines
            .any((l) => l.id.startsWith('sensitivity_')),
        isFalse,
      );
    });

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

    test('the concrete total is the parts, and the bill\'s own number', () {
      // Zero equals zero: with nothing designed, every side of this identity is
      // 0 and the test passes on an empty board. The floor comes first, so the
      // identity is between two real numbers or not tested at all.
      expect(
        board.concreteM3,
        greaterThan(0),
        reason: 'an empty bill satisfies every sum below it',
      );
      expect(board.concrete.totalM3, greaterThan(0));
      expect(footings.totalConcreteM3, greaterThan(0));
      expect(columns.concreteM3, greaterThan(0));
      expect(slabPart(model).volumeM3, greaterThan(0));
      expect(beamPart(model, model.beamDepthPerLine).volumeM3, greaterThan(0));
      expect(board.concreteM3, closeTo(board.concrete.totalM3, 1e-12));
      expect(
        board.concreteM3,
        closeTo(
          footings.totalConcreteM3 +
              footings.results.fold<double>(0.0, (a, r) => a + r.leanM3) +
              columns.concreteM3 +
              slabPart(model).volumeM3! +
              beamPart(model, model.beamDepthPerLine).volumeM3!,
          1e-9,
        ),
      );
    });

    test('the steel total is the measured items plus the allowance', () {
      // The total is no longer the old sum of four family figures: the beams
      // carry their links and their anchorage, the slabs are weighed by the
      // sheet's own formula, and the allowance is a line of its own.
      final section = board.sectionById('steel')!;
      final measured = section.parts
          .where((l) => l.id != 'steel_waste')
          .fold<double>(0.0, (a, l) => a + l.counted);
      expect(board.steelKg, closeTo(measured * 1.08, 1e-9));
      // The one-storey schedule is still multiplied by the storeys, and the
      // links are inside the total now instead of outside it.
      expect(board.steelKg, greaterThan(schedule.steelKg * model.floors));
    });

    test('a family with no design is named, and adds nothing', () {
      final slabs = board
          .sectionById('steel')!
          .parts
          .firstWhere((l) => l.id == 'steel_slabs');
      expect(slabs.amount, isNull);
      expect(slabs.missing, contains('no slab panel has been designed'));
      expect(slabs.counted, 0);
      final cap = board.concrete.byId('pile_cap')!;
      expect(cap.designed, isFalse);
      expect(cap.missing, isNotNull);
    });

    test('a bill with nothing designed has no totals at all', () {
      final empty = QuantityBoard.of(
        model: smallModel(),
        columns: ColumnsDesign(
          const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, ),
          const <ColumnLocation>[],
        ),
        footings: FootingsDesign(const FootingsConfig(
      soilDensity: 18,
      concreteDensity: 25,
    ), const <FootingInput>[]),
        schedule: const BarSchedule(rows: <ScheduleRow>[], note: ''),
      );
      expect(empty.concreteM3, closeTo(6.0, 1e-12), reason: 'the slab still is');
      expect(empty.steelKg, closeTo(0, 1e-12));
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

  test('every reason the bill gives has an Arabic entry', () {
    final QuantityBoard empty = QuantityBoard.of(
      model: smallModel(),
      columns: ColumnsDesign(const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, ), const <ColumnLocation>[]),
      footings: FootingsDesign(
        const FootingsConfig(soilDensity: 18, concreteDensity: 25),
        const <FootingInput>[],
      ),
      schedule: const BarSchedule(rows: <ScheduleRow>[], note: ''),
    );
    final List<String> reasons = <String>[
      for (final ConcretePart p in empty.concrete.parts)
        if (p.missing != null) p.missing!,
      for (final QuantityLine l in empty.notMeasured)
        if (l.missing != null) l.missing!,
    ];
    expect(reasons.length, greaterThan(2), reason: 'the fixture must give reasons');
    currentLanguage = 'ar';
    addTearDown(() => currentLanguage = 'en');
    for (final String r in reasons) {
      expect(tr(r), isNot(r), reason: 'no Arabic in the dictionary for: $r');
    }
  });
  });
}
