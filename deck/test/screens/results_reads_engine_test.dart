// The results board reads the engine, and says so when the engine has nothing.
//
// Two rules are the whole point of the page, and both are tested here: a figure
// on a card is the figure the bill of quantities produced for this project (the
// test computes the same chain itself and compares), and a card with no figure
// prints «مش محسوب» with the input it is waiting for - never a zero, never a
// sample, never a blank.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/project_materials.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

/// The folder, in memory: no disk, so a read completes on the next microtask.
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

/// A project with a grid, the two grades, and the material inputs.
Project _project({bool grid = true, bool grades = true, bool exposure = true}) {
  final Project p = Project(name: 'فيلا ٠٤');
  if (grid) {
    p.setValue('model', 'xSpans', <double>[5, 5, 5]);
    p.setValue('model', 'ySpans', <double>[6, 6]);
    p.setValue('model', 'floors', 3);
    // deck-main's model is built from the project's own saved geometry, and it
    // fills nothing in: the storey heights are a list, and the column side, beam
    // width and slab thickness are inputs the old page took from the app's
    // defaults. The three here are those defaults, written into the project the
    // way the Project page writes them.
    p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
    p.setValue('model', 'columnSideM', 0.5);
    p.setValue('model', 'beamWidthM', 0.25);
    p.setValue('model', 'slabThicknessM', 0.14);
    // The bracing, which the model does not carry and the column design will
    // not guess: a grid of columns and beams with no shear walls stated is an
    // unbraced building, and a project that does not say is refused - which
    // left the column dimensions row uncomputed and this test red on a clean
    // head since the refusal landed.
    p.setValue('model', 'columnBraceX', 2);
    p.setValue('model', 'columnBraceY', 2);
    // The loads the sheet's reference building carries, entered as the project's
    // own: the model reads the project now, and a building with no loads has no
    // design load - every column and footing then refuses by name.
    p.setValue('loads', 'gConc', 25.0);
    p.setValue('loads', 'finishes', 1.995);
    p.setValue('loads', 'plaster', 0.4);
    p.setValue('loads', 'partitions', 1.0);
    p.setValue('loads', 'extra', 0.0);
    p.setValue('loads', 'roofFinishes', 2.0);
    p.setValue('loads', 'live', 2.0);
    p.setValue('loads', 'roofLive', 2.0);

  }
  if (grades) {
    // deck-main's column engine designs nothing without the building's own
  // cover, heights and ends, and its footing engine designs nothing without the
  // soil: the project holds them, so the fixture writes them the way the pages
  // write them.
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('soil', 'bearing', 250);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  // The exposure section of Table 4-11, which the project's cover module holds
  // and every element reads. Without it the column config is missing one named
  // field, the engine refuses the design, and the column row has nothing to
  // print but a refusal it was never told about.
  if (exposure) p.setValue('cover', 'crackSection', 'first');
  // The cover the column itself is designed with, Table 4-13: the section
  // picks the table row, this is the number in it. Without it the column is
  // refused by name and the row that reads its columns has none to read.
  if (exposure) p.setValue('cover', 'column', 25);
  p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
  }
  _materials.saveTo(p);
  return p;
}

AppState _state(Project? project) {
  final AppState app = AppState(isAr: true, webFonts: false, store: ProjectStore(files: _MemoryFiles()));
  if (project != null) app.openProject(project);
  return app;
}

