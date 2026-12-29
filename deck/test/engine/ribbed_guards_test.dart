// The guards of the ribbed module, against the values that used to pass them.
//
// Every guard here was written `x <= 0`, and NaN answers false to that: a NaN
// input went into the arithmetic and came out as a row of NaNs instead of a
// refusal. The tests below are the four ways a value reaches the module that is
// not a number a section can be measured with - zero, negative, infinity and
// NaN - and one rib width that was divided by while the guard watched the pitch
// beside it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';

void main() {
  test('a NaN grade is refused by ribSteelFor, not carried into the steel', () {
    expect(
      ribSteelFor(
        momentKNmPerM: 20,
        ribSpacingM: 0.5,
        ribWidthMm: 120,
        depthMm: 300,
        coverMm: 25,
        barMm: 12,
        fcu: double.nan,
        fy: 420,
      ),
      isNull,
    );
  });

  test('a zero rib width is refused by the shear function, not divided by', () {
    // The pitch stays positive when the width is zero, which is how this got
    // past the guard: it was measuring the number beside the divisor.
    expect(
      ribbedShearFor(
        wuKnm2: 12,
        clearSpaceMm: 500,
        ribWidthMm: 0,
        spanM: 4,
        depthMm: 300,
        coverMm: 25,
        barMm: 12,
        fcu: 30,
        support: RibbedSupportState.continuous,
      ),
      isNull,
    );
  });

  test('a NaN dimension is a failed limit, not a panel that passes them all',
      () {
    const d = RibbedDimensions(
      kind: RibbedKind.ribbed,
      ribSpacingMm: double.nan,
      ribWidthMm: 120,
      toppingMm: 60,
      depthMm: 300,
    );
    expect(d.failures(), isNotEmpty);
    expect(d.failures().first.clause, contains('6-2-2-1'));
    expect(d.failures().first.required, contains('finite'));
  });

  test('a topping that cannot carry its moment says so, not "closer mesh"', () {
    final t = toppingSteelFor(
      clearBetweenRibsM: 0.38,
      toppingMm: 40,
      coverMm: 25,
      barMm: 12,
      wuKnm2: 40,
      fcu: 30,
      fy: 420,
      momentCase: SlabMomentCase.simplySupported,
    );
    expect(t, isNotNull);
    expect(t!.overStressed, isTrue);
  });

  test('a slab type that is not a finite number is not a slab type', () {
    expect(RibbedInputs.kindFor(null), isNull);
    expect(RibbedInputs.kindFor(0), isNull);
    expect(RibbedInputs.kindFor(1), RibbedKind.ribbed);
    expect(RibbedInputs.kindFor(2), RibbedKind.waffle);
    // The two the text field can produce through double.tryParse.
    expect(RibbedInputs.kindFor(double.nan), isNull);
    expect(RibbedInputs.kindFor(double.infinity), isNull);
  });
}
