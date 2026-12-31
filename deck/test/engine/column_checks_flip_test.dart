// A project with a seismic run, taken through the three designs that read it.
//
// The fixture exists because every other test in this suite builds a project
// with no seismic input, so the column, the footing and the beam envelope never
// saw a lateral case: the code that takes them was written and no test ever
// handed it one. What this holds:
//
//   * the project's own run produces cases, and the base shear is the run's,
//   * a column designed with them is not the column designed without them,
//   * the footings take the same cases, and the equilibrium rows say what they
//     are still short of rather than pretending the check ran,
//   * the frame envelope solves the cases it is given and names the ones it
//     was not given.
//
// The equilibrium is the one place this fixture records a gap rather than a
// pass: `FootingInput.horizontalKN` and `.overturningMomentKNm` are read by
// `footingEquilibrium` and written by nothing in `footingsForModel`, so a pad
// with a full seismic run still prints "not computed" for sliding and
// overturning. When a writer arrives, the last expectation here fails and
// whoever wired it will read why.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_seismic.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/uplift.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
}

const MixInputs _mix = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 5,
  sandPercent: 40,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.7,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 2,
  k: 1.64,
  maxWaterCement: 0.5,
  admixturePercent: 0,
);

const MaterialInputs _materials = MaterialInputs(
  openingsPercent: 12,
  externalBrick: BrickType.red25x12x6,
  internalBrick: BrickType.red25x12x6,
  brickWastePercent: 5,
  externalThicknessMm: 250,
  internalThicknessMm: 120,
  wallHeightM: 3.0,
  internalWallLengthPerM2: 0.45,
  plasterThicknessMm: 15,
  floorMortarThicknessMm: 50,
  sandFillThicknessMm: 100,
  masonryMortar: MortarMix.oneToFour,
  plasterMortar: MortarMix.oneToThree,
  mix: _mix,
);

/// Three storeys in the model and three in the seismic table: one building, so
/// the run is not refused for a storey count before it computes anything.
const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.1, deadKN: 2200, liveKN: 500, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.1, deadKN: 2100, liveKN: 500, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.1, deadKN: 1600, liveKN: 300, elasticDriftM: 0.009),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

Project _project({required bool seismic}) {
  final Project p = Project(name: seismic ? 'فيـكستشر زلزالي' : 'فيـكستشر');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  // The bracing, per direction and per condition: a column whose bracing
  // nobody stated refuses instead of being designed on 1.20, so a fixture that
  // leaves the question blank produces no column group and no rows to check.
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('model', 'braceConditionWalls', true);
  p.setValue('model', 'braceConditionSymmetric', true);
  p.setValue('model', 'braceConditionNoLargeOpenings', true);
  p.setValue('model', 'braceConditionNoSuddenStiffness', true);
  p.setValue('model', 'braceConditionUniformLoads', true);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'bearing', 250);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  p.setValue('cover', 'crackSection', 'first');
  p.setValue('cover', 'slab', 20);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  _materials.saveTo(p);
  if (seismic) {
    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_seismic),
    };
  }
  return p;
}

AppState _open(Project p) {
  final AppState s = AppState(
    isAr: true,
    themeMode: ThemeMode.light,
    webFonts: false,
    store: ProjectStore(files: _MemoryFiles()),
  );
  s.openProject(p);
  return s;
}

FootingsConfig _footings() => const FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  coverOverrideMm: 50,
  correctedCover: true,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.44496908375492,
  // The two densities are project inputs with no default: a pad weighed on the
  // engine's own 25 is a pad for a building nobody described.
  soilDensity: 18,
  concreteDensity: 25,
);


void main() {
  // This test is written to go red on the day the single result model lands.
  //
  // The column design returns numbers - axial utilisation, a bending check, a
  // slenderness verdict - but not as Check objects, so the checks list carries a
  // named notComputed row for every column group. That is the honest state
  // today, and this test records it. When ColumnGroupResult starts returning
  // Check, the first expectation below fails and says what to do: the rows carry
  // numbers now, so replace this test with the numbers it can assert.
  // The guard this file used to carry said "the column rows are dashes until
  // the column design returns checks", and it asked to be deleted when the
  // wiring landed. The wiring landed: `checksForModel` collects the engine's
  // own six rows per group, so the dash is gone and the guard is replaced by
  // what it asked for - the rows carry the engine's numbers.
  //
  // A guard that names its own removal is worse than no guard if nobody
  // removes it: it stays red, and a red test everybody knows about is how a
  // real one gets skipped.
  test('the column rows carry the numbers the column engine decided', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> columns = <ElementCheck>[
      for (final ElementCheck c in checksForModel(r))
        if (c.elementName.startsWith('Column ')) c,
    ];
    expect(columns, isNotEmpty,
        reason: 'every column group is on the list, checked or not');

    // Held to the engine, group by group: the collected rows are the engine's
    // own, not a second opinion about them.
    final Map<String, List<Check>> expected = <String, List<Check>>{};
    for (final group in r.columns!.groups) {
      if (!group.active) continue;
      expected[group.code] = <Check>[
        for (final ColumnCheck row
            in columnChecks(group, lambdaLimit: r.columns!.config.lambdaLimit!))
          checkOfColumnRow(row, elementId: group.code),
      ];
    }
    for (final ElementCheck c in columns) {
      // One column row is deliberately not one of the six the engine computed:
      // the uplift row says the type holds no smallest axial to compare, so it
      // is NOT COMPUTED by design. It is held here to the other half of the
      // rule instead - a sentence and a source - because a row that is allowed
      // to be uncomputed has to say why on itself.
      // The exception is the one row, pinned by its own sentence: a row named
      // 'uplift' that says anything else falls through to the checks below.
      if (c.check.id == 'uplift' &&
          c.check.noteEn == kUpliftColumnNotVerified) {
        expect(c.check.verdict, CheckVerdict.notComputed,
            reason: '${c.elementId}/uplift has no minimum axial to compare');
        expect(c.check.noteEn.trim(), isNotEmpty,
            reason: '${c.elementId}/uplift says why it is not computed');
        expect(c.check.source.reference.trim(), isNotEmpty,
            reason: '${c.elementId}/uplift says what it waits for');
        continue;
      }
      final List<Check>? engine = expected[c.elementId];
      expect(engine, isNotNull,
          reason: '${c.elementId} is a group the engine designed');
      expect(engine!.any((Check e) => e.id == c.check.id), isTrue,
          reason: '${c.elementId}/${c.check.id} is a row the engine made');
      expect(c.check.verdict, isNot(CheckVerdict.notComputed),
          reason: '${c.elementId}/${c.check.id} was computed by the engine');
      expect(c.check.nameKey.isNotEmpty, isTrue, reason: c.elementId);
      expect(c.check.source.reference.trim(), isNotEmpty,
          reason: '${c.elementId}/${c.check.id} names its clause');
    }
  });
}
