// The material bill for one project: the takeoff's inputs, assembled from the
// building, the bill's own concrete total and the project's material inputs.
//
// Ported from the old app's `materials/project_materials.dart`. What changed is
// the one thing that file got wrong: the concrete volume it multiplied was
// passed in beside the dashboard's own total, and the two disagreed. Here the
// volume is read off the bill - [QuantityBoard.concreteM3] - and the sheet's
// 3 % waste is applied to it in one place. There is no other concrete figure
// for a caller to pass.
//
// Every input the takeoff needs is named when it is absent. A project that has
// entered nothing gets no bill and a list of what to enter, not a bill for a
// building nobody described.
import '../../input/materials/material_inputs.dart';
import '../../input/materials/material_tables.dart';
import '../model/building_model.dart';
import 'concrete_quantities.dart';
import 'material_takeoff.dart';
import 'mix_design.dart';
import 'quantity_board.dart';
import 'wall_quantities.dart';

/// What the project's material cards have to show: the numbers, or the reason
/// there are none.
class ProjectMaterials {
  const ProjectMaterials({
    required this.concreteVolumeM3,
    required this.walls,
    required this.takeoff,
    required this.missing,
  });

  /// The sheet's D17 volume, `(V_rc + V_pc) * (1 + 3 %)`, or null when the
  /// building has no concrete yet.
  final double? concreteVolumeM3;

  /// The wall, plaster and floor areas the takeoff multiplies.
  final WallQuantities? walls;

  /// Null when an input the arithmetic needs is missing.
  final MaterialTakeoff? takeoff;

  /// The inputs that are missing, in words, one per line. Empty when the
  /// takeoff ran.
  final List<String> missing;

  bool get computed => takeoff != null;
}

/// The concrete waste the sheet applies inside V_conc_w. `جداول Tables`!C82.
const double concreteWastePercent = concreteWastePercentFromSheet;

/// Builds the material bill for one building.
///
/// [inputs] is what the project holds; [board] is the bill of quantities it has
/// already computed. The concrete volume is the board's, so a screen showing
/// both cannot show two numbers.
ProjectMaterials projectMaterials({
  required BuildingModel model,
  required QuantityBoard board,
  required MaterialInputsRead inputs,
}) {
  final concrete = board.concreteM3 * (1 + concreteWastePercent / 100);
  final missing = <String>[...inputs.missing];

  if (model.floors < 1) missing.add('the building has no floors yet');
  if (model.planAreaM2 <= 0) missing.add('the plan has no area yet');
  if (concrete <= 0) {
    missing.add(
      'no concrete has been designed yet: the footings, the columns, the slabs '
      'and the beams are all unmeasured',
    );
  }

  final i = inputs.inputs;
  if (i == null || missing.isNotEmpty) {
    return ProjectMaterials(
      concreteVolumeM3: concrete > 0 ? concrete : null,
      walls: null,
      takeoff: null,
      missing: missing,
    );
  }

  final walls = WallInputs(
    perimeterM: 2 * (model.widthM + model.depthM),
    wallHeightM: i.wallHeightM,
    floors: model.floors,
    openingsPercent: i.openingsPercent,
    externalThicknessMm: i.externalThicknessMm,
    internalWallLengthPerM2: i.internalWallLengthPerM2,
    planAreaM2: model.planAreaM2,
    internalThicknessMm: i.internalThicknessMm,
    plasterThicknessMm: i.plasterThicknessMm,
    floorMortarThicknessMm: i.floorMortarThicknessMm,
    sandFillThicknessMm: i.sandFillThicknessMm,
    beamSoffitAreaM2: beamSoffitAreaM2(model),
    brickWastePercent: i.brickWastePercent,
  ).compute();

  final MixDesign mix;
  try {
    mix = MixDesign.compute(i.mix);
  } on ArgumentError catch (e) {
    return ProjectMaterials(
      concreteVolumeM3: concrete,
      walls: walls,
      takeoff: null,
      missing: <String>['the mix inputs cannot make a cubic metre: ${e.message}'],
    );
  }

  final takeoff = MaterialTakeoff.compute(
    MaterialTakeoffInputs(
      mix: mix,
      concreteVolumeM3: concrete,
      mortarVolumeM3: mortarVolumeM3(
        externalWallVolumeM3: walls.externalVolumeM3,
        internalWallVolumeM3: walls.internalVolumeM3,
        externalBrick: i.externalBrick,
        internalBrick: i.internalBrick,
        brickWastePercent: i.brickWastePercent,
      ),
      plasterVolumeM3: walls.plasterVolumeM3,
      floorMortarVolumeM3: walls.floorMortarM3,
      sandFillVolumeM3: walls.sandFillM3,
      externalWallVolumeM3: walls.externalVolumeM3,
      internalWallVolumeM3: walls.internalVolumeM3,
      masonryMortar: i.masonryMortar,
      plasterMortar: i.plasterMortar,
      externalBrick: i.externalBrick,
      internalBrick: i.internalBrick,
      brickWastePercent: i.brickWastePercent,
    ),
  );

  return ProjectMaterials(
    concreteVolumeM3: concrete,
    walls: walls,
    takeoff: takeoff,
    missing: const <String>[],
  );
}
