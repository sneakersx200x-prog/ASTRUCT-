// The bill's material lines: what a cubic metre of concrete and of brickwork
// turns into, in cement, sand, gravel, water and bricks.
//
// Ported cell for cell from `الكميات BOQ` rows 72 to 86 of
// `b501t1d4c_gk-fix.xlsx`, read on 2026-12-25, through the old app's
// `engineering_core` takeoff. The volume cells this takes as input are the
// sheet's own: D17 (V_conc_w, concrete including waste), D64 (V_mort),
// D66 (V_plast), D68 (V_tmort), D69 (V_sfill), D56 (V_wext) and D58 (V_wint).
//
// This file does not measure anything. It multiplies a volume by a rate, and
// the one volume it is given is the bill's own concrete total - so a second
// concrete figure anywhere would be a second cement bill.
import '../../input/materials/material_tables.dart';
import 'mix_design.dart';

/// The volumes and choices the takeoff needs, each named after the sheet cell
/// it comes from.
class MaterialTakeoffInputs {
  const MaterialTakeoffInputs({
    required this.mix,
    required this.concreteVolumeM3,
    required this.mortarVolumeM3,
    required this.plasterVolumeM3,
    required this.floorMortarVolumeM3,
    required this.sandFillVolumeM3,
    required this.externalWallVolumeM3,
    required this.internalWallVolumeM3,
    required this.masonryMortar,
    required this.plasterMortar,
    required this.externalBrick,
    required this.internalBrick,
    this.brickWastePercent = brickWastePercentFromSheet,
    this.bagKg = cementBagKg,
  });

  /// The mix whose cement, sand, gravel and water rates multiply the concrete.
  final MixDesign mix;

  /// `الكميات BOQ`!D17, V_conc_w: concrete including its own waste.
  final double concreteVolumeM3;

  /// `الكميات BOQ`!D64, V_mort: mortar inside the brickwork.
  final double mortarVolumeM3;

  /// `الكميات BOQ`!D66, V_plast: plaster, wet.
  final double plasterVolumeM3;

  /// `الكميات BOQ`!D68, V_tmort: bedding mortar under the floor tiles.
  final double floorMortarVolumeM3;

  /// `الكميات BOQ`!D69, V_sfill: sand under the floor slabs.
  final double sandFillVolumeM3;

  /// `الكميات BOQ`!D56, V_wext: external walls including the parapet.
  final double externalWallVolumeM3;

  /// `الكميات BOQ`!D58, V_wint: internal walls.
  final double internalWallVolumeM3;

  /// `المدخلات Inputs`!C122.
  final MortarMix masonryMortar;

  /// `المدخلات Inputs`!C123.
  final MortarMix plasterMortar;

  /// `المدخلات Inputs`!C81.
  final BrickType externalBrick;

  /// `المدخلات Inputs`!C85.
  final BrickType internalBrick;

  /// `جداول Tables`!C88 = 5 %.
  final double brickWastePercent;

  /// `جداول Tables`!C105 = 50 kg.
  final double bagKg;
}

/// The bill's material lines, in the sheet's own units.
class MaterialTakeoff {
  const MaterialTakeoff({
    required this.cementConcreteT,
    required this.cementMasonryT,
    required this.cementPlasterT,
    required this.cementFloorT,
    required this.cementTotalT,
    required this.cementBags,
    required this.sandConcreteM3,
    required this.sandMortarsM3,
    required this.sandFillM3,
    required this.sandTotalM3,
    required this.gravelM3,
    required this.waterM3,
    required this.admixtureKg,
    required this.bricksExternal,
    required this.bricksInternal,
    required this.bricksTotal,
    required this.wastePercentByMaterial,
  });

  /// D72, tonnes.
  final double cementConcreteT;

  /// D73, tonnes.
  final double cementMasonryT;

  /// D74, tonnes.
  final double cementPlasterT;

  /// D75, tonnes.
  final double cementFloorT;

  /// D76, tonnes.
  final double cementTotalT;

  /// D77, bags of [MixInputs]'s bag mass.
  final double cementBags;

  /// D78, m3.
  final double sandConcreteM3;

  /// D79, m3.
  final double sandMortarsM3;

  /// D80, m3.
  final double sandFillM3;

  /// D81, m3.
  final double sandTotalM3;

  /// D82, m3.
  final double gravelM3;

  /// D83, m3.
  final double waterM3;

  /// D84, kg.
  final double admixtureKg;

  /// D59, pieces.
  final double bricksExternal;

  /// D60, pieces.
  final double bricksInternal;

  /// D61 and D86, pieces.
  final double bricksTotal;

  /// The allowance already inside each figure, so the screen can say what it is.
  final Map<String, double> wastePercentByMaterial;

  static MaterialTakeoff compute(MaterialTakeoffInputs i) {
    final mix = i.mix;

    final cementConcrete = i.concreteVolumeM3 * mix.cementKgM3 / 1000;
    final cementMasonry = i.mortarVolumeM3 * i.masonryMortar.cementKgM3 / 1000;
    final cementPlaster = i.plasterVolumeM3 * i.plasterMortar.cementKgM3 / 1000;
    final cementFloor =
        i.floorMortarVolumeM3 * i.masonryMortar.cementKgM3 / 1000;
    final cementTotal =
        cementConcrete + cementMasonry + cementPlaster + cementFloor;

    final sandConcrete = i.concreteVolumeM3 * mix.sandM3PerM3;
    final sandMortars =
        i.mortarVolumeM3 * i.masonryMortar.sandM3PerM3 +
        i.plasterVolumeM3 * i.plasterMortar.sandM3PerM3 +
        i.floorMortarVolumeM3 * i.masonryMortar.sandM3PerM3;
    final sandTotal = sandConcrete + sandMortars + i.sandFillVolumeM3;

    final brickFactor = 1 + i.brickWastePercent / 100;
    final bricksExternal =
        i.externalWallVolumeM3 * i.externalBrick.bricksPerM3 * brickFactor;
    final bricksInternal =
        i.internalWallVolumeM3 * i.internalBrick.bricksPerM3 * brickFactor;

    return MaterialTakeoff(
      cementConcreteT: cementConcrete,
      cementMasonryT: cementMasonry,
      cementPlasterT: cementPlaster,
      cementFloorT: cementFloor,
      cementTotalT: cementTotal,
      cementBags: cementTotal * 1000 / i.bagKg,
      sandConcreteM3: sandConcrete,
      sandMortarsM3: sandMortars,
      sandFillM3: i.sandFillVolumeM3,
      sandTotalM3: sandTotal,
      gravelM3: i.concreteVolumeM3 * mix.gravelM3PerM3,
      waterM3: i.concreteVolumeM3 * mix.waterKgM3 / 1000,
      admixtureKg: i.concreteVolumeM3 * mix.admixtureKgM3,
      bricksExternal: bricksExternal,
      bricksInternal: bricksInternal,
      bricksTotal: bricksExternal + bricksInternal,
      wastePercentByMaterial: {
        'bricks': i.brickWastePercent,
        'concrete': concreteWastePercentFromSheet,
      },
    );
  }
}
