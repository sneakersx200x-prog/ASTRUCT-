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

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_seismic.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import '../support/footing_refusal.dart';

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
  // The fixture is a moment frame, so it is unbraced in both directions
  // (cl 6-4-2, p.6-41). Absent, the column engine refuses every column and the
  // footing set is empty - the three rows that read it then read nothing.
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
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
  p.setValue('cover', 'slab', 20);
  // The place: the seismic page refuses to design without one, because the
  // zone, the exposure and the wind speed all come from it. `cairo` is a row
  // of ECP 201's tables, not a name invented here.
  p.modules[kClimateModule] = <String, dynamic>{
    kClimateInputKey: encodeClimateInput(
      const ClimateInput(placeId: 'cairo', windSite: 'cairo'),
    ),
  };
  // The column's cover: `footings.cover` is the pad's own and `cover/slab` is
  // the slab's, and neither is the cell the column design reads.
  p.setValue('cover', 'column', 25);
  p.setValue('cover', 'beam', 25);
  p.setValue('cover', 'crackSection', 'second');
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
  test('the project with no seismic input has no case, and says why', () {
    final Project p = _project(seismic: false);
    final LateralCases lc = lateralCasesOf(p);
    expect(lc.cases, isEmpty);
    expect(lc.reason, isNotNull,
        reason: 'no cases and no reason is the shape that looks like a pass');
  });

  test('the seismic project produces the run\'s own cases', () {
    final Project p = _project(seismic: true);
    final LateralCases lc = lateralCasesOf(p);
    expect(lc.cases, isNotEmpty);
    expect(lc.baseShearKN, isNotNull);
    expect(lc.baseShearKN!, greaterThan(0));
    for (final LateralCase c in lc.cases) {
      expect(c.isSeismic, isTrue);
      expect(c.storeyForcesKN.length, 3,
          reason: 'three storeys in the run, three forces in the case');
    }
    expect(<String>{for (final LateralCase c in lc.cases) c.axis},
        <String>{'x', 'y'},
        reason: 'both horizontal directions are taken at the full base shear');
  });

  test('a column designed with the cases is not the gravity column', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final BuildingModel model = s.model!;
    final Project p = s.project!;
    final ColumnsConfig cfg = columnsConfigOf(
      model: model,
      project: p,
      fcu: 30,
      fy: 400,
    );
    final List<LateralCase> cases = lateralCasesOf(p).cases;
    final ColumnsDesign gravity =
        modelColumnDesign(model, const <LateralCase>[], cfg);
    final ColumnsDesign seismic = modelColumnDesign(model, cases, cfg);
    expect(gravity.groups.length, greaterThan(0));
    expect(seismic.groups.length, gravity.groups.length);
    var changed = 0;
    for (var i = 0; i < gravity.groups.length; i++) {
      final ColumnGroupResult a = gravity.groups[i];
      final ColumnGroupResult b = seismic.groups[i];
      if (a.bMm != b.bMm ||
          a.hMm != b.hMm ||
          a.barCount != b.barCount ||
          a.steelPct != b.steelPct) {
        changed++;
      }
    }
    expect(changed, greaterThan(0),
        reason: 'the cases reached the design or they did not: a design '
            'identical to the gravity one means nothing was handed over');
    expect(changed, lessThanOrEqualTo(gravity.groups.length));
  });

  test('the footings take the same cases, and the pads move with them', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final BuildingModel model = s.model!;
    final Project p = s.project!;
    final ColumnsConfig cfg = columnsConfigOf(
      model: model,
      project: p,
      fcu: 30,
      fy: 400,
    );
    final List<LateralCase> cases = lateralCasesOf(p).cases;
    final FootingSeismic? fs = footingSeismicOf(p);
    expect(fs, isNotNull);
    expect(fs!.evKN, isNotNull,
        reason: 'the vertical seismic action is the run\'s, not a default');
    final FootingsDesign gravity = footingsForModel(
      model,
      config: _footings(),
      seismic: fs,
      columnsConfig: cfg,
      lateralCases: const <LateralCase>[],
    );
    final FootingsDesign seismic = footingsForModel(
      model,
      config: _footings(),
      seismic: fs,
      columnsConfig: cfg,
      lateralCases: cases,
    );
    expect(seismic.results, isNotEmpty, reason: whyNoFootings(seismic));
    // A case can push a pad's resultant outside its own base, and that pad is
    // refused by name rather than designed on a pressure nobody can build - so
    // the two sets can differ, and the difference is the named skips. The count
    // of designed plus refused pads is what has to stay the same: a pad that
    // vanished without a reason is the defect this asserts against.
    expect(seismic.results.length + seismic.skipped.length,
        gravity.results.length,
        reason: 'a pad that a case pushes outside its base is refused by name, '
            'not dropped from the set');
    for (final FootingSkipped sk in seismic.skipped) {
      expect(sk.reasons.map((FootingReason r) => r.key), contains(footingOutsideBase),
          reason: 'the skipped pad has to say why it has no design');
    }
    var changed = 0;
    // By code, not by index: a pad the case refused is not in the list, and
    // indexing the shorter list compares one pad's numbers with another's.
    final Map<String, FootingResult> underCase = <String, FootingResult>{
      for (final FootingResult r in seismic.results) r.code: r,
    };
    for (final FootingResult a in gravity.results) {
      final FootingResult? b = underCase[a.code];
      if (b == null) continue;
      if (a.sizeBM != b.sizeBM ||
          a.sizeLM != b.sizeLM ||
          a.thicknessMm != b.thicknessMm) {
        changed++;
      }
    }
    expect(changed, greaterThan(0));
  });

  test('the lateral case reaches the pad, and the checks compute', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final BuildingModel model = s.model!;
    final Project p = s.project!;
    final ColumnsConfig cfg = columnsConfigOf(
      model: model,
      project: p,
      fcu: 30,
      fy: 400,
    );
    final List<LateralCase> cases = lateralCasesOf(p).cases;
    final FootingsDesign withCases = footingsForModel(
      model,
      config: _footings(),
      seismic: footingSeismicOf(p),
      columnsConfig: cfg,
      lateralCases: cases,
    );
    final FootingsDesign noCases = footingsForModel(
      model,
      config: _footings(),
      seismic: footingSeismicOf(p),
      columnsConfig: cfg,
      lateralCases: const <LateralCase>[],
    );
    expect(withCases.results, isNotEmpty);
    expect(withCases.results.length + withCases.skipped.length,
        noCases.results.length,
        reason: 'the lateral case can refuse a pad that the gravity case sized, '
            'and the refusal is named: no pad leaves the set without a reason');
    var computed = 0;
    var slidingFailures = 0;
    var overturningFailures = 0;
    var padsChanged = 0;
    for (var i = 0; i < withCases.results.length; i++) {
      final FootingResult a = noCases.results[i];
      final FootingResult b = withCases.results[i];
      final FootingEquilibrium? e = b.equilibrium;
      if (e == null) continue;
      // A pad with a lateral case has a horizontal force and a moment, and both
      // checks run. A pad with none says so and reads neither as zero.
      expect(e.horizontalKN, isNotNull, reason: b.code);
      expect(e.momentKNm, isNotNull, reason: b.code);
      expect(e.lateralCaseName, isNotNull, reason: b.code);
      expect(e.computed, isTrue, reason: b.code);
      computed++;
      if (e.sliding.verdict == CheckVerdict.fail) slidingFailures++;
      if (e.overturning.verdict == CheckVerdict.fail) overturningFailures++;
      if (a.sizeBM != b.sizeBM ||
          a.sizeLM != b.sizeLM ||
          a.thicknessMm != b.thicknessMm) {
        padsChanged++;
      }
    }
    expect(computed, withCases.results.length);
    // The measurement the change is accepted on, recorded here so the next
    // reader does not have to re-run it: how many pads of how many moved, and
    // how many of the two equilibrium checks fail on the pad as designed.
    // ignore: avoid_print
    print('MEASURE pads=${withCases.results.length} changed=$padsChanged '
        'computed=$computed slidingFailures=$slidingFailures '
        'overturningFailures=$overturningFailures');
    for (final FootingResult r in withCases.results) {
      final FootingEquilibrium e = r.equilibrium!;
      // ignore: avoid_print
      print('PAD ${r.code} ${r.sizeBM}x${r.sizeLM} t=${r.thicknessMm} '
          'N=${e.axialKN?.toStringAsFixed(1)} '
          'H=${e.horizontalKN!.toStringAsFixed(1)} '
          'M=${e.momentKNm!.toStringAsFixed(1)} '
          'slide=${e.sliding.value?.toStringAsFixed(2)}/'
          '${e.sliding.limit?.toStringAsFixed(2)} ${e.sliding.verdict.name} '
          'over=${e.overturning.value?.toStringAsFixed(2)}/'
          '${e.overturning.limit?.toStringAsFixed(2)} '
          '${e.overturning.verdict.name}');
    }
  });

  test('the frame envelope solves the cases it is given', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final BuildingModel model = s.model!;
    final Project p = s.project!;
    final List<LateralCase> cases = lateralCasesOf(p).cases;
    final Frame3Envelope withCases = frame3Envelope(
      model,
      fcuMpa: 30,
      lateralCases: cases,
    );
    expect(withCases.casesSolved, isNotEmpty);
    final Frame3Envelope without = frame3Envelope(
      model,
      fcuMpa: 30,
      lateralCases: const <LateralCase>[],
    );
    expect(withCases.moments.length, greaterThan(0));
    expect(without.casesMissing, isNotEmpty,
        reason: 'a frame with no case names them missing rather than designing '
            'on gravity alone');
  });
}
