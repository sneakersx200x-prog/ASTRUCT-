// 6-7-3-2, against hand arithmetic from ص.6-74.
//
// K_r = E_c I_b / (E_soil b^3). With E_c 30e9, I_b 0.05, E_soil 20e6 and
// b 3 m: 30e9 * 0.05 = 1.5e9; 20e6 * 27 = 5.4e8; K_r = 2.7778.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/combined_footing_rigidity.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  group('the relative stiffness, Eq [6-60a]', () {
    test('the arithmetic of the page\'s symbols', () {
      expect(
        relativeStiffness(
          ecNPerM2: 30e9,
          ibM4: 0.05,
          esoilNPerM2: 20e6,
          bM: 3,
        ),
        closeTo(1.5e9 / 5.4e8, 1e-9),
      );
    });

    test('a wider strip lowers it by the cube of the width', () {
      final narrow = relativeStiffness(
        ecNPerM2: 30e9,
        ibM4: 0.05,
        esoilNPerM2: 20e6,
        bM: 3,
      );
      final wide = relativeStiffness(
        ecNPerM2: 30e9,
        ibM4: 0.05,
        esoilNPerM2: 20e6,
        bM: 6,
      );
      expect(narrow / wide, closeTo(8.0, 1e-9));
    });

    test('a zero soil modulus is not a number, not a pass', () {
      expect(
        relativeStiffness(
          ecNPerM2: 30e9,
          ibM4: 0.05,
          esoilNPerM2: 0,
          bM: 3,
        ).isNaN,
        isTrue,
      );
    });
  });

  group('beta and the spacing limit, Eq [6-60b]', () {
    test('beta is the fourth root of K_r b / (4 E_c I)', () {
      final beta = stiffnessBeta(kr: 0.075, bM: 10, ecITimesIM: 1.5e9);
      expect(beta, closeTo(pow4(0.075 * 10 / (4 * 1.5e9)), 1e-12));
    });

    test('the E_c I cancels out of beta, which is the soil and the width alone', () {
      // beta = (K_r b/(4 E_c I))^(1/4) with K_r = E_c I/(E_soil b^3)
      //      = (1/(4 E_soil b^2))^(1/4)
      const eSoil = 20e6;
      const b = 3.0;
      final fromFormula = stiffnessBeta(
        kr: relativeStiffness(
          ecNPerM2: 30e9,
          ibM4: 0.05,
          esoilNPerM2: eSoil,
          bM: b,
        ),
        bM: b,
        ecITimesIM: 30e9 * 0.05,
      );
      expect(fromFormula, closeTo(pow4(1 / (4 * eSoil * b * b)), 1e-12));
      // and a second E_c I gives the same beta
      final second = stiffnessBeta(
        kr: relativeStiffness(
          ecNPerM2: 7e9,
          ibM4: 0.02,
          esoilNPerM2: eSoil,
          bM: b,
        ),
        bM: b,
        ecITimesIM: 7e9 * 0.02,
      );
      expect(second, closeTo(fromFormula, 1e-12));
    });

    test('the limit is 1.75 over beta', () {
      expect(rigidSpacingLimit(0.05), closeTo(35.0, 1e-9));
    });
  });

  group('the two conditions of 6-7-3-2', () {
    test('K_r at or above 0.50 is rigid on its own', () {
      expect(isRigid(kr: 0.50, spacingM: 100, beta: 1), isTrue);
      expect(isRigid(kr: 0.51, spacingM: 100, beta: 1), isTrue);
    });

    test('below 0.50, a spacing under 1.75/beta is rigid', () {
      // beta 0.05 gives a 35 m limit; 6.69 m is inside it
      expect(isRigid(kr: 0.10, spacingM: 6.69, beta: 0.05), isTrue);
    });

    test('below 0.50 and outside the spacing, it is not rigid', () {
      // beta 1 gives a 1.75 m limit; 6.69 m is outside it
      expect(isRigid(kr: 0.10, spacingM: 6.69, beta: 1.0), isFalse);
    });
  });

  group('the three rows', () {
    List<Check> rows({
      required double ec,
      required double ib,
      required double esoil,
      required double b,
      required double spacing,
    }) => combinedFootingRigidityChecks(
      ecNPerM2: ec,
      ibM4: ib,
      esoilNPerM2: esoil,
      bM: b,
      spacingM: spacing,
    );

    test('a stiff footing is rigid and says so', () {
      final r = rows(ec: 30e9, ib: 0.05, esoil: 20e6, b: 3, spacing: 6.69);
      expect(r.length, 3);
      expect(r[0].verdict, CheckVerdict.pass);
      expect(r[0].source.page, '6-74');
      // The classification row says which model the clause puts the footing
      // in; the comparison is r[0] and r[1] above it. It carries no limit, so
      // it is a review and not a second pass over the same question.
      expect(r[2].verdict, CheckVerdict.review);
      expect(r[2].noteEn, contains('rigid'));
    });

    test('a footing that fails both conditions is sent to a stiffness model', () {
      // beta = (K_r b/(4 E_c I))^(1/4) and K_r = E_c I/(E_soil b^3), so the
      // E_c I cancels: beta = (1/(4 E_soil b^2))^(1/4). With E_soil 5 MN/m2 and
      // b 3 m that is (1/180)^(1/4) = 0.273, a spacing limit of 6.41 m, and the
      // 6.69 m spacing is outside it. K_r is 1/(5*27) = 0.0074, far under 0.50.
      final r = rows(ec: 1e3, ib: 0.001, esoil: 5, b: 3, spacing: 6.69);
      expect(r[0].verdict, CheckVerdict.fail);
      expect(r[1].verdict, CheckVerdict.fail);
      expect(r[2].verdict, CheckVerdict.review);
      expect(r[2].noteEn, contains('flexible'));
    });

    test('the verdict row is qualitative and carries no ratio', () {
      final r = rows(ec: 30e9, ib: 0.05, esoil: 20e6, b: 3, spacing: 6.69);
      expect(r[2].ratio, isNull);
      expect(r[2].value, isNull);
    });
  });
}

double pow4(double v) {
  final r = v <= 0 ? 0.0 : _nthRoot(v, 4);
  return r;
}

double _nthRoot(double v, int n) {
  var x = v;
  for (var i = 0; i < 200; i++) {
    x = x - (x * (1 - v / _pow(x, n)) / n);
  }
  return x;
}

double _pow(double x, int n) {
  var r = 1.0;
  for (var i = 0; i < n; i++) {
    r *= x;
  }
  return r;
}
