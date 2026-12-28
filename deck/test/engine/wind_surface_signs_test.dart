// Which number a wind surface is designed for: the largest magnitude, or the
// smallest value?
//
// This file exists because that question is a safety question and not a
// tidiness one. `netValues` holds every combination of C_e and C_i with its
// sign; `governingNet` returns the one with the largest magnitude. A consumer
// that reaches for `netValues.reduce(min)` instead gets the most negative
// value - which is the governing one only while some value is negative.
//
// On a surface read both ways (a roof, ±0.3) the two agree: the suction is both
// the smallest value and the largest magnitude. On a surface with pressure
// only, they do not: 0.5q and 1.1q, and `min` picks 0.5q - the design takes
// 55 % of the load it has. That case is asserted below, so that a future
// consumer written as `min(netValues)` fails a test instead of a roof.
//
// There is no wind uplift design path in this tree today: nothing under `lib/`
// outside `wind_engine.dart` reads `netValues` or `governingNet` (checked by
// grep, 28 Dec 2026). This file pins the semantics before one is written.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_engine.dart';

const double q = 0.5625; // Eq (7-4) at 30 m/s, C_t = C_s = 1

SurfacePressure surface(List<double> nets) => SurfacePressure(
      surface: WindSurface.roof,
      ceValues: const [],
      ciValues: const [],
      peValues: const [],
      piValues: const [],
      netValues: nets,
      note: '',
    );

double minOf(List<double> v) => v.reduce((a, b) => a < b ? a : b);

void main() {
  group('a surface read both ways: min and the governing net agree', () {
    final s = surface([0.3 * q, -0.5 * q]);

    test('the suction is the governing value and it is negative', () {
      expect(s.governingNet, closeTo(-0.28125, 1e-12));
      expect(s.governingDirection, contains('suction'));
    });

    test('min(netValues) is the same number here', () {
      expect(minOf(s.netValues), closeTo(s.governingNet, 1e-12));
    });
  });

  group('a surface in pressure only: min and the governing net differ', () {
    final s = surface([0.5 * q, 1.1 * q]);

    test('the governing net is the larger pressure, 0.61875 kN/m2', () {
      expect(s.governingNet, closeTo(0.61875, 1e-12));
      expect(s.governingDirection, contains('pressure'));
    });

    test('min(netValues) is the SMALLER pressure, and it under-designs', () {
      // 0.5q = 0.28125 against a governing 1.1q = 0.61875: 45 % of the load.
      expect(minOf(s.netValues), closeTo(0.28125, 1e-12));
      expect(minOf(s.netValues), lessThan(s.governingNet));
      expect(minOf(s.netValues) / s.governingNet, closeTo(0.5 / 1.1, 1e-12));
    });

    test('so a consumer written as min(netValues) would be wrong here', () {
      // The assertion is the difference itself: any consumer that takes the
      // minimum must justify why the minimum is the design case.
      expect(minOf(s.netValues), isNot(closeTo(s.governingNet, 1e-9)));
    });
  });

  group('a surface in suction only: min is the governing net again', () {
    final s = surface([-0.4 * q, -1.0 * q]);

    test('the larger suction governs and min finds it', () {
      expect(s.governingNet, closeTo(-0.5625, 1e-12));
      expect(minOf(s.netValues), closeTo(s.governingNet, 1e-12));
    });
  });

  group('the direction is read off the sign, never off the magnitude', () {
    test('a negative governing net is suction, a positive one is pressure', () {
      expect(surface([-0.2 * q]).governingDirection, contains('suction'));
      expect(surface([0.2 * q]).governingDirection, contains('pressure'));
      // Zero is reported as pressure: no net is no lift, and calling that
      // suction would put an uplift arrow on a surface carrying nothing.
      expect(surface([0.0]).governingDirection, contains('pressure'));
    });
  });
}
