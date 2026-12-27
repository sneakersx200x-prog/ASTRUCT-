// Wind: the two formulas of ECP 201 chapter 7 that every wind number passes
// through, by hand, plus the sign question the surfaces are read with.
//
//   q      Eq (7-4) p.7-85:  q = 0.5e-3 * rho * V^2 * C_t * C_s, rho = 1.25
//   net    Eq (7-1)/(7-2) as the module reads them:  net = (C_e - C_i) k q
//
// With V = 30 m/s, C_t = C_s = 1:  q = 0.5e-3 * 1.25 * 900 = 0.5625 kN/m2.
//
// The signs are the reason this file exists. A surface carries a pressure when
// C_e - C_i is positive and a suction when it is negative, and a roof read both
// ways carries both. `netValues` keeps every combination with its sign;
// `governingNet` returns the single value with the largest magnitude, which is
// the suction whenever the suction is the larger of the two.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_engine.dart';

void main() {
  group('the velocity pressure, Eq (7-4)', () {
    test('30 m/s with C_t and C_s at 1 gives 0.5625 kN/m2', () {
      expect(
        basicPressure(vMps: 30, ct: 1, cs: 1),
        closeTo(0.5625, 1e-12),
      );
    });

    test('the pressure goes with the square of the speed', () {
      final q30 = basicPressure(vMps: 30, ct: 1, cs: 1);
      final q60 = basicPressure(vMps: 60, ct: 1, cs: 1);
      expect(q60 / q30, closeTo(4, 1e-12));
    });

    test('C_t and C_s multiply, they do not add', () {
      // 0.5625 * 1.2 * 0.9 = 0.6075
      expect(
        basicPressure(vMps: 30, ct: 1.2, cs: 0.9),
        closeTo(0.6075, 1e-12),
      );
    });

    test('the density the chapter prints is 1.25 kN/m3', () {
      expect(windAirDensity, 1.25);
    });
  });

  group('the net on a surface, (C_e - C_i) k q', () {
    const q = 0.5625, k = 1.0;

    test('C_e 0.8 over C_i 0.3 is a pressure of 0.28125 kN/m2', () {
      // (0.8 - 0.3) * 1.0 * 0.5625
      expect(netOnSurface(ce: 0.8, ci: 0.3, k: k, q: q),
          closeTo(0.28125, 1e-12));
    });

    test('C_e -0.7 over C_i 0.3 is a suction of -0.5625 kN/m2', () {
      // (-0.7 - 0.3) * 1.0 * 0.5625 = -0.5625
      expect(netOnSurface(ce: -0.7, ci: 0.3, k: k, q: q),
          closeTo(-0.5625, 1e-12));
    });

    test('a C_i of the other sign adds to the magnitude', () {
      // (-0.7 + 0.3) * 0.5625 = -0.225: the internal pressure pulls the other
      // way and the suction is the smaller for it.
      expect(netOnSurface(ce: -0.7, ci: -0.3, k: k, q: q),
          closeTo(-0.225, 1e-12));
    });

    test('k multiplies the whole net', () {
      expect(netOnSurface(ce: 0.8, ci: 0.3, k: 1.4, q: q),
          closeTo(0.5 * 1.4 * 0.5625, 1e-12));
    });
  });

  group('the governing net keeps the sign of the larger magnitude', () {
    SurfacePressure surface(List<double> nets) => SurfacePressure(
          surface: WindSurface.roof,
          ceValues: const [],
          ciValues: const [0.3],
          peValues: const [],
          piValues: const [],
          netValues: nets,
          note: '',
        );

    test('a suction larger than the pressure governs, and it stays negative',
        () {
      // A roof read as pressure (+0.3q) and as suction (-0.5q): the design
      // takes the suction, and the sign comes with it.
      final s = surface([0.3 * 0.5625, -0.5 * 0.5625]);
      expect(s.governingNet, closeTo(-0.28125, 1e-12));
      expect(s.governingDirection, contains('suction'));
    });

    test('a pressure larger than the suction governs, and it stays positive',
        () {
      final s = surface([1.1 * 0.5625, -0.4 * 0.5625]);
      expect(s.governingNet, closeTo(0.61875, 1e-12));
      expect(s.governingDirection, contains('pressure'));
    });

    test('both signs are kept in netValues: the list is not collapsed', () {
      // The surface is designed on one number, but the two are both there for
      // a consumer that has to check each sign - a fixing that lifts under
      // suction is not the same check as a plate that bends under pressure.
      final s = surface([0.3 * 0.5625, -0.5 * 0.5625]);
      expect(s.netValues.length, 2);
      expect(s.netValues.any((v) => v > 0), isTrue);
      expect(s.netValues.any((v) => v < 0), isTrue);
    });

    test('an all-pressure surface reports the larger of the two pressures', () {
      final s = surface([0.5 * 0.5625, 1.1 * 0.5625]);
      expect(s.governingNet, closeTo(0.61875, 1e-12));
    });
  });
}
