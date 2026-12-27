// The wall, plaster and floor areas the bill multiplies, built from geometry the
// way `الكميات BOQ` rows 52 to 68 build them.
//
// Ported from the old app's `engineering_core` takeoff. Every line names the
// cell it ports. Two of the sheet's own habits are kept because they change the
// numbers: the internal wall area takes the openings at `wl_open/200` (half the
// rate the external walls use, the sheet's own choice), and the mortar and
// plaster volumes carry the brick waste of 5 %.
//
// This file measures areas and volumes from lengths and thicknesses. It holds
// no concrete and no steel: those come from the elements that were designed.
import '../../input/materials/material_tables.dart';

/// The areas and volumes the takeoff multiplies.
class WallQuantities {
  const WallQuantities({
    required this.perimeterM,
    required this.externalAreaM2,
    required this.parapetAreaM2,
    required this.externalVolumeM3,
    required this.internalAreaM2,
    required this.internalVolumeM3,
    required this.tileAreaM2,
    required this.floorMortarM3,
    required this.sandFillM3,
    required this.plasterAreaM2,
    required this.plasterVolumeM3,
  });

  final double perimeterM;
  final double externalAreaM2;
  final double parapetAreaM2;
  final double externalVolumeM3;
  final double internalAreaM2;
  final double internalVolumeM3;
  final double tileAreaM2;
  final double floorMortarM3;
  final double sandFillM3;
  final double plasterAreaM2;
  final double plasterVolumeM3;
}

/// The geometry and finish inputs the wall rows need.
class WallInputs {
  const WallInputs({
    required this.perimeterM,
    required this.wallHeightM,
    required this.floors,
    required this.openingsPercent,
    required this.externalThicknessMm,
    required this.internalWallLengthPerM2,
    required this.planAreaM2,
    required this.internalThicknessMm,
    required this.plasterThicknessMm,
    required this.floorMortarThicknessMm,
    required this.sandFillThicknessMm,
    this.parapetHeightM = 1.0,
    this.beamSoffitAreaM2 = 0,
    this.brickWastePercent = brickWastePercentFromSheet,
  });

  /// The building's perimeter, m. `الكميات BOQ`!D52.
  final double perimeterM;

  /// `المدخلات Inputs`!C82.
  final double wallHeightM;

  /// `المدخلات Inputs`!C22.
  final int floors;

  /// `المدخلات Inputs`!C83, per cent.
  final double openingsPercent;

  /// `المدخلات Inputs`!C80, mm.
  final double externalThicknessMm;

  /// `المدخلات Inputs`!C87, m of internal wall per m2 of floor.
  final double internalWallLengthPerM2;

  /// The built-up area of one floor, m2.
  final double planAreaM2;

  /// `المدخلات Inputs`!C86, mm.
  final double internalThicknessMm;

  /// `المدخلات Inputs`!C84, mm per face.
  final double plasterThicknessMm;

  /// `المدخلات Inputs`!C71, mm.
  final double floorMortarThicknessMm;

  /// `المدخلات Inputs`!C73, mm.
  final double sandFillThicknessMm;

  /// The sheet's parapet is one metre high on the perimeter. `الكميات BOQ`!D54.
  final double parapetHeightM;

  /// The beam soffits the sheet adds to the plaster area,
  /// `SUMPRODUCT(bm_act*2*(bm_tb-t_slab)/1000*bm_L)*n_floors`, m2.
  final double beamSoffitAreaM2;

  /// `جداول Tables`!C88, per cent.
  final double brickWastePercent;

  /// The sheet's own geometry, rows 52 to 68.
  ///
  /// Checks against his file: perimeter 54, external area 561.6, parapet 54,
  /// external volume 153.9, internal area 631.8, internal volume 75.816,
  /// plaster area 3,827, plaster 80.4 wet, floor mortar 28.35, sand fill 54.
  WallQuantities compute() {
    if (perimeterM <= 0 || wallHeightM <= 0 || floors <= 0) {
      throw ArgumentError('perimeter, wall height and floors must be positive');
    }
    final waste = 1 + brickWastePercent / 100;
    final externalArea =
        perimeterM * wallHeightM * floors * (1 - openingsPercent / 100);
    final parapetArea = perimeterM * parapetHeightM;
    final externalVolume =
        (externalArea + parapetArea) * externalThicknessMm / 1000;
    // The sheet halves the openings for the internal walls: wl_open/200.
    final internalArea =
        internalWallLengthPerM2 *
        planAreaM2 *
        floors *
        wallHeightM *
        (1 - openingsPercent / 200);
    final internalVolume = internalArea * internalThicknessMm / 1000;
    final tileArea = planAreaM2 * floors;
    final plasterArea =
        (externalArea + parapetArea) * 2 +
        internalArea * 2 +
        tileArea +
        beamSoffitAreaM2;
    return WallQuantities(
      perimeterM: perimeterM,
      externalAreaM2: externalArea,
      parapetAreaM2: parapetArea,
      externalVolumeM3: externalVolume,
      internalAreaM2: internalArea,
      internalVolumeM3: internalVolume,
      tileAreaM2: tileArea,
      floorMortarM3: tileArea * floorMortarThicknessMm / 1000 * waste,
      sandFillM3: tileArea * sandFillThicknessMm / 1000,
      plasterAreaM2: plasterArea,
      plasterVolumeM3: plasterArea * plasterThicknessMm / 1000 * waste,
    );
  }
}

/// Mortar inside the brickwork: the wall volume less the bricks' own solid
/// volume, with the sheet's brick waste on top. `الكميات BOQ`!D63.
double mortarVolumeM3({
  required double externalWallVolumeM3,
  required double internalWallVolumeM3,
  required BrickType externalBrick,
  required BrickType internalBrick,
  double brickWastePercent = brickWastePercentFromSheet,
}) =>
    (externalWallVolumeM3 * (1 - externalBrick.solidFraction) +
        internalWallVolumeM3 * (1 - internalBrick.solidFraction)) *
    (1 + brickWastePercent / 100);
