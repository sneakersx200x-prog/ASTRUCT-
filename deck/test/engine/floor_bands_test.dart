// The model has floors, and a hole is only as tall as the floors it pierces.
//
// The geometry used to have no floor dimension at all: `BuildingOpening`
// carried `fromFloor` and `toFloor` and its `covers(floor)` had no caller, so
// an opening that started at the third floor was applied to every floor,
// ground included. Four things were wrong at once, all silently:
//
//   * `columns` dropped the column on every floor, and with it its footing -
//     `footingsForModel` builds footings from the design's locations, and a
//     column that is not in the model has none;
//   * `planAreaM2` took the hole's area out of the one floor area;
//   * `panels` took the hole's load out of every floor;
//   * `slabPart` took every hole's area out of every floor, which its own
//     comment admitted.
//
// The case below is his 15 m x 12 m plan (x 5 + 5 + 5, y 6 + 6, five floors,
// his default loads) with a 2 m x 2 m hole on the grid intersection at (5, 6),
// where the interior column C5 stands, **from the third floor to the fifth**.
//
//   column C5            removed on all five   -> stands on floors 1-2
//   its footing          gone                 -> the footing for two floors
//   its base load        5 floors of reaction -> 2 floors of it
//   X2 on floor 1        10 m (column gone)   -> 5 m
//   X2 on floor 3        10 m                 -> 10 m
//   slab concrete        123.20 m3            -> 124.32 m3
//
// The hole still takes the column out where it covers it: the same plan with
// the hole starting at the ground removes C5 on every floor, as it did.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';
import '../fixtures/cover_fixture.dart';

const _columns = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
  fcu: 30,
  fy: 400,
  nFloors: 5,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

const _footings = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

