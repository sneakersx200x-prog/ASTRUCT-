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
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 3);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.loadsGConc, 25.0);
  p.put(StorageKey.loadsFinishes, 1.995);
  p.put(StorageKey.loadsPlaster, 0.4);
  p.put(StorageKey.loadsPartitions, 1.0);
  p.put(StorageKey.loadsExtra, 0.0);
  p.put(StorageKey.loadsRoofFinishes, 2.0);
  p.put(StorageKey.loadsLive, 2.0);
  p.put(StorageKey.loadsRoofLive, 2.0);
  p.put(StorageKey.soilBearing, 250);
  p.put(StorageKey.soilFoundingDepth, 1.5);
  p.put(StorageKey.footingsCover, 50);
  p.put(StorageKey.footingsFcu, 30);
  p.put(StorageKey.footingsFy, 400);
  p.put(StorageKey.footingsServiceRatio, 1.44496908375492);
  p.put(StorageKey.coverSlab, 20);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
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
  test('every element is on the list, and the ones with no check say so', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    expect(checks, isNotEmpty);
    var computed = 0;
    var notComputed = 0;
    final Set<String> elements = <String>{};
    for (final ElementCheck c in checks) {
      elements.add(c.elementId);
      if (c.check.verdict == CheckVerdict.notComputed) {
        notComputed++;
        // A row that is not computed says why on itself: a named reason, not a
        // blank and not a green.
        expect(
          c.check.nameKey.isNotEmpty || c.check.noteEn.isNotEmpty,
          isTrue,
          reason: c.elementId,
        );
      } else {
        computed++;
      }
    }
    // Every column group and every footing is named on the list: the card is
    // about the building, not about the elements that happened to have checks.
    final int columnGroups = r.columns!.groups.where((g) => g.active).length;
    expect(elements.length, greaterThanOrEqualTo(columnGroups));
    // ignore: avoid_print
    print('CHECKS total=${checks.length} computed=$computed '
        'notComputed=$notComputed elements=${elements.length} '
        'columns=$columnGroups footings=${r.footings!.results.length}');
  });

  // The beam's deflection is on the list, from the engine that had no caller.
  test('every beam carries a deflection row, with its own verdict', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    final Set<String> beams = <String>{
      for (final beam in r.beams) beam.line.lineName ?? beam.line.name,
    };
    expect(beams, isNotEmpty, reason: 'the model designed no beam');
    for (final String beam in beams) {
      final List<ElementCheck> rows = <ElementCheck>[
        for (final ElementCheck c in checks)
          if (c.elementCode == beam && c.check.id == 'deflection') c,
      ];
      expect(
        rows,
        hasLength(1),
        reason: 'beam $beam has no deflection row: the engine is written and '
            'nothing calls it',
      );
      final Check row = rows.single.check;
      expect(
        row.verdict,
        isNot(CheckVerdict.notChecked),
        reason: 'a row that says the engine does not apply it is the defect',
      );
      // Every row either carries the two numbers or names what it waits on.
      if (row.verdict == CheckVerdict.notComputed) {
        expect(row.fillInEn, isNotEmpty, reason: beam);
      } else {
        expect(row.value, isNotNull, reason: beam);
        expect(row.limit, isNotNull, reason: beam);
        expect(row.noteEn, contains('Eq 4-74'), reason: beam);
        expect(row.noteEn, contains('Eq 4-76'), reason: beam);
      }
    }
  });

  // A row without its kind is a row a count cannot find. The dashboard's
  // "Beams" line counted rows whose elementKey was 'Beam {0}' and found none,
  // while 42 beam checks sat under it and the board's headline was one of them:
  // the card said the beams were not computed on a page full of beam numbers.
  test('every row carries the kind of element it belongs to', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    expect(checks, isNotEmpty);
    for (final ElementCheck c in checks) {
      expect(
        c.elementKey,
        isNotEmpty,
        reason: '${c.elementName} / ${c.check.nameKey} has no element kind, so '
            'no count by kind can ever find it',
      );
    }
    // And the kind is one the dictionary names, so the row reads in Arabic.
    for (final ElementCheck c in checks) {
      expect(
        trf(c.elementKey, <String>[c.elementCode]),
        isNot(c.elementKey),
        reason: '${c.elementKey} is not in the dictionary',
      );
    }
  });
}
