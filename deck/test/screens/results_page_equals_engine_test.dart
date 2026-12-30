// The page's numbers are the engine's numbers, on the same building.
//
// Two wiring gaps made that untrue, and neither of them showed as an error:
// the model the page built carried no `ProjectInputs`, so every design that
// reads a grade refused and the beams, columns and footings left the bill; and
// the board was given neither the slab panels nor the tie beams, so the slab
// steel and the ties never reached it. The page then printed a smaller building
// with no word about what it had left out.
//
// This test is the one number that says the two paths agree: the card is the
// board's own figure, and the board's parts are the building's members.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/footings_for_3d.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/results/results_data.dart';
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
  Future<void> write(String name, String contents) async =>
      held[name] = contents;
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

Project hisProject() {
  final Project p = Project(name: '15x12');
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 5);
  p.put(StorageKey.modelStoreyHeights, <double>[3.5, 3.0, 3.0, 3.0, 3.0]);
  p.put(StorageKey.modelColumnSideM, 0.4);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  p.put(StorageKey.slabBarDia, 16);
  p.put(StorageKey.coverSlab, 20);
  p.put(StorageKey.coverColumn, 25);
  p.put(StorageKey.coverBeam, 25);
  p.put(StorageKey.loadsGConc, 3.5);
  p.put(StorageKey.loadsFinishes, 1.5);
  p.put(StorageKey.loadsPlaster, 0.5);
  p.put(StorageKey.loadsPartitions, 1.0);
  p.put(StorageKey.loadsExtra, 0.395);
  p.put(StorageKey.loadsRoofFinishes, 1.5);
  p.put(StorageKey.loadsLive, 2.0);
  p.put(StorageKey.loadsRoofLive, 1.5);
  p.setValue(kFootingsModule, 'qAllow', 250);
  p.setValue(kFootingsModule, 'foundingDepth', 1.5);
  p.setValue(kFootingsModule, 'cover', 50);
  p.setValue(kFootingsModule, 'serviceRatio', 1.44496908375492);
  _materials.saveTo(p);
  return p;
}

AppState stateWith(Project p) {
  final AppState app = AppState(
    isAr: true,
    webFonts: false,
    store: ProjectStore(files: _MemoryFiles()),
  );
  app.openProject(p);
  return app;
}

void main() {
  setUp(() => currentLanguage = 'ar');

  test('the model the page builds carries the project inputs', () {
    final AppState app = stateWith(hisProject());
    expect(app.model, isNotNull);
    expect(app.model!.inputs.numberOr(StorageKey.slabFcu, -1), 30);
    expect(app.model!.inputs.numberOr(StorageKey.slabFy, -1), 400);
    expect(app.model!.beamDepthPerLine, isNotEmpty,
        reason: 'the beams are designed, so the bill has beams');
  });

  test('the concrete card is the board figure, and the board is the building',
      () {
    final AppState app = stateWith(hisProject());
    final ResultsData data = ResultsData.read(app);
    final board = data.board;
    expect(board, isNotNull);

    final concrete = data.cards.firstWhere((c) => c.id == 'concrete');
    final steel = data.cards.firstWhere((c) => c.id == 'steel');
    expect(concrete.computed, isTrue);
    expect(concrete.value, closeTo(board!.concreteM3, 1e-9));
    expect(steel.computed, isTrue);
    expect(steel.value, closeTo(board.steelKg / 1000, 1e-9));

    final concreteParts = board
        .sectionById('concrete')!
        .parts
        .where((l) => l.measured)
        .map((l) => l.id)
        .toSet();
    expect(concreteParts, contains('slabs'));
    expect(concreteParts, contains('beams'));
    expect(concreteParts, contains('columns'));

    final steelParts = board
        .sectionById('steel')!
        .parts
        .map((l) => l.id)
        .toSet();
    for (final id in <String>[
      'steel_slabs',
      'steel_beams',
      'steel_columns',
      'steel_footings',
      'steel_tie_beams',
      'steel_waste',
    ]) {
      expect(steelParts, contains(id));
    }
  });

  test('a check whose engine ran carries its number, not the word for one '
      'nobody ran', () {
    final AppState app = stateWith(hisProject());
    final data = ResultsData.read(app);
    // The beam schedule computes the clear spacing at the tightest zone and the
    // panels carry their thickness against the thickness the deflection route
    // asks for: both were numbers the page already had and printed as
    // 'not verified'.
    final clear =
        data.families.firstWhere((FamilyRow r) => r.id == 'clear_spacing');
    // The clear spacing is a number when the schedule prints its bars as rows.
    // The base this branch sits on prints them as text, so the row is named
    // rather than numbered - what it may not be is blank: a check row that says
    // nothing is a check the reader thinks passed.
    if (clear.computed) {
      expect(clear.value, greaterThan(0));
      expect(clear.unit, 'mm');
    } else {
      expect((clear.missing ?? ''), isNotEmpty);
    }
    // The slab's thickness against the one the clause asks for: the row that
    // compares them carries the number, and the entered thickness beside it.
    final thick =
        data.families.firstWhere((FamilyRow r) => r.id == 'slab_thickness');
    expect(thick.computed, isTrue);
    expect(thick.unit, 'mm');
    // The deflection value itself is a different check, and the sheet leaves it
    // open: that row names its state instead of claiming a number.
    final defl =
        data.families.firstWhere((FamilyRow r) => r.id == 'deflections');
    expect(defl.computed, isFalse);
    // The ones with no engine behind them keep the word for it.
    for (final id in <String>['seismic', 'frame_joints', 'stability']) {
      final row = data.families.firstWhere((FamilyRow r) => r.id == id);
      expect(row.computed, isFalse, reason: id);
      expect(row.valueText, 'مش متحقق', reason: id);
    }
  });

  test('every steel family is either counted or named', () {
    final AppState app = stateWith(hisProject());
    final data = ResultsData.read(app);
    final steel = data.board!.sectionById('steel')!;
    final named = <String>{
      ...steel.parts.map((l) => l.id),
      ...steel.notMeasured.map((l) => l.id),
    };
    for (final element in <String>['Slabs', 'Beams', 'Columns', 'Footings']) {
      expect(named.contains('steel_${element.toLowerCase()}'), isTrue,
          reason: element);
    }
    for (final l in steel.notMeasured) {
      print('NOTMEASURED ${l.id}: ${l.missing}');
    }
    expect(steel.notMeasured.map((l) => l.id), isNot(contains('steel_slabs')),
        reason: 'the building has 900 m2 of slab: the slabs are counted');
  });
}
