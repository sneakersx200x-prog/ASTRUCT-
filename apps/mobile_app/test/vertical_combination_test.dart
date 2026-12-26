// 8-7-3-5-2 item 2 p.145, read on the page: the three components combined as
//   E_Fx + 0.30 E_Fy + 0.30 E_Fz
//   0.30 E_Fx + E_Fy + 0.30 E_Fz
//   0.30 E_Fx + 0.30 E_Fy + E_Fz
// and each component takes the sign of the larger effect.

import 'package:astruct/seismic_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the three-component combination, 8-7-3-5-2 item 2', () {
    test('with both horizontals equal, case أ governs and is 1.30 F + 0.30 Fz', () {
      // Fx = Fy = 100, Fz = 40:
      // أ: 100 + 30 + 12 = 142 · ب: 30 + 100 + 12 = 142 · ج: 30 + 30 + 40 = 100.
      final c = SeismicActions.combineWithVertical(
        xKN: 100,
        yKN: 100,
        zKN: 40,
        verticalApplies: true,
      );
      expect(c.caseX, closeTo(142, 1e-9));
      expect(c.caseY, closeTo(142, 1e-9));
      expect(c.caseZ, closeTo(100, 1e-9));
      expect(c.combined, closeTo(142, 1e-9));
      expect(c.governs, contains('E_Fx + 0.30 E_Fy'));
      expect(c.verticalApplies, isTrue);
    });

    test('a large vertical component makes case ج govern', () {
      // Fx = Fy = 100, Fz = 200:
      // أ: 100 + 30 + 60 = 190 · ج: 30 + 30 + 200 = 260.
      final c = SeismicActions.combineWithVertical(
        xKN: 100,
        yKN: 100,
        zKN: 200,
        verticalApplies: true,
      );
      expect(c.combined, closeTo(260, 1e-9));
      expect(c.governs, contains('E_Fz'));
    });

    test('where item 1 does not apply, the two horizontal cases stand alone', () {
      // The vertical component is not applied, so the clause's item 2 is not
      // reached: the pair of horizontal combinations governs.
      final c = SeismicActions.combineWithVertical(
        xKN: 100,
        yKN: 40,
        zKN: 999,
        verticalApplies: false,
      );
      expect(c.verticalApplies, isFalse);
      expect(c.caseZ, 0);
      // max(100 + 12, 30 + 40) = 112.
      expect(c.combined, closeTo(112, 1e-9));
    });

    test('an asymmetric pair is carried per case, not averaged', () {
      // Fx = 120, Fy = 60, Fz = 30:
      // أ: 120 + 18 + 9 = 147 · ب: 36 + 60 + 9 = 105 · ج: 36 + 18 + 30 = 84.
      final c = SeismicActions.combineWithVertical(
        xKN: 120,
        yKN: 60,
        zKN: 30,
        verticalApplies: true,
      );
      expect(c.caseX, closeTo(147, 1e-9));
      expect(c.caseY, closeTo(105, 1e-9));
      expect(c.caseZ, closeTo(84, 1e-9));
      expect(c.combined, closeTo(147, 1e-9));
    });
  });
}
