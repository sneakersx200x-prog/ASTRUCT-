// The engine's own rigidity numbers, in the unit the clause is written in.
//
// 6-7-3-2 (ص.6-74) is in N and m: K_r = E_c I_b/(E_soil b^3) [6-60a] and
// beta = (K_r b/(4 E_c I))^(1/4) [6-60b]. The input carries both moduli in
// kN/m2, so both are converted before they meet in one fraction. Until
// 2027-01-02 only E_c was: K_r came out 1000 times too large (6.42667 where the
// clause's ratio is 0.00642667), beta 5.6234 times too large, and the spacing
// limit 41.62 m where the clause gives 234.06 m. The design still said "rigid",
// but on a ratio that was a unit error and a limit that was not the clause's.
//
// combined_footing_rigidity_test.dart already pinned 0.00747 and 234.3 m for
// these inputs - computed from the module, never compared to what the engine
// produced. That is why the gap lived. This file compares the engine.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/design/foundation/combined_footing_rigidity.dart';
import 'package:astruct/engine/input/project/combined_footing_input.dart';

void main() {
  // The same inputs combined_footing_rigidity_test.dart uses: E_c 24100 kN/m2,
  // E_soil 20 MN/m2, a 0.80 m strip 2 m wide (the input's own defaults for
  // thickness and width), columns 5 m apart.
  const CombinedFootingInput input = CombinedFootingInput(
    dead1Kn: 400,
    dead2Kn: 900,
    qAllKnm2: 200,
    fcu: 30,
    fy: 400,
    eSoilKnm2: 20000,
  );

  test('both moduli are in N/m2 before they meet in K_r', () {
    final CombinedFootingDesign? design = CombinedFootingDesign.tryFrom(input);
    expect(design, isNotNull);
    final CombinedFootingDesign d = design!;

    expect(d.relativeStiffnessKr, closeTo(0.0064267, 1e-6));
    expect(d.betaPerM, closeTo(0.0074767, 1e-6));
    expect(d.spanLimitMm, closeTo(234059, 20));

    // The relationship that keeps the two honest: the engine's K_r is the
    // module's K_r with both moduli in N/m2. A forgotten conversion is a factor
    // of 1000, and this line fails on it.
    expect(
      d.relativeStiffnessKr,
      closeTo(
        relativeStiffness(
          ecNPerM2: 24100 * 1000,
          ibM4: 0.8 * 0.8 * 0.8 / 12,
          esoilNPerM2: 20000 * 1000,
          bM: 2,
        ),
        1e-12,
      ),
    );
  });

  test('the ratio is under its floor, so the spacing is what makes it rigid', () {
    final CombinedFootingDesign d = CombinedFootingDesign.tryFrom(input)!;

    // 0.0064 against a floor of 0.50. The first condition of 6-7-3-2 does not
    // carry this footing, and a report that said it did would be naming a
    // reason that does not hold.
    expect(d.relativeStiffnessKr, lessThan(kRigidStiffnessFloor));

    // The 5 m spacing is far under the 234 m limit, so the second condition is
    // what makes it rigid - and the design says so.
    expect(d.adjacentSpacingMm, lessThan(d.spanLimitMm));
    expect(d.rigid, isTrue);
  });
}
