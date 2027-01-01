// The tie beams, against the sheet's own numbers and against the model.
//
// The sheet's tie beams are the block `Footings` E62 to E66, and its three
// inputs are `Inputs` C97 (on), C98 (250 mm) and C99 (500 mm). Its length is a
// SUMPRODUCT over pairs of neighbouring footings: for each pair, the grid
// distance less half the footing at each end, and only where that is positive.
// On this workbook (`b501q`) it reads:
//
//   Footings E63  47.625 m      length
//   Footings E64   5.953125 m3  = E63 x C98/1000 x C99/1000
//   Footings E65 595.3125 kg    = E64 x Tables C85 (100 kg/m3)
//   Footings E66  59.53125 m2   = E63 x (C98/1000 + 2 C99/1000)
//   BOQ D13        5.953125     = tb_vol
//   BOQ D30      595.3125       = tb_mass
//
// The first three are what the geometry and the section have to reproduce, and
// they are reproduced exactly below. The steel is where this engine leaves the
// sheet on purpose: the sheet's 595.3125 is a rate of 100 kg per cubic metre,
// not a design, and the designed tie comes to 358.331 kg. Both numbers are
// asserted, so the day the rate and the design agree - or the day the gap
// changes - a test says so instead of a screen quietly printing one of them.
//
// The footings below are the sheet's own twelve, `Footings` R11:S22 read with
// `Layout` G30:H78 for the positions: F1 to F3 on x = 0, F4 to F6 on x = 5,
// F7 to F9 on x = 10, F10 to F12 on x = 15; y = 0, 6, 12 in each group.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import '../fixtures/cover_fixture.dart';

const TieBeamConfig _sheetConfig = TieBeamConfig(fcu: 30, fy: 400);

/// The sheet's twelve footings: code, grid, position, footing size.
List<TieBeamPoint> _sheetFootings({
  String? drop,
  double growFooting = 0,
  String grow = '',
}) => <TieBeamPoint>[
  for (final f in _sheetRows)
    if (f.$1 != drop)
      TieBeamPoint(
        column: f.$1,
        i: f.$2,
        j: f.$3,
        xM: f.$4,
        yM: f.$5,
        footingWidthM: f.$1 == grow ? f.$6 + growFooting : f.$6,
        footingLengthM: f.$1 == grow ? f.$6 + growFooting : f.$6,
      ),
];

/// (code, i, j, x, y, footing size) as the sheet prints them.
const List<(String, int, int, double, double, double)> _sheetRows =
    <(String, int, int, double, double, double)>[
      ('F1', 0, 0, 0, 0, 2.15),
      ('F2', 0, 1, 0, 6, 2.75),
      ('F3', 0, 2, 0, 12, 2.15),
      ('F4', 1, 0, 5, 0, 2.60),
      ('F5', 1, 1, 5, 6, 3.25),
      ('F6', 1, 2, 5, 12, 2.55),
      ('F7', 2, 0, 10, 0, 2.60),
      ('F8', 2, 1, 10, 6, 3.25),
      ('F9', 2, 2, 10, 12, 2.60),
      ('F10', 3, 0, 15, 0, 2.15),
      ('F11', 3, 1, 15, 6, 2.75),
      ('F12', 3, 2, 15, 12, 2.15),
    ];

