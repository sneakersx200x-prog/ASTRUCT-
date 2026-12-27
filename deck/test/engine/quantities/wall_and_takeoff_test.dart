// The walls, the mortar and the bill, added up by hand.
//
// The wall case is his workbook's own, `الكميات BOQ` rows 52 to 68: perimeter
// 54 m (2 x (15 + 12)), wall height 2.6 m, 5 floors, openings 20 %,
// external 250 mm, 0.3 m of internal wall per m2 of floor over 180 m2 a floor,
// internal 120 mm, plaster 20 mm a face, floor mortar 30 mm, sand fill 60 mm,
// and his 432.2 m2 of beam soffit.
//
//   external area = 54 x 2.6 x 5 x 0.80        = 561.6 m2   (D53)
//   parapet       = 54 x 1.0                   = 54.0 m2    (D54)
//   external vol  = (561.6 + 54) x 0.250       = 153.9 m3   (D55)
//   internal area = 0.3 x 180 x 5 x 2.6 x 0.90 = 631.8 m2   (D56)
//   internal vol  = 631.8 x 0.120              = 75.816 m3  (D57)
//   tiles         = 180 x 5                    = 900 m2     (D66)
//   floor mortar  = 900 x 0.030 x 1.05         = 28.35 m3   (D67)
//   sand fill     = 900 x 0.060                = 54.0 m3    (D68)
//   plaster area  = (561.6+54) x 2 + 631.8 x 2 + 900 + 432.2 = 3,827 m2 (D64)
//   plaster vol   = 3827 x 0.020 x 1.05        = 80.4 m3    (D65, wet)
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/material_takeoff.dart';
import 'package:astruct/engine/design/quantities/mix_design.dart';
import 'package:astruct/engine/design/quantities/wall_quantities.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';

const MixInputs hisBlock = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 4.0,
  sandPercent: 38.0,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.65,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 1.5,
  k: 1.64,
  maxWaterCement: 0.55,
  admixturePercent: 0.0,
);

WallQuantities hisWalls() => const WallInputs(
  perimeterM: 54,
  wallHeightM: 2.6,
  floors: 5,
  openingsPercent: 20,
  externalThicknessMm: 250,
  internalWallLengthPerM2: 0.3,
  planAreaM2: 180,
  internalThicknessMm: 120,
  plasterThicknessMm: 20,
  floorMortarThicknessMm: 30,
  sandFillThicknessMm: 60,
  beamSoffitAreaM2: 432.2,
).compute();

