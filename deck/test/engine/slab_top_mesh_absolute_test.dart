// The slab's top mesh against بند ٩ of 6-2-1-2-3, by hand.
//
// `slab_top_mesh.dart` had no test on `deck-main` at `30c6355`. The clause is one
// sentence with two floors in it:
//
//   «يجب وضع شبكة علوية في البلاطات ذات سمك أكبر من ١٦٠ مم لا تقل عن ٢٠٪ من
//    التسليح الرئيسي في كل اتجاه وبحد أدنى ٥ أسياخ ٨ مم/م.»
//   printed p.6-7 (PDF 198), read at 400 dpi
//
// so the mesh is the greater of a fifth of the main steel and five 8 mm bars a
// metre, and nothing at all at or under 160 mm. Five phi 8 a metre is
// 5 x pi x 64 / 4 = 251.3274123 mm2/m, and that number is the floor every slab
// over 160 mm is held to.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_top_mesh.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-9,
}) {
  final delta = actual - expected;
  final pct = expected == 0 ? double.infinity : delta / expected * 100;
  expect(
    actual,
    closeTo(expected, tolerance),
    reason:
        '$what\n'
        '  source    : $source\n'
        '  old value : $expected\n'
        '  new value : $actual\n'
        '  difference: $delta (${pct.toStringAsFixed(3)}%)',
  );
}

void main() {
  test('the floor is five 8 mm bars a metre', () {
    _pin(
      'the floor',
      'بند ٩ ص.6-7: 5 x pi x 8^2 / 4',
      251.32741228718345,
      kSlabTopMeshFloorMm2PerM,
    );
    _pin(
      'the share',
      'بند ٩: 20% of the main steel',
      0.2,
      kSlabTopMeshFraction,
    );
    _pin(
      'the thickness the clause reaches above',
      'بند ٩: «سمك أكبر من ١٦٠ مم»',
      160,
      kSlabTopMeshThicknessMm,
    );
  });

  test('the clause reaches a slab over 160 mm and not one at it', () {
    expect(slabTopMeshApplies(160), isFalse, reason: '160 is not «أكبر من»');
    expect(slabTopMeshApplies(160.5), isTrue);
    expect(slabTopMeshApplies(200), isTrue);

    final thin = slabTopMeshRequirement(thicknessMm: 160, mainMm2PerM: 900);
    expect(thin.applies, isFalse);
    _pin(
      'the requirement at 160 mm',
      'the clause does not reach the slab, so the number is zero',
      0,
      thin.requiredMm2PerM,
    );
  });

  test('the floor governs on ordinary steel, and the share on heavy steel', () {
    // Main steel 900 mm2/m: a fifth is 180, under the 251.33 floor.
    final floor = slabTopMeshRequirement(thicknessMm: 200, mainMm2PerM: 900);
    _pin(
      'the requirement at A_s = 900',
      'max(0.20 x 900, 251.3274123) = the floor',
      251.32741228718345,
      floor.requiredMm2PerM,
    );
    expect(floor.floorMm2PerM, closeTo(251.32741228718345, 1e-9));
    expect(floor.fractionMm2PerM, closeTo(180, 1e-9));
    expect(floor.fractionGoverns, isFalse);

    // Main steel 2000 mm2/m: a fifth is 400, over the floor.
    final share = slabTopMeshRequirement(thicknessMm: 200, mainMm2PerM: 2000);
    _pin(
      'the requirement at A_s = 2000',
      'max(0.20 x 2000, 251.3274123) = the share',
      400,
      share.requiredMm2PerM,
    );
    expect(share.fractionGoverns, isTrue);
  });

  test('the share is a fifth of the main steel, exactly', () {
    for (final as in [800.0, 1256.637, 2513.274]) {
      final r = slabTopMeshRequirement(thicknessMm: 250, mainMm2PerM: as);
      _pin(
        'the share at A_s = $as',
        'بند ٩: 20% of the main steel in that direction',
        0.2 * as,
        r.fractionMm2PerM,
      );
    }
  });
}