BuildingModel _model() {
  final project = Project(name: 'tie beams');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  // The three answers the column design refuses without, pinned here the way
  // the cover is pinned in `fixtures/cover_fixture.dart`: the fixture states
  // them so the test measures the footing and the tie, not the refusal.
  //
  // They are not defaults and the engine fills none of them in. Measured on
  // this fixture, the chain is: no `cover/column`, the column design refuses
  // "the concrete cover"; with the cover and no `cover/crackSection`, it
  // refuses "the exposure section (the cover is read from Table 4-13 through
  // it)"; with both and no bracing, every column is skipped "bracing not
  // stated in directions X and Y". Each is a row the footings table prints,
  // and each one leaves `footings.results` empty - twelve footings became none
  // and the seventeen ties with them.
  project.setValue('cover', 'column', testCoverMm);
  // Section 1 of Table 4-11: protected tension faces, the ordinary internal
  // member. Pinned, not chosen for the building.
  project.setValue('cover', 'crackSection', 'first');
  // cl 6-4-2, p.6-41: 2 is unbraced, the same answer the sibling test below
  // passes as `BraceState.unbraced`.
  project.setValue('model', 'columnBraceX', 2);
  project.setValue('model', 'columnBraceY', 2);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  group('the sheet\'s own numbers', () {
    final design = designTieBeams(_sheetFootings(), config: _sheetConfig);

    test('seventeen ties, one per pair of neighbouring footings', () {
      expect(design.count, 17);
      expect(design.refused, isEmpty);
      final alongX = design.runs.where((r) => r.axis == 'x').length;
      final alongY = design.runs.where((r) => r.axis == 'y').length;
      expect(alongX, 9);
      expect(alongY, 8);
    });

    test('the length is Footings!E63, 47.625 m', () {
      // Not 93 m of grid and not 15 + 12 + ... : the clear distance between
      // the footing faces, summed over the pairs.
      expect(design.lengthM, closeTo(47.625, 1e-9));
    });

    test('the concrete is BOQ!D13, 5.953125 m3', () {
      // E64 = E63 x 250/1000 x 500/1000.
      expect(design.concreteM3, closeTo(5.953125, 1e-9));
    });

    test('the formwork is Footings!E66, 59.53125 m2', () {
      expect(design.formworkM2, closeTo(59.53125, 1e-9));
    });

    test('the sheet\'s rate gives BOQ!D30, 595.3125 kg', () {
      // E65 = E64 x Tables!C85. This is the sheet's number, reproduced from
      // the geometry and the section; it is not what the design costs.
      expect(design.sheetSteelKg, closeTo(595.3125, 1e-9));
    });

    test('the designed steel is not the rate, and the gap is 39.8 %', () {
      // The design is 2 x 2 T12 a face with T8 links at 200, sized by the
      // minimum of cl 6-7-1 item 2 (p.6-69) on every run: its own weight over
      // a 1.75 to 3.55 m clear span is nothing against a 250 x 500 section.
      expect(design.steelKg, closeTo(358.331, 0.01));
      expect(design.steelRateKgM3, closeTo(60.2, 0.1));
      final gap = design.sheetSteelKg - design.steelKg;
      expect(gap, closeTo(236.98, 0.02));
      expect(gap / design.sheetSteelKg, closeTo(0.398, 0.001));
    });
  });

  group('the geometry follows the footings, not the grid', () {
    test('a footing that is not there takes its ties with it', () {
      // F5 is the interior footing: four ties meet it. With it gone the
      // building has thirteen, and no run names it.
      final without = designTieBeams(
        _sheetFootings(drop: 'F5'),
        config: _sheetConfig,
      );
      expect(without.count, 13);
      for (final r in without.runs) {
        expect(r.fromColumn, isNot('F5'));
        expect(r.toColumn, isNot('F5'));
      }
    });

    test('a footing that grows shortens the ties that meet it', () {
      // F4 has three ties. Growing it by 0.2 m takes 0.1 m off each of them.
      final grown = designTieBeams(
        _sheetFootings(grow: 'F4', growFooting: 0.2),
        config: _sheetConfig,
      );
      final base = designTieBeams(_sheetFootings(), config: _sheetConfig);
      final touching = base.runs
          .where((r) => r.fromColumn == 'F4' || r.toColumn == 'F4')
          .length;
      expect(touching, 3);
      expect(grown.lengthM, closeTo(base.lengthM - 0.1 * touching, 1e-9));
    });

    test('two footings that meet are not tied', () {
      // 0.5 m apart in the grid, 2.15 m and 2.15 m wide: the faces overlap, so
      // there is no tie to build, and the pair is named instead of dropped.
      const points = <TieBeamPoint>[
        TieBeamPoint(
          column: 'A',
          i: 0,
          j: 0,
          xM: 0,
          yM: 0,
          footingWidthM: 2.15,
          footingLengthM: 2.15,
        ),
        TieBeamPoint(
          column: 'B',
          i: 1,
          j: 0,
          xM: 0.5,
          yM: 0,
          footingWidthM: 2.15,
          footingLengthM: 2.15,
        ),
      ];
      final d = designTieBeams(points, config: _sheetConfig);
      expect(d.count, 0);
      expect(d.refused, hasLength(1));
      expect(d.refused.first.$1, 'A-B');
    });
  });

  group('a design that cannot run says why', () {
    test('no width, no depth, no grades: named one at a time', () {
      final d = designTieBeams(
        _sheetFootings(),
        config: const TieBeamConfig(widthMm: 0, depthMm: 0),
      );
      expect(d.designed, isFalse);
      expect(d.runs, isEmpty);
      expect(d.missing, hasLength(4));
      expect(d.missing.first, contains('C98'));
    });

    test('the flag off is a building with no ties, not zeros', () {
      final d = designTieBeams(
        _sheetFootings(),
        config: const TieBeamConfig(enabled: false),
      );
      expect(d.runs, isEmpty);
      expect(d.refused, hasLength(1));
      expect(d.refused.first.$2, contains('C97'));
    });
  });

  group('a long tie is sized by its moment, not by the minimum', () {
    test('10 m clear span: 262 mm2 a face, 3 T12, 83.7 kg', () {
      // 250 x 500 at 25 kN/m3 is 3.125 kN/m, so M = w L2 / 8 = 39.06 kNm on a
      // 10 m clear span, and d = 500 - 50 - 8 = 442 mm. The section's own
      // arithmetic gives 266.005 mm2, which is over the 187.5 mm2 minimum:
      // this is the branch the sheet's flat 100 kg/m3 never reaches, and it
      // has to be exercised or the flexure path is dead code with a test that
      // passes because nothing runs it.
      const points = <TieBeamPoint>[
        TieBeamPoint(
          column: 'A',
          i: 0,
          j: 0,
          xM: 0,
          yM: 0,
          footingWidthM: 2.0,
          footingLengthM: 2.0,
        ),
        TieBeamPoint(
          column: 'B',
          i: 1,
          j: 0,
          xM: 12,
          yM: 0,
          footingWidthM: 2.0,
          footingLengthM: 2.0,
        ),
      ];
      final r = designTieBeams(points, config: _sheetConfig).runs.single;
      expect(r.clearLengthM, closeTo(10.0, 1e-9));
      expect(r.momentKNm, closeTo(39.0625, 1e-9));
      expect(r.shearKN, closeTo(15.625, 1e-9));
      // The steel moved from 262.155 when d became the depth to the bar: the
      // engine now measures d = h - cover - link - db/2 = 500 - 50 - 8 - 6 =
      // 436, not 442. A smaller d carries less moment, so the same tie needs
      // 3.85 mm2 more a face. The bar is unchanged: 3 T12 still covers it.
      expect(r.asFlexureMm2, closeTo(266.005, 0.01));
      expect(r.asMinMm2, closeTo(187.5, 1e-9));
      expect(r.asPerFaceMm2, closeTo(266.005, 0.01));
      expect(r.barCount, 3);
      expect(r.barMm, 12);
      expect(r.steelKg, closeTo(83.737, 0.01));
    });
  });

  group('the seismic flag is answered by the member, not assumed', () {
    test('every footing tied on the sheet plan', () {
      final points = _sheetFootings();
      final d = designTieBeams(points, config: _sheetConfig);
      expect(foundationsTied(d, points), isTrue);
    });

    test('one pad left alone is not a tied foundation', () {
      // F5 is cut out of the plan, so the four pads that tied to it lose that
      // tie. F1 still has F2 and F4, F8 still has F7 and F9: drop a corner pad
      // as well and the foundation is no longer fully tied.
      final points = _sheetFootings(drop: 'F1');
      final d = designTieBeams(points, config: _sheetConfig);
      expect(foundationsTied(d, points), isTrue);
      const lonely = <TieBeamPoint>[
        TieBeamPoint(
          column: 'X',
          i: 9,
          j: 9,
          xM: 40,
          yM: 40,
          footingWidthM: 2.0,
          footingLengthM: 2.0,
        ),
      ];
      final alone = designTieBeams(
        <TieBeamPoint>[...points, ...lonely],
        config: _sheetConfig,
      );
      expect(alone.runs, hasLength(d.runs.length));
      expect(foundationsTied(alone, <TieBeamPoint>[...points, ...lonely]), isFalse);
    });
  });

  group('the quantity layer carries it as the fifth element', () {
    test('the model gives ties from its own footings, every one positive', () {
      final model = _model();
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
      final ties = tieBeamsForModel(
        model,
        footings,
        config: const TieBeamConfig(fcu: 30, fy: 400),
      );
      expect(footings.results, hasLength(12));
      expect(ties.count, 17);
      for (final r in ties.runs) {
        expect(r.clearLengthM, greaterThan(0));
        expect(r.steelKg, greaterThan(0));
      }
    });

    test('the concrete parts gain a tie-beam line with its own amount', () {
      final model = _model();
      final columns = modelColumnDesign(
        model,
        const [], const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
          fcu: 30,
          fy: 400,
          nFloors: 5,
          topEndCase: ColumnEndCase.one,
          bottomEndCase: ColumnEndCase.one,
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
      final ties = tieBeamsForModel(
        model,
        footings,
        config: const TieBeamConfig(fcu: 30, fy: 400),
      );
      final concrete = ConcreteQuantities.of(
        model: model,
        columns: columns,
        footings: footings,
        tieBeams: ties,
      );
      final part = concrete.byId('tie_beams');
      expect(part, isNotNull);
      expect(part!.volumeM3, closeTo(ties.concreteM3, 1e-9));
      // The total is the parts added, tie beams included.
      final sum = concrete.parts.fold<double>(0.0, (a, p) => a + p.counted);
      expect(concrete.totalM3, closeTo(sum, 1e-9));
      expect(concrete.totalM3, greaterThan(part.counted));

      // And with no tie design the line is an absence with a sentence, never a
      // zero.
      final none = ConcreteQuantities.of(
        model: model,
        columns: columns,
        footings: footings,
      );
      final empty = none.byId('tie_beams');
      expect(empty!.volumeM3, isNull);
      expect(empty.missing, isNotNull);
    });
  });
}