void main() {
  final w = hisWalls();

  test('the wall rows come out of the geometry', () {
    expect(w.externalAreaM2, closeTo(561.6, 1e-9));
    expect(w.parapetAreaM2, closeTo(54.0, 1e-9));
    expect(w.externalVolumeM3, closeTo(153.9, 1e-9));
    expect(w.internalAreaM2, closeTo(631.8, 1e-9));
    expect(w.internalVolumeM3, closeTo(75.816, 1e-9));
    expect(w.tileAreaM2, closeTo(900, 1e-9));
    expect(w.floorMortarM3, closeTo(28.35, 1e-9));
    expect(w.sandFillM3, closeTo(54.0, 1e-9));
    expect(w.plasterAreaM2, closeTo(3827, 1e-9));
    // 3,827 x 0.020 x 1.05 = 80.367 m3; the sheet prints it as 80.4 wet.
    expect(w.plasterVolumeM3, closeTo(80.367, 1e-3));
  });

  test('the mortar in the brickwork is the wall less the bricks', () {
    // Red 25x12x6 is 1,800,000 of 2,366,000 of its module = 0.760778 brick;
    // hollow red 25x12x12 is 3,600,000 of 4,394,000 = 0.819299 brick.
    expect(BrickType.red25x12x6.solidFraction, closeTo(0.760778, 1e-6));
    expect(BrickType.hollowRed25x12x12.solidFraction, closeTo(0.819299, 1e-6));
    final v = mortarVolumeM3(
      externalWallVolumeM3: w.externalVolumeM3,
      internalWallVolumeM3: w.internalVolumeM3,
      externalBrick: BrickType.red25x12x6,
      internalBrick: BrickType.hollowRed25x12x12,
    );
    // (153.9 x 0.239222 + 75.816 x 0.180701) x 1.05 = 53.042 m3
    expect(v, closeTo(53.042, 0.001));
  });

  test('one cubic metre of concrete is one cubic metre of cement and sand', () {
    final mix = MixDesign.compute(hisBlock);
    final t = MaterialTakeoff.compute(
      MaterialTakeoffInputs(
        mix: mix,
        concreteVolumeM3: 1,
        mortarVolumeM3: 0,
        plasterVolumeM3: 0,
        floorMortarVolumeM3: 0,
        sandFillVolumeM3: 0,
        externalWallVolumeM3: 0,
        internalWallVolumeM3: 0,
        masonryMortar: MortarMix.oneToFour,
        plasterMortar: MortarMix.oneToThree,
        externalBrick: BrickType.red25x12x6,
        internalBrick: BrickType.hollowRed25x12x12,
      ),
    );
    // The mix's own rates, on one cubic metre: 417.094 kg = 0.417 t of cement,
    // 0.4139 m3 of sand, 0.7203 m3 of gravel, 195 kg = 0.195 m3 of water.
    expect(t.cementConcreteT, closeTo(0.417094, 1e-6));
    expect(t.cementTotalT, closeTo(0.417094, 1e-6));
    expect(t.cementBags, closeTo(8.3419, 1e-4));
    expect(t.sandConcreteM3, closeTo(0.413870, 1e-6));
    expect(t.sandTotalM3, closeTo(0.413870, 1e-6));
    expect(t.gravelM3, closeTo(0.720279, 1e-6));
    expect(t.waterM3, closeTo(0.195, 1e-9));
    expect(t.bricksTotal, closeTo(0, 1e-12), reason: 'no walls, no bricks');
  });

  test('the wall volumes and the bill add up to the sheet', () {
    final t = MaterialTakeoff.compute(
      MaterialTakeoffInputs(
        mix: MixDesign.compute(hisBlock),
        // The bill's own volume, D17. 362.75 rather than the printed 362.8: it
        // is the value that reproduces all four concrete lines at once.
        concreteVolumeM3: 362.75,
        mortarVolumeM3: mortarVolumeM3(
          externalWallVolumeM3: w.externalVolumeM3,
          internalWallVolumeM3: w.internalVolumeM3,
          externalBrick: BrickType.red25x12x6,
          internalBrick: BrickType.hollowRed25x12x12,
        ),
        plasterVolumeM3: w.plasterVolumeM3,
        floorMortarVolumeM3: w.floorMortarM3,
        sandFillVolumeM3: w.sandFillM3,
        externalWallVolumeM3: w.externalVolumeM3,
        internalWallVolumeM3: w.internalVolumeM3,
        masonryMortar: MortarMix.oneToFour,
        plasterMortar: MortarMix.oneToThree,
        externalBrick: BrickType.red25x12x6,
        internalBrick: BrickType.hollowRed25x12x12,
      ),
    );
    // cement: 362.75 x 0.417094 = 151.3 t, brickwork 53.04 x 0.356 = 18.9 t,
    // plaster 80.4 x 0.445 = 35.7 t, floor mortar 28.35 x 0.356 = 10.1 t.
    expect(t.cementConcreteT, closeTo(151.3, 0.1));
    expect(t.cementMasonryT, closeTo(18.9, 0.1));
    expect(t.cementPlasterT, closeTo(35.7, 0.1));
    expect(t.cementFloorT, closeTo(10.1, 0.1));
    expect(t.cementTotalT, closeTo(216.0, 0.1));
    expect(t.cementBags, closeTo(4320, 1));
    // sand: 150.1 concrete + 159.2 mortars + 54 fill.
    expect(t.sandTotalM3, closeTo(363.4, 0.1));
    expect(t.gravelM3, closeTo(261.3, 0.1));
    // bricks: 153.9 x 422.65 x 1.05 + 75.816 x 256.41 x 1.05.
    expect(t.bricksTotal, closeTo(86416, 1));
  });

  test('every total is the sum of the parts printed beside it', () {
    final t = MaterialTakeoff.compute(
      MaterialTakeoffInputs(
        mix: MixDesign.compute(hisBlock),
        concreteVolumeM3: 362.75,
        mortarVolumeM3: 53.09,
        plasterVolumeM3: 80.22,
        floorMortarVolumeM3: 28.37,
        sandFillVolumeM3: 54,
        externalWallVolumeM3: 153.9,
        internalWallVolumeM3: 75.816,
        masonryMortar: MortarMix.oneToFour,
        plasterMortar: MortarMix.oneToThree,
        externalBrick: BrickType.red25x12x6,
        internalBrick: BrickType.hollowRed25x12x12,
      ),
    );
    expect(
      t.cementConcreteT + t.cementMasonryT + t.cementPlasterT + t.cementFloorT,
      closeTo(t.cementTotalT, 1e-12),
    );
    expect(
      t.sandConcreteM3 + t.sandMortarsM3 + t.sandFillM3,
      closeTo(t.sandTotalM3, 1e-12),
    );
    expect(t.bricksExternal + t.bricksInternal, closeTo(t.bricksTotal, 1e-12));
    expect(t.cementBags * 0.05, closeTo(t.cementTotalT, 1e-9));
  });
}
