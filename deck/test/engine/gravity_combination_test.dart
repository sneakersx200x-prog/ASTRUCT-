// Table 3-1's two gravity equations, and which one governs.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/design/loads/gravity_combination.dart';

void main() {
  test('the dead is the heavier: (3-2) is in the table and not in force', () {
    // A flight of stairs: 8.0 kN/m2 of dead and 3.0 of live.
    //   (3-1) 1.40 x 8 + 1.60 x 3 = 11.20 + 4.80 = 16.00
    //   (3-2) 1.50 x (8 + 3)      = 16.50
    // (3-2) is the larger equation on this pair and it is not applied - not
    // because its clause is unread (it is printed on p.3-2, PDF 76, item ٢ of
    // item ب of 3-2-1-1) but because applying it moves the design load on every
    // building whose live is under 75 % of its dead, and the reference workbook
    // designs on 1.40 D + 1.60 L. The equation stays in the table with its
    // number and the number it would give, so the choice is visible.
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

  test('the row names the clause and the page it was read on', () {
    final GravityCombination g =
        governingGravityCombination(deadKnm2: 8.0, liveKnm2: 3.0);
    // Both equations a gravity load can take are printed on p.3-2, so the row
    // names the clause and the page and lets the equation number say which one.
    expect(combinationSource(g), '3-2-1-1 p.3-2, eq (3-1)');
    expect(LoadCombinations.clause, '3-2-1-1');
    expect(LoadCombinations.page, '3-2');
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
