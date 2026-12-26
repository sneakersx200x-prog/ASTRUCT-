// 8-4-2-7 p.126, read on the page: the vertical DESIGN spectrum is the vertical
// ELASTIC one with R = 1.0, and water tanks take chapter ten instead.

import 'package:astruct/seismic_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('8-4-2-7, the vertical design spectrum', () {
    test('the factor is 1.0: the design value is the elastic one', () {
      expect(SeismicActions.verticalDesignFactor(waterTank: false), 1.0);
    });

    test('a water tank gets null, not a number from the wrong chapter', () {
      expect(SeismicActions.verticalDesignFactor(waterTank: true), isNull);
    });

    test('with R = 1.0 the design value equals the elastic base shear', () {
      // The number the screen shows is the elastic vertical base shear; at
      // R = 1.0 it is also the design value, which is why the clause prints the
      // factor instead of a second spectrum.
      final elastic = SeismicActions.verticalBaseShearKN(
        t: 0.20,
        avg: 0.45 * 0.15,
        gammaI: 1.0,
        etaV: StructuralMaterial.reinforcedConcrete.etaV,
        weightKN: 6000,
      );
      expect(elastic, isNotNull);
      final factor = SeismicActions.verticalDesignFactor(waterTank: false)!;
      expect(elastic! * factor, closeTo(elastic, 1e-12));
    });
  });
}
