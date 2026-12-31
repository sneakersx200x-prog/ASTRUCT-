// A beam rests on a column, and on nothing else.
//
// The model used to take its beam supports from the grid: one span per bay,
// one support per grid intersection. The columns come from the grid too, less
// the ones the site or an opening removes - so on a plan with a column missing
// the two lists stopped agreeing, and the model did three wrong things at once
// without printing anything that looked wrong:
//
//   * a beam rested on a column that is not there;
//   * the load over that intersection reached no column at all, and the
//     footing that should have carried it was never sized for it;
//   * the column that disappeared took its tributary area with it, and nobody
//     else picked it up.
//
// The case below is his 15 m x 12 m plan (x 5 + 5 + 5, y 6 + 6, five floors,
// his default loads) with a 2 m x 2 m opening on the grid intersection at
// (5, 6), where the interior column C5 stands. Measured before the fix, with
// the design's own reaction sum (each column's axial from the two line
// envelopes) counted once per direction, which is how it reads on the screen:
//
//   columns            12      -> 11
//   tributary area     180.0   -> 150.0  m2
//   reaction sum       8004    -> 6856   kN      (the 1,148 kN went nowhere)
//   X2's span          5.0     -> 5.0    m       (it kept the bay)
//
// After the fix the column still goes, because the opening is still there, and
// what changes is everything downstream of it: the tributary area is the plan
// less the hole's own 4 m2, X2 spans 10 m to the next column, the load reaches
// the columns that remain, and every column has its footing.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/misc/frame_loads.dart';
import 'package:astruct/engine/design/misc/line_frame.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/site_geometry.dart';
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

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors.
BuildingModel _model({List<BuildingOpening> openings = const []}) {
  final project = Project(name: 'beam supports');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  // The two answers the column design refuses to work without, and the reason
  // these two footing tests read `[]` for months: a project that states
  // neither designs no column, and a footing set with no column under it is
  // empty. The tests never read the refusal, so an empty list looked like a
  // building with no foundations. The bracing is stated unbraced, which is what
  // this file's own ColumnsConfig says, and the exposure section is the one
  // every element reads for its cover.
  project.setValue('cover', 'crackSection', 'second');
  project.setValue('cover', 'column', 25);
  project.setValue('cover', 'beam', 25);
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

/// The opening on the intersection at (5, 6): 2 m x 2 m, so 4 m2 of floor.
const List<(double, double)> _holeOnC5 = <(double, double)>[
  (4, 5),
  (6, 5),
  (6, 7),
  (4, 7),
];

double _tributary(BuildingModel m) =>
    m.columns.fold<double>(0.0, (a, c) => a + c.tributaryM2);

/// The load a line carries over its whole length, kN, at the design load.
double _carried(BeamLine line) => line.beams.fold<double>(
  0.0,
  (a, b) => a + (b.lineLoadKNm ?? 0) * b.spanM,
);

/// Every kN a line carries, as the sum of what its own columns take at the
/// base over the storeys. A line whose support is not a column reads short
/// here, which is the fault this file exists for.
double _reachesColumns(BuildingModel m, BeamLine line) {
  final frame = solveLineFrame(m, line, fcuMpa: 30);
  if (frame == null) return 0;
  var sum = 0.0;
  for (var s = 0; s < line.supports.length; s++) {
    // The base of the bottom storey already carries everything above it.
    sum += frame.columnAxialKN[s];
  }
  return sum;
}

void main() {
  group('the full grid keeps its numbers', () {
    final model = _model();

    test('twelve columns, 180 m2 of tributary, seventeen beams', () {
      expect(model.columns, hasLength(12));
      expect(_tributary(model), closeTo(180, 1e-6));
      expect(model.beams, hasLength(17));
      for (final line in model.beamLines) {
        expect(
          line.beams.map((b) => b.startM),
          line.axis.startsWith('along X')
              ? const <double>[0, 5, 10]
              : const <double>[0, 6],
        );
      }
    });

    test('the design reaction sum is the one it always was', () {
      // The number the bug report quotes, halved: 8004 kN over both
      // directions, on a plan with no opening. It was 4001.85 until a panel's
      // four edges were made to carry the panel: the shares were 1.09 and 1.17
      // times the panel on the panels that are not square, and with that gone
      // the sum is 3752.04, 6.2 per cent lighter. The change is the panel's
      // load, not the grid.
      final design = modelColumnDesign(model, const [], _columns);
      expect(design.locations, hasLength(12));
      final sum = design.locations.fold<double>(0.0, (a, l) => a + l.reactionKN);
      expect(sum, closeTo(3752.04, 0.05));
    });

    test('every line carries its load to its own columns', () {
      for (final line in model.beamLines) {
        final frame = solveLineFrame(model, line, fcuMpa: 30)!;
        expect(
          frame.totalReactionKN,
          closeTo(frame.totalLoadKN, 1e-6),
          reason: '${line.name} does not balance',
        );
        expect(
          _reachesColumns(model, line),
          closeTo(frame.totalLoadKN, 1e-6),
          reason: '${line.name}: load arrives at a support that is not a column',
        );
      }
    });

    test('the footings are one per column, and the sections are the ones it had',
        () {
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
      // Read the refusal before the count: an empty set that names why is a
      // different fact from an empty set, and this file spent two months
      // reading only the count.
      expect(design.skipped, isEmpty, reason: design.whyEmpty ?? 'no reason given');
      final placed = footingsOnModel(model, design);
      expect(placed.pads, hasLength(12));
      expect(placed.unplaced, isEmpty);
      expect(
        model.beamDepthPerLine,
        {
          'X1': 450.0,
          'X2': 500.0,
          'X3': 450.0,
          // 600 and 650: the Y lines were 650 and 700 before a panel's four
          // edges were made to carry the panel, which took 6.3 per cent off the
          // line loads and one step off both Y sections.
          'Y1': 600.0,
          'Y2': 650.0,
          'Y3': 650.0,
          'Y4': 600.0,
        },
      );
    });
  });

  group('a column the opening removes', () {
    final full = _model();
    // The same hole, now stated with the floors it pierces: from the ground to
    // the roof, which is the case this file was written for.
    final cut = _model(
      openings: const <BuildingOpening>[
        BuildingOpening(id: 'O1', points: _holeOnC5, fromFloor: 1),
      ],
    );

    test('the column goes, and only the column goes', () {
      expect(cut.columns, hasLength(11));
      expect(cut.columns.any((c) => c.i == 1 && c.j == 1), isFalse);
    });

    test('its tributary area goes to the columns beside it, less the hole', () {
      // 176 = the 180 m2 plan less the 4 m2 the hole itself takes out. A sum
      // of 150 is the fault: the cell of the column that went reached nobody.
      expect(_tributary(cut), closeTo(176, 1e-6));
      expect(cut.planAreaM2, closeTo(176, 1e-6));
    });

    test('the beam spans to the next column instead of the one that went', () {
      final x2 = cut.beamLineNamed('X2')!;
      expect(x2.supports.map((c) => c.xM), <double>[0, 10, 15]);
      expect(x2.beams.map((b) => b.spanM), <double>[10, 5]);
      expect(x2.beams.map((b) => b.startM), <double>[0, 10]);

      final y2 = cut.beamLineNamed('Y2')!;
      expect(y2.supports.map((c) => c.yM), <double>[0, 12]);
      expect(y2.beams.map((b) => b.spanM), <double>[12]);
    });

    test('the longer span carries both bays, and its moment is the longer one',
        () {
      // The 10 m span crosses the two 5 m bays the column used to divide. It
      // carries their slab, and the section it designs to is deeper than the
      // 5 m line it was before.
      final x2full = full.beamLineNamed('X2')!;
      final x2cut = cut.beamLineNamed('X2')!;
      // Within the hole's own share of the floor: 4 m2 of 180 is 2.2 per cent.
      final ratio = _carried(x2cut) / _carried(x2full);
      expect(ratio, greaterThan(0.95));
      expect(ratio, lessThanOrEqualTo(1.0));
      expect(
        cut.beamDepthPerLine['X2']!,
        greaterThan(full.beamDepthPerLine['X2']!),
      );
      final y2full = full.beamLineNamed('Y2')!;
      expect(
        cut.beamDepthPerLine['Y2']!,
        greaterThan(full.beamDepthPerLine['Y2']!),
      );
      final y2Ratio = _carried(cut.beamLineNamed('Y2')!) / _carried(y2full);
      expect(y2Ratio, greaterThan(0.95));
      expect(y2Ratio, lessThanOrEqualTo(1.0));
    });

    test('no load leaves the model', () {
      // Every line still balances, and everything it carries arrives at one of
      // its own columns: the support that has no column is not in the frame.
      for (final line in cut.beamLines) {
        final frame = solveLineFrame(cut, line, fcuMpa: 30)!;
        expect(
          frame.totalReactionKN,
          closeTo(frame.totalLoadKN, 1e-6),
          reason: '${line.name} does not balance',
        );
        expect(
          _reachesColumns(cut, line),
          closeTo(frame.totalLoadKN, 1e-6),
          reason: '${line.name}: load arrives at a support that is not a column',
        );
      }
    });

    test('the only load that leaves is the hole\'s own', () {
      // The slab share on the lines is a load per m2 of floor, so removing 4
      // m2 of floor removes 4/180 of it and not a kN more. (The building's own
      // weight is not part of this: the beams that now span 10 m and 12 m are
      // deeper than the 5 m and 6 m lines were, and a deeper beam weighs more.)
      final inputs = FrameLoadInputs.ofLoads(cut.loads)!;
      final cutLoads = computeFrameLoads(cut, inputs);
      final fullLoads = computeFrameLoads(full, FrameLoadInputs.ofLoads(full.loads)!);
      expect(
        cutLoads.appliedSlabKN,
        closeTo(fullLoads.appliedSlabKN * 176 / 180, 1e-6),
      );
      expect(cutLoads.floorAreaM2, closeTo(176, 1e-6));
    });

    test('every column that exists has a footing, and no other', () {
      final design = footingsForModel(
        cut,
        lateralCases: const [],
        config: _footings,
        columnsConfig: columnsConfigOf(
        model: cut,
        project: cut.inputs?.project,
        fcu: _footings.fcu,
        fy: _footings.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
      );
      expect(design.skipped, isEmpty, reason: design.whyEmpty ?? 'no reason given');
      final placed = footingsOnModel(cut, design);
      expect(placed.pads, hasLength(cut.columns.length));
      expect(placed.unplaced, isEmpty);
      final ids = cut.columns.map((c) => c.id).toSet();
      for (final pad in placed.pads) {
        expect(ids, contains(pad.columnId));
      }
      // And the neighbours are sized on the load they now carry, not on the
      // load they carried while the column was still in the grid.
      final fullPads = footingsOnModel(
        full,
        footingsForModel(
          full,
          lateralCases: const [],
          config: _footings,
          columnsConfig: columnsConfigOf(
          model: full,
          project: full.inputs?.project,
          fcu: _footings.fcu,
          fy: _footings.fy,
          lateralCases: const <LateralCase>[],
          seismicProject: false,
          topEndCase: ColumnEndCase.one,
          bottomEndCase: ColumnEndCase.one,
        ),
        ),
      );
      for (final id in <String>['C2', 'C7']) {
        final before = fullPads.pads.firstWhere((p) => p.columnId == id);
        final after = placed.pads.firstWhere((p) => p.columnId == id);
        expect(
          after.widthM,
          greaterThan(before.widthM),
          reason: '$id carries the column that went and is still the same size',
        );
      }
    });
  });
}
