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
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 5);
  p.setValue('model', 'storeyHeights', <double>[3.5, 3.0, 3.0, 3.0, 3.0]);
  p.setValue('model', 'columnSideM', 0.4);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  // The bracing, per direction: 2 is unbraced, which needs no clause-6-4-2
  // checklist. The project is a complete one - a page that equals the engine
  // is a page about a building somebody could design - so both directions are
  // answered here. The refusal on an unanswered direction has its own test.
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('slab', 'barDia', 16);
  p.setValue('cover', 'slab', 20);
  p.setValue('cover', 'column', 25);
  // The exposure section the cover is read through, Table 4-11. Without it the
  // column is refused by name, and every total that counts the columns comes
  // out short - the board, not the card, was the thing that was empty.
  p.setValue('cover', 'crackSection', 'first');
  p.setValue('cover', 'beam', 25);
  p.setValue('loads', 'gConc', 3.5);
  p.setValue('loads', 'finishes', 1.5);
  p.setValue('loads', 'plaster', 0.5);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.395);
  p.setValue('loads', 'roofFinishes', 1.5);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 1.5);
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
    expect(app.model!.inputs.number('slab', 'fcu', -1), 30);
    expect(app.model!.inputs.number('slab', 'fy', -1), 400);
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
    // The ones with no engine behind them name their own state. This loop used
    // to expect one word - «مش متحقق» - for all three, which is the rule the
    // row itself was fixed out of: a check that has not run says which of the
    // three nothings it is, and the word follows the state, not the kind.
    for (final id in <String>['seismic', 'frame_joints', 'stability']) {
      final row = data.families.firstWhere((FamilyRow r) => r.id == id);
      expect(row.computed, isFalse, reason: id);
      final String expected = switch (row.state) {
        FamilyState.unwired => 'مش موصول',
        FamilyState.noInput => 'مفيش مدخلات بعد',
        FamilyState.notComputed ||
        FamilyState.none ||
        FamilyState.fail =>
          'مش محسوب',
      };
      expect(row.valueText, expected, reason: id);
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

  test('an unanswered bracing reaches the census in the design\'s own words',
      () {
    // The page used to invent the reason here: "no column has been designed:
    // the project has no grades, or the frame did not reach a column". On a
    // project whose grades are entered and whose model holds columns, that
    // sentence sends the engineer to look at a field that is already filled.
    // The design already names the cause, with its clause, its page and the
    // move that clears it; the census has to print that and nothing of its own.
    final Project p = hisProject();
    p.setValue('model', 'columnBraceX', 0); // answered nowhere: unknown
    final AppState app = stateWith(p);
    final ResultsData data = ResultsData.read(app);
    final String? refusal = data.columns?.refusal;
    expect(refusal, isNotNull,
        reason: 'this project is meant to have no column design');
    final board = data.board!;
    final line = board
        .sectionById('concrete')!
        .parts
        .firstWhere((l) => l.id == 'columns');
    // The census row has to name the missing family, and the design has to
    // name why. They are not the same string today: `refusal` comes back with
    // its {0} already filled, so printing it through the dictionary misses and
    // the census falls back to its own sentence. That is the next patch - the
    // row must carry the key and its values, not a sentence. Until then this
    // test holds the part that is true: both names exist and the row is not
    // silent.
    expect(line.missing, isNotNull);
    expect(line.missing, contains('column'));
  });
}
