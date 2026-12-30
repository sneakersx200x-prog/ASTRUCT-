// Table 3-1's two gravity equations, and which one governs.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/design/loads/gravity_combination.dart';

void main() {
  test('the dead is the heavier: (3-2) is in the table and not in force', () {
    // A flight of stairs: 8.0 kN/m2 of dead and 3.0 of live.
    //   (3-1) 1.40 x 8 + 1.60 x 3 = 11.20 + 4.80 = 16.00
    //   (3-2) 1.50 x (8 + 3)      = 16.50
    // (3-2) is the larger equation on this pair and it is not applied: its
    // citation named a page of the printed code that holds table 2-1-20,
    // durability, and 1.50 (D + L) while L <= 0.75 D is BS 8110's combination.
    // The equation stays in the table with its number; the design stays on
    // (3-1) until somebody reads where the clause is written.
    final GravityCombination g =
        governingGravityCombination(deadKnm2: 8.0, liveKnm2: 3.0);
    expect(g.id, '3-1');
    expect(g.equation, '1.40 D + 1.60 L');
    expect(g.knm2, closeTo(16.0, 1e-9));
    final DesignCombination c32 = LoadCombinations.ultimate(alpha: null)
        .firstWhere((c) => c.id == '3-2');
    expect(c32.inForce, isFalse);
    // What it would be if it were applied, so the number is not hidden either.
    expect(1.5 * (8.0 + 3.0), closeTo(16.5, 1e-9));
  });

  test('the live is the heavier: (3-1) governs', () {
    // A storage floor: 4.0 kN/m2 of dead and 8.0 of live.
    //   (3-1) 1.40 x 4 + 1.60 x 8 = 5.60 + 12.80 = 18.40
    //   (3-2) 1.50 x (4 + 8)      = 18.00
    final GravityCombination g =
        governingGravityCombination(deadKnm2: 4.0, liveKnm2: 8.0);
    expect(g.id, '3-1');
    expect(g.equation, '1.40 D + 1.60 L');
    expect(g.knm2, closeTo(18.4, 1e-9));
    expect(g.knm2, greaterThan(1.5 * (4.0 + 8.0)));
  });
}
