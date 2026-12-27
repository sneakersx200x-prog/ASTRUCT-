// The rib and the topping as checks, and what the steel class does to them.
//
// Both used to carry their verdict as booleans that nothing outside the engine
// read. These tests hold the rows to the verdict, and hold the class rule: an
// unstated class on a grade with no class of its own is a review, never a pass.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/input/tools/k_limits.dart';
import 'package:astruct/engine/results/check.dart';

RibSteel _rib({bool overStressed = false}) => RibSteel(
  momentPerRibKNm: 40,
  effectiveDepthMm: 170,
  asRequiredMm2: 600,
  asMinMm2: 500,
  governedByMinimum: false,
  overStressed: overStressed,
  basis: 'test rib',
);

ToppingSteel _topping() => ToppingSteel(
  momentKNmPerM: 3,
  asFlexureMm2PerM: 300,
  asMinMm2PerM: 300,
  governedByMinimum: true,
  distributionMeshMm2PerM: 85,
  basis: 'test topping',
  missing: '',
);

void main() {
  test('a sized rib with a stated class passes', () {
    final rows = ribbedSteelChecks(
      rib: _rib(),
      topping: _topping(),
      fy: 420,
      steelClass: SlabSteelClass.highStrength,
    );
    expect(rows.map((r) => r.verdict), everyElement(CheckVerdict.pass));
  });

  test('an overstressed rib fails', () {
    final rows = ribbedSteelChecks(
      rib: _rib(overStressed: true),
      topping: _topping(),
      fy: 420,
      steelClass: SlabSteelClass.highStrength,
    );
    expect(rows.first.verdict, CheckVerdict.fail);
  });

  test('an unstated class on a grade with no class is a review', () {
    expect(slabSteelClassAssumed(320), isTrue);
    final rows = ribbedSteelChecks(
      rib: _rib(),
      topping: _topping(),
      fy: 320,
      steelClass: null,
    );
    expect(rows.map((r) => r.verdict), everyElement(CheckVerdict.review));
    expect(rows.first.noteEn, contains('stand-in'));
  });

  test('an unstated class on a grade the code knows is not a review', () {
    expect(slabSteelClassAssumed(420), isFalse);
    final rows = ribbedSteelChecks(
      rib: _rib(),
      topping: _topping(),
      fy: 420,
      steelClass: null,
    );
    expect(rows.map((r) => r.verdict), everyElement(CheckVerdict.pass));
  });

  test('nothing to size is not computed, never a pass', () {
    final rows = ribbedSteelChecks(
      rib: null,
      topping: null,
      fy: 420,
      steelClass: null,
    );
    expect(rows.length, 2);
    expect(rows.map((r) => r.verdict), everyElement(CheckVerdict.notComputed));
  });
}
