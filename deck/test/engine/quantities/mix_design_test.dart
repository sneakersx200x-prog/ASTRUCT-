// The mix, against the workbook's own block, added up by hand.
//
// `المدخلات Inputs` C27 = 30 MPa, C108 = 50-100 mm, C109 = 20 mm,
// C110 = 4.0 MPa, C111 = 38 %, C112 = 300 kg, C113 = 3.15, C114/C115 = 2.65,
// C116 = 1600, C117 = 1500, C118 = 1.5 %, C119 = 1.64, C120 = 0.55,
// C121 = 0 %.
//
// The arithmetic below is the sheet's row 28 written out:
//   fcm  = 30 + 1.64 x 4.0                      = 36.56 MPa
//   w/c  = 0.48 + (36.56 - 35)/5 x (0.44 - 0.48) = 0.46752, under the 0.55 ceiling
//   water = 195 kg/m3                           (50-100 mm at 20 mm aggregate)
//   cement = 195 / 0.46752                      = 417.094 kg/m3, over the 300 minimum
//   Va    = 1 - 417.094/3150 - 0.195 - 0.015    = 0.657589 m3
//   sand  = 0.657589 x 0.38 x 2650              = 662.19 kg/m3
//   gravel= 0.657589 x 0.62 x 2650              = 1080.42 kg/m3
//   density = 417.094 + 195 + 662.19 + 1080.42  = 2354.71 kg/m3
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/mix_design.dart';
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

void main() {
  final m = MixDesign.compute(hisBlock);

  test('the mean strength and the w/c come out of the two tables', () {
    expect(m.meanStrengthMpa, closeTo(36.56, 1e-9));
    expect(m.waterCementRatioFromStrength, closeTo(0.46752, 1e-9));
    expect(m.waterCementRatio, closeTo(0.46752, 1e-9));
  });

  test('a cubic metre holds the cement, sand and gravel by hand', () {
    expect(m.waterKgM3, closeTo(195, 1e-9));
    expect(m.cementKgM3, closeTo(417.094, 1e-3));
    expect(m.aggregateVolumeFraction, closeTo(0.657589, 1e-6));
    expect(m.sandKgM3, closeTo(662.19, 0.01));
    expect(m.gravelKgM3, closeTo(1080.42, 0.01));
    expect(m.densityKgM3, closeTo(2354.71, 0.01));
  });

  test('the bag count and the two loose volumes are the sheet\'s own', () {
    expect(m.bagsPerM3, closeTo(8.3419, 1e-4));
    expect(m.sandM3PerM3, closeTo(0.41387, 1e-5));
    expect(m.gravelM3PerM3, closeTo(0.72028, 1e-5));
    expect(m.admixtureKgM3, closeTo(0, 1e-12));
  });

  test('the durability ceiling and the cement minimum are the only clamps', () {
    // The strength table gives 0.46752, under his 0.55 ceiling, so the ceiling
    // does not bite and the mix says nothing.
    expect(m.notes, isEmpty);
    // A ceiling below the table's ratio does bite, and the cement then rises.
    final held = MixDesign.compute(hisBlock.copyWith(maxWaterCement: 0.40));
    expect(held.waterCementRatio, closeTo(0.40, 1e-12));
    expect(held.cementKgM3, closeTo(487.5, 1e-9)); // 195 / 0.40
    expect(held.notes, contains('w/c held to the durability ceiling'));
  });

  test('an aggregate size the water table does not carry is refused', () {
    expect(
      () => MixDesign.compute(hisBlock.copyWith(maxAggregateMm: 25)),
      throwsArgumentError,
    );
  });

  test('a block with a key missing is not a mix', () {
    final read = MixInputs.read(<String, dynamic>{
      'fcuMpa': 30,
      'slump': '50-100',
      'maxAggregateMm': 20,
    });
    expect(read.complete, isFalse);
    expect(read.inputs, isNull);
    expect(read.missing, contains('the sand percentage'));
    expect(read.missing.length, 12, reason: '15 keys, 3 of them present');
  });
}