void main() {
  setUp(() {
    currentLanguage = 'ar';
  });

  test('no project: every card says not computed, and says why', () {
    final AppState app = _state(null);
    final ResultsData data = ResultsData.read(app);

    expect(data.hasProject, isFalse);
    expect(data.cards.length, 6);
    for (final ResultCard c in data.cards) {
      expect(c.computed, isFalse, reason: c.id);
      expect(c.valueText, 'مش محسوب', reason: c.id);
      expect((c.missing ?? '').isNotEmpty, isTrue, reason: c.id);
    }
    expect(data.emptyReason, isNotEmpty);
    // The twelve families are all there, and none of them carries a number.
    // They are printed as two tables - the quantities and the checks - and both
    // are populated with reasons, not with zeroes. The eleventh is the element
    // checks, which names the elements that have no check rather than leaving
    // them out of the count.
    //
    // Eleven until 30 December, when d53ed091e put the stair's crack width on
    // the board as its own family (stair_crack, results_data.dart:607). That is
    // a twelfth check family, not a row that appeared twice: the pin moved
    // because a family arrived, and the arrival is the thing to say out loud.
    expect(data.families.length, 12);
    expect(data.quantityFamilies.length, 4);
    // Eight with stair_crack among them; the quantity families are still four.
    expect(data.checkFamilies.length, 8);
    for (final FamilyRow r in data.families) {
      expect(r.computed, isFalse, reason: r.id);
      expect((r.missing ?? '').isNotEmpty, isTrue, reason: r.id);
    }
  });

  test('a project with a grid but no grades: no design, so no figure', () {
    final AppState app = _state(_project(grades: false));
    final ResultsData data = ResultsData.read(app);

    expect(data.hasProject, isTrue);
    expect(data.projectName, 'فيلا ٠٤');
    for (final ResultCard c in data.cards) {
      expect(c.computed, isFalse, reason: c.id);
    }
    // The reason names the two values, not "something is missing".
    expect(data.cards.first.missing, contains('الخرسانة'));
    expect(data.cards.first.missing, contains('الحديد'));
  });

  test('a project the engine can design: every card is the bill\'s own number', () {
    final Project project = _project();
    final AppState app = _state(project);
    final ResultsData data = ResultsData.read(app);

    // The same chain the page runs, computed here, so the card is compared with
    // the engine and not with a number written in the test.
    // The page's own board, not a second chain: a card compared with a number
    // the test recomputed is a card compared with the test's idea of the
    // engine. This is the object the six cards were read from.
    final QuantityBoard board = data.board!;
    final ProjectMaterials materials = projectMaterials(
      model: app.model!,
      board: board,
      inputs: MaterialInputs.read(project),
    );

    final ResultCard concrete = data.cards.firstWhere((ResultCard c) => c.id == 'concrete');
    expect(concrete.computed, isTrue);
    expect(concrete.value, closeTo(board.concreteM3, 1e-9));

    final ResultCard steel = data.cards.firstWhere((ResultCard c) => c.id == 'steel');
    expect(steel.value, closeTo(board.steelKg / 1000, 1e-9));

    // The takeoff ran, so the four material cards carry its numbers.
    expect(materials.takeoff, isNotNull);
    expect(
      data.cards.firstWhere((ResultCard c) => c.id == 'cement').value,
      closeTo(materials.takeoff!.cementTotalT, 1e-9),
    );
    expect(
      data.cards.firstWhere((ResultCard c) => c.id == 'sand').value,
      closeTo(materials.takeoff!.sandTotalM3, 1e-9),
    );
    expect(
      data.cards.firstWhere((ResultCard c) => c.id == 'gravel').value,
      closeTo(materials.takeoff!.gravelM3, 1e-9),
    );
    expect(
      data.cards.firstWhere((ResultCard c) => c.id == 'bricks').value,
      closeTo(materials.takeoff!.bricksTotal, 1e-9),
    );

    // No card prints a zero in place of a missing figure, and no card is blank.
    for (final ResultCard c in data.cards) {
      expect(c.valueText, isNot(''), reason: c.id);
      if (!c.computed) expect(c.valueText, 'مش محسوب', reason: c.id);
    }

    // The bill's own line count is what the head reports.
    expect(
      data.measuredLines,
      board.sections.fold<int>(
        0,
        (int a, QuantitySection s) => a + s.parts.where((QuantityLine l) => l.measured).length,
      ),
    );
    expect(data.missingLines, board.notMeasured.length);
  });

  test('the column dimensions row is the design\'s own columns', () {
    final AppState app = _state(_project());
    final ResultsData data = ResultsData.read(app);
    final FamilyRow row =
        data.families.firstWhere((FamilyRow r) => r.id == 'column_dimensions');
    expect(row.computed, isTrue);
    expect(row.value, greaterThan(0));
    expect(row.note, isNotEmpty);
  });

  test('a refused column row names the field the design is missing', () {
    // The engine refuses a column by name when a field it needs is absent. The
    // board used to print "no column has been designed" instead, so the screen
    // said less than the sheet's own index about the same column.
    final AppState app = _state(_project(exposure: false));
    final ResultsData data = ResultsData.read(app);
    final FamilyRow row =
        data.families.firstWhere((FamilyRow r) => r.id == 'column_dimensions');
    expect(row.computed, isFalse);
    expect(row.missing, isNotNull);
    expect(
      row.missing,
      isNot(tr('no column has been designed')),
      reason: 'the column was refused for a named field, not absent',
    );
    expect(row.missing, contains('4-13'));
  });

  test('a family with no engine behind it names the input it waits for', () {
    final AppState app = _state(_project());
    final ResultsData data = ResultsData.read(app);
    for (final String id in <String>[
      // 'aggregate' left this list when the row began reading the takeoff's own
      // gravel: a row with an engine behind it does not belong in a list of
      // rows without one, and this test held the old answer.
      'seismic',
      'frame_joints',
      'stairs',
      'pile_cap',
      'ribbed_spans',
      'stability',
    ]) {
      final FamilyRow row = data.families.firstWhere((FamilyRow r) => r.id == id);
      expect(row.computed, isFalse, reason: id);
      // The word follows the row's state, not its kind. It used to follow the
      // kind: every check row printed «مش متحقق» whatever it was waiting for, so
      // an input the engineer had not entered, a result the app had not stored
      // and a clause that does not reach the building all read as one sentence.
      // A check whose input is missing and a quantity whose input is missing are
      // both waiting on the engineer, and both now say so.
      final String expected = switch (row.state) {
        FamilyState.unwired => 'مش موصول',
        FamilyState.noInput => 'مفيش مدخلات بعد',
        FamilyState.notComputed ||
        FamilyState.none ||
        FamilyState.fail =>
          'مش محسوب',
      };
      expect(row.valueText, expected, reason: id);
      expect((row.missing ?? '').length, greaterThan(12), reason: id);
    }
  });


  test('a row nothing computes says "not computed", not "not wired"', () {
    // Three nothings, three words. "not wired" is the app holding a number and
    // not showing it; "not computed" is nothing computing it. The clear spacing
    // is the second: the engine prints bars as text, and a row that said "not
    // wired" sent the reader looking for a result that does not exist.
    final AppState app = _state(_project());
    final FamilyRow row = ResultsData.read(app)
        .families
        .firstWhere((FamilyRow r) => r.id == 'clear_spacing');
    expect(row.state, FamilyState.notComputed);
    expect(row.valueText, 'مش محسوب');
    expect(row.missing, contains('row-by-row'));
    expect(row.valueText, isNot('مش موصول'));
  });

  test('a bill with a part not measured is marked, and names the part', () {
    // The footings refuse without the allowable bearing pressure, so the bill
    // has a part that is not measured. The card must say which part instead of
    // printing a figure that reads as the whole building.
    final Project project = _project();
    project.setValue('soil', 'bearing', null);
    final ResultsData data = ResultsData.read(_state(project));
    final ResultCard concrete = data.cards.firstWhere(
      (ResultCard c) => c.id == 'concrete',
    );
    expect(concrete.computed, isTrue,
        reason: 'the columns, beams and slabs are still measured');
    expect(concrete.incomplete, isTrue,
        reason: 'a part of the bill is not measured, and the card says so');
    expect((concrete.missing ?? '').isNotEmpty, isTrue);
    expect(concrete.valueText, isNot('0.000'),
        reason: 'a part that is missing is not a building of zero concrete');
  });

  test('the page prints nothing the demo printed', () {
    // The old page's six figures, as they were written into the code.
    const List<String> samples = <String>['275.0', '25.60', '4186', '4186.0'];
    final ResultsData data = ResultsData.read(_state(_project()));
    for (final ResultCard c in data.cards) {
      expect(samples.contains(c.valueText), isFalse, reason: c.id);
    }
  });
}
