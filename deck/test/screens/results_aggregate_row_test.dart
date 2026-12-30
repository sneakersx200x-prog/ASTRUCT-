// The aggregate row on the results board.
//
// The material takeoff counts `gravelM3` - the mix's coarse aggregate over the
// concrete the bill measured - and the board said «الركام: not wired» over it,
// with a sentence about the result not reaching the bill. The result was in the
// bill's own takeoff, one field away.
//
// What this measures: the row reads that field and nothing else, and on a
// project whose takeoff has not run it names the inputs that are missing -
// the reference building's own list - instead of printing zero. What it does
// not measure: the number itself on a project whose takeoff ran; the takeoff's
// own tests hold that arithmetic.
import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/design/quantities/mix_design.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/design/quantities/material_takeoff.dart';
import 'package:astruct/engine/design/quantities/project_materials.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';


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

/// The reference building with a complete material set on it, so the takeoff
/// runs: the reference project alone refuses on thirteen inputs and no number
/// of its own is ever checked.
Project _completeProject() {
  final Project p = referenceProject();
  _materials.saveTo(p);
  return p;
}

FamilyRow _row(ResultsData data) =>
    data.families.firstWhere((FamilyRow f) => f.id == 'aggregate');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the row is the takeoff\'s own gravel, and it is multiplied once', () {
    final AppState app = AppState(webFonts: false)..openProject(_completeProject());
    final ProjectMaterials materials = app.reading()!.materials!;
    final MaterialTakeoff takeoff = materials.takeoff!;
    final MixDesign mix = MixDesign.compute(_mix);
    final FamilyRow row = _row(ResultsData.read(app));

    // The takeoff's own arithmetic, restated: the mix's gravel per cubic metre
    // times the concrete the bill measured.
    final double byHand =
        materials.concreteVolumeM3! * mix.gravelM3PerM3;
    expect(takeoff.gravelM3, closeTo(byHand, 1e-9),
        reason: 'the takeoff multiplies the mix by the concrete volume once');
    expect(row.value, closeTo(byHand, 1e-9),
        reason: 'the row is that number, not a second multiplication of it');
    expect(row.state, FamilyState.none);
    expect(row.unit, 'm3');
    // The defect this row could have had: multiplying the mix again by the
    // concrete volume. On this building that is a factor of
    // ${materials.concreteVolumeM3}, so the two numbers cannot be confused.
    expect(row.value, isNot(closeTo(byHand * materials.concreteVolumeM3!, 1e-6)),
        reason: 'a row that multiplies twice is not a row that reads');
  });

  test('a takeoff that has not run names every input it is missing', () {
    final AppState app = AppState(webFonts: false)..openProject(referenceProject());
    final ProjectMaterials materials = app.reading()!.materials!;
    expect(materials.takeoff, isNull,
        reason: 'the reference building states no walls, mix or mortar');
    final FamilyRow row = _row(ResultsData.read(app));
    expect(row.computed, isFalse, reason: 'no number without a takeoff');
    expect(row.missing, isNotNull);
    expect(row.missing, isNotEmpty);
    // The list is the engine's own: the first input it names appears in the row.
    expect(row.missing, contains(materials.missing.first));
    expect(row.missing, isNot(contains('0')));
  });

  test('no project: the row says the takeoff has not run, and prints no zero',
      () {
    final FamilyRow row = _row(
      ResultsData(families: ResultsData.familiesForTest()),
    );
    expect(row.computed, isFalse);
    expect(row.missing, isNotNull);
    expect(row.missing, isNotEmpty);
  });
}