/// The opening on the intersection at (5, 6): 2 m x 2 m, so 4 m2 of floor.
const List<(double, double)> _holeOnC5 = <(double, double)>[
  (4, 5),
  (6, 5),
  (6, 7),
  (4, 7),
];

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors.
BuildingModel _model({List<BuildingOpening> openings = const []}) {
  final project = Project(name: 'floor bands');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  // The cover the column is designed with (Table 4-13, read through the
  // project's exposure section) and the section itself (Table 4-11). 25 mm and
  // section 2 are the values the reference building states; absent, the design
  // refuses with «the concrete cover» and the set comes back empty for a reason
  // the test never read.
  project.setValue('cover', 'column', 25);
  project.setValue('cover', 'crackSection', 'second');
  // And the bracing: a five-storey frame with no wall in it is a moment frame,
  // which is the clause's own definition and not a preference.
  project.setValue('model', 'columnBraceX', 2);
  project.setValue('model', 'columnBraceY', 2);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    openings: openings,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

/// The hole from the third floor to the fifth: C5 stands on the two below it.
const List<BuildingOpening> _holeFromFloor3 = <BuildingOpening>[
  BuildingOpening(id: 'O1', points: _holeOnC5, fromFloor: 3, toFloor: 5),
];

/// The same hole from the ground up: C5 is gone on every floor.
const List<BuildingOpening> _holeFromGround = <BuildingOpening>[
  BuildingOpening(id: 'O1', points: _holeOnC5, fromFloor: 1),
];

ColumnNode _column(BuildingModel m, String id) =>
    m.columns.firstWhere((c) => c.id == id);

/// The clear length of every beam, over the floors it is built on: the length
/// the bill measures, so a band that is counted on the wrong number of floors
/// shows here.
double _clearLength(BuildingModel m) {
  var total = 0.0;
  for (final line in m.beamLines) {
    for (final b in line.beams) {
      total += math.max(0.0, b.spanM - m.columnSideM) * line.floorsOf(m.floors);
    }
  }
  return total;
}

void main() {
  group('the bands are the openings\' own boundaries', () {
    test('no opening is one band, the whole building', () {
      expect(_model().bands, const <(int, int)>[(1, 5)]);
    });

    test('an opening from the third floor cuts two', () {
      expect(
        _model(openings: _holeFromFloor3).bands,
        const <(int, int)>[(1, 2), (3, 5)],
      );
    });

    test('an opening from the ground is still one band', () {
      // Every floor is cut the same way, so the set of columns does not change
      // with height and there is nothing to solve twice.
      expect(
        _model(openings: _holeFromGround).bands,
        const <(int, int)>[(1, 5)],
      );
    });
  });

  group('the column under a hole that starts above the ground', () {
    final model = _model(openings: _holeFromFloor3);
    final full = _model();

    test('it stands on the two floors below the hole, and is named the same',
        () {
      final c5 = _column(model, 'C5');
      expect(c5.fromFloor, 1);
      expect(c5.toFloor, 2);
      expect(c5.floorCount(model.floors), 2);
      expect(c5.standsOn(1), isTrue);
      expect(c5.standsOn(2), isTrue);
      expect(c5.standsOn(3), isFalse);
      // Every column is in the model: the hole does not delete one, it ends it.
      expect(model.columns, hasLength(12));
      expect(model.columnsOn(1), hasLength(12));
      expect(model.columnsOn(3), hasLength(11));
      expect(
        model.columnsOn(3).any((c) => c.id == 'C5'),
        isFalse,
        reason: 'the hole covers floor 3',
      );
    });

    test('its base load is the floors it stands on, not the building', () {
      final c5 = _column(model, 'C5');
      final per = model.loadPerFloorOn(c5)!;
      expect(per, greaterThan(0));
      expect(model.loadAtBaseOn(c5)!, closeTo(per * 2, 1e-9));
      // The same column in the same building with no hole above it carries
      // five floors of the same reaction, so the banded load is two fifths.
      final fiveFloors = full.loadAtBaseOn(_column(full, 'C5'))!;
      expect(fiveFloors, closeTo(per * 5, 1e-9));
      expect(model.loadAtBaseOn(c5)!, closeTo(fiveFloors * 2 / 5, 1e-9));
    });

    test('it has a footing, and the footing is one for two floors', () {
      final design = footingsForModel(
        model,
        lateralCases: const [],
        config: _footings,
        columnsConfig: columnsConfigOf(
        model: model,
        project: model.inputs?.project,
        fcu: _footings.fcu,
        fy: _footings.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
      );
      final placed = footingsOnModel(model, design);
      expect(placed.pads, hasLength(12));
      expect(
        placed.pads.any((p) => p.columnId == 'C5'),
        isTrue,
        reason: 'a column that stands on the ground has a footing',
      );
      // A column that starts above the ground stands on the floor below it.
      final above = footingsForModel(
        _model(
          openings: const <BuildingOpening>[
            BuildingOpening(id: 'O1', points: _holeOnC5, fromFloor: 1, toFloor: 2),
          ],
        ),
        lateralCases: const [],
        config: _footings,
        columnsConfig: columnsConfigOf(
        model: _model(
          openings: const <BuildingOpening>[
            BuildingOpening(id: 'O1', points: _holeOnC5, fromFloor: 1, toFloor: 2),
          ],
        ),
        project: _model(
          openings: const <BuildingOpening>[
            BuildingOpening(id: 'O1', points: _holeOnC5, fromFloor: 1, toFloor: 2),
          ],
        ).inputs?.project,
        fcu: _footings.fcu,
        fy: _footings.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
      );
      final raised = _model(
        openings: const <BuildingOpening>[
          BuildingOpening(id: 'O1', points: _holeOnC5, fromFloor: 1, toFloor: 2),
        ],
      );
      expect(_column(raised, 'C5').fromFloor, 3);
      expect(
        above.skipped.any((s) => s.column == 'C5'),
        isTrue,
        reason: 'C5 starts at floor 3, so it has no footing',
      );
      expect(footingsOnModel(raised, above).pads, hasLength(11));
    });

    test('the beam above the hole spans between the columns that are there',
        () {
      final floorOne = model.beamLinesOn(1);
      final floorThree = model.beamLinesOn(3);
      final x2Low = floorOne.firstWhere((l) => l.name == 'X2');
      final x2High = floorThree.firstWhere((l) => l.name == 'X2');
      expect(x2Low.beams.map((b) => b.spanM), const <double>[5, 5, 5]);
      expect(x2High.beams.map((b) => b.spanM), const <double>[10, 5]);
      final y2Low = floorOne.firstWhere((l) => l.name == 'Y2');
      final y2High = floorThree.firstWhere((l) => l.name == 'Y2');
      expect(y2Low.beams.map((b) => b.spanM), const <double>[6, 6]);
      expect(y2High.beams.map((b) => b.spanM), const <double>[12]);
    });

    test('the line that changes is keyed by its band, the rest keep their name',
        () {
      final names = model.beamLines.map((l) => l.name).toList();
      expect(names, contains('X2@1-2'));
      expect(names, contains('X2@3-5'));
      expect(names, contains('Y2@1-2'));
      expect(names, contains('Y2@3-5'));
      // X1 is the same span on every floor: one member, one name, whole height.
      expect(names.where((n) => n.startsWith('X1')), hasLength(1));
      final x1 = model.beamLines.firstWhere((l) => l.name == 'X1');
      expect(x1.fromFloor, 1);
      expect(x1.floorsOf(model.floors), 5);
      // Nine entries: seven lines, two of which are two members.
      expect(model.beamLines, hasLength(9));
      // And the line as built on a floor is reachable by floor.
      expect(model.beamLineOn('X2', 1)!.name, 'X2@1-2');
      expect(model.beamLineOn('X2', 3)!.name, 'X2@3-5');
      expect(model.beamLinesNamed('X2'), hasLength(2));
    });

    test('the longer span above the hole is the deeper beam', () {
      final depths = model.beamDepthPerLine;
      expect(depths.keys, contains('X2@1-2'));
      expect(depths.keys, contains('X2@3-5'));
      expect(depths['X2@3-5']!, greaterThan(depths['X2@1-2']!));
      expect(depths['Y2@3-5']!, greaterThan(depths['Y2@1-2']!));
      expect(model.beamDepthPerLine, hasLength(9));
    });

    test('the bill counts the 10 m span on three floors and the 5 m on two',
        () {
      // Per floor: X 3 lines x 3 spans x 4.5 m clear = 40.5, Y 4 x 2 x 5.5 =
      // 44. Floors 1-2 are 84.5 each; floors 3-5 are 85.5 each, because the
      // 10 m span crosses the column that went and saves one 0.5 m face.
      expect(_clearLength(model), closeTo(84.5 * 2 + 85.5 * 3, 1e-9));
      expect(_clearLength(full), closeTo(84.5 * 5, 1e-9));
      final part = beamPart(model, model.beamDepthPerLine);
      expect(part.volumeM3, isNotNull);
    });

    test('the slab loses the hole on the three floors it pierces, and no more',
        () {
      // 180 m2 on floors 1-2, 176 m2 on floors 3-5, at 140 mm.
      expect(slabPart(model).volumeM3!, closeTo((180 * 2 + 176 * 3) * 0.14, 1e-6));
      // The ground floor is whole, which is the number the footings stand on.
      expect(model.planAreaM2, closeTo(180, 1e-9));
      expect(model.planAreaOn(3), closeTo(176, 1e-9));
    });

    test('the column is designed on its own two floors', () {
      final design = modelColumnDesign(model, const [], _columns);
      final c5 = design.locations.firstWhere((l) => l.id == 5);
      expect(c5.floors, 2);
      expect(c5.fromFloor, 1);
      expect(c5.mxByStoreyKNm, hasLength(2));
      expect(c5.myByStoreyKNm, hasLength(2));
      // A column that stands on all five is still designed on five.
      final c1 = design.locations.firstWhere((l) => l.id == 1);
      expect(c1.floors, 5);
      expect(c1.mxByStoreyKNm, hasLength(5));
      // Nothing is refused: every column has a band to be designed in.
      expect(design.unanalysed, isEmpty);
    });
  });

  group('a hole from the ground still removes the column', () {
    final model = _model(openings: _holeFromGround);

    test('the column is not in the model at all', () {
      expect(model.columns, hasLength(11));
      expect(
        model.columns.any((c) => c.i == 1 && c.j == 1),
        isFalse,
        reason: 'the intersection at (5, 6) has no column on any floor',
      );
      expect(model.columnsOn(1), hasLength(11));
      expect(model.columnsOn(5), hasLength(11));
    });

    test('its footing is gone with it', () {
      final placed = footingsOnModel(
        model,
        footingsForModel(
          model,
          lateralCases: const [],
          config: _footings,
          columnsConfig: columnsConfigOf(
          model: model,
          project: model.inputs?.project,
          fcu: _footings.fcu,
          fy: _footings.fy,
          lateralCases: const <LateralCase>[],
          seismicProject: false,
          topEndCase: ColumnEndCase.one,
          bottomEndCase: ColumnEndCase.one,
        ),
        ),
      );
      expect(placed.pads, hasLength(11));
      expect(
        placed.pads.any(
          (p) => (p.xM - 5).abs() < 1e-6 && (p.yM - 6).abs() < 1e-6,
        ),
        isFalse,
        reason: 'there is no pad where the column is not',
      );
    });

    test('the beam spans the two bays the column used to divide', () {
      final x2 = model.beamLineNamed('X2')!;
      expect(x2.beams.map((b) => b.spanM), const <double>[10, 5]);
    });
  });

  group('the full grid does not move', () {
    final model = _model();

    test('twelve columns, 180 m2, seventeen beams', () {
      expect(model.columns, hasLength(12));
      expect(
        model.columns.fold<double>(0.0, (a, c) => a + c.tributaryM2),
        closeTo(180, 1e-6),
      );
      expect(model.beams, hasLength(17));
      // One band, so every line keeps the name it had.
      expect(model.beamLines.map((l) => l.name), <String>[
        'X1',
        'X2',
        'X3',
        'Y1',
        'Y2',
        'Y3',
        'Y4',
      ]);
    });

    test('the sections and the reaction sum are the ones it had', () {
      // The Y lines are one step shallower than they were. A panel's four
      // edges now carry the panel instead of 1.09 to 1.17 times it, the line
      // loads fall 6.3 per cent with that, and a beam sized on 6.3 per cent
      // less load comes out 50 mm shallower. The sections below are what the
      // design reports at the new loads; the old 650 and 700 were sized on the
      // over-counted shares.
      expect(model.beamDepthPerLine, {
        'X1': 450.0,
        'X2': 500.0,
        'X3': 450.0,
        'Y1': 600.0,
        'Y2': 650.0,
        'Y3': 650.0,
        'Y4': 600.0,
      });
      final design = modelColumnDesign(model, const [], _columns);
      expect(design.locations, hasLength(12));
      final sum = design.locations.fold<double>(0.0, (a, l) => a + l.reactionKN);
      // 3752.04: the same 6.2 per cent the panel normalisation takes off the
      // line loads everywhere. A panel's four edges carry the panel now, not
      // 1.09 to 1.17 times it.
      expect(sum, closeTo(3752.04, 0.05));
      expect(design.unanalysed, isEmpty);
    });

    test('the quantities are the ones it had', () {
      // Hand, line by line: width x the depth below the 140 mm slab x the clear
      // length between column faces x the floors the line is built on. The
      // clear length is the span less one column side (0.5 m) at each end, so an
      // X line of 3 x 5 m counts 15 - 3 x 0.5 = 13.5 m and a Y line of 2 x 6 m
      // counts 12 - 2 x 0.5 = 11 m.
      //
      //   X1, X3  0.31 x 0.25 x 13.5 x 5 = 5.23125 each
      //   X2      0.36 x 0.25 x 13.5 x 5 = 6.0750
      //   Y1, Y4  0.46 x 0.25 x 11.0 x 5 = 6.3250 each
      //   Y2, Y3  0.51 x 0.25 x 11.0 x 5 = 7.0125 each
      //   total                          43.2125 m3
      //
      // The old 45.962 is the same arithmetic at the sections before a panel's
      // four edges were made to carry the panel: Y1/Y4 at 650 (0.51 -> 7.0125
      // each) and Y2/Y3 at 700 (0.56 -> 7.7 each) give 45.9625.
      // The bill's basis is the whole section, the sheet's own measure: the
      // strip over the beam is counted in the beam and in the slab, which is
      // what the workbook does and what the man compares against. The depth
      // below the slab is printed beside it as a comparison line, and it is the
      // 43.2125 this test used to assert:
      //   X1, X3  0.45 x 0.25 x 13.5 x 5 = 7.59375 each
      //   X2      0.50 x 0.25 x 13.5 x 5 = 8.43750
      //   Y1, Y4  0.60 x 0.25 x 11.0 x 5 = 8.25000 each
      //   Y2, Y3  0.65 x 0.25 x 11.0 x 5 = 8.93750 each
      //   total                          58.00000 m3
      expect(beamPart(model, model.beamDepthPerLine).volumeM3!, closeTo(58.0, 0.002));
      expect(
        beamPart(model, model.beamDepthPerLine, fullSection: false).volumeM3!,
        closeTo(43.2125, 0.002),
      );
      expect(slabPart(model).volumeM3!, closeTo(180 * 0.14 * 5, 1e-6));
      expect(model.planAreaM2, closeTo(180, 1e-9));
    });

    test('every column has a footing', () {
      final placed = footingsOnModel(
        model,
        footingsForModel(
          model,
          lateralCases: const [],
          config: _footings,
          columnsConfig: columnsConfigOf(
          model: model,
          project: model.inputs?.project,
          fcu: _footings.fcu,
          fy: _footings.fy,
          lateralCases: const <LateralCase>[],
          seismicProject: false,
          topEndCase: ColumnEndCase.one,
          bottomEndCase: ColumnEndCase.one,
        ),
        ),
      );
      expect(placed.pads, hasLength(12));
      expect(placed.unplaced, isEmpty);
    });
  });
}
