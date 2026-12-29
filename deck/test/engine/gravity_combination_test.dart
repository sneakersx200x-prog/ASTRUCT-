// Table 3-1's two gravity equations, and which one governs.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/gravity_combination.dart';

void main() {
  test('the dead is the heavier: (3-2) governs', () {
    // A flight of stairs: 8.0 kN/m2 of dead and 3.0 of live.
    //   (3-1) 1.40 x 8 + 1.60 x 3 = 11.20 + 4.80 = 16.00
    //   (3-2) 1.50 x (8 + 3)      = 16.50
    final GravityCombination g =
        governingGravityCombination(deadKnm2: 8.0, liveKnm2: 3.0);
    expect(g.id, '3-2');
    expect(g.equation, '1.50 (D + L)');
    expect(g.knm2, closeTo(16.5, 1e-9));
    // The equation the stair engine used to write by hand gives the smaller
    // number on the same loads, which is why this is not a cosmetic change.
    expect(1.4 * 8.0 + 1.6 * 3.0, closeTo(16.0, 1e-9));
    expect(g.knm2, greaterThan(16.0));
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
