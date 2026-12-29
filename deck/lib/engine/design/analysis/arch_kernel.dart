// The parabolic arch: a three-hinged arch solved by statics, a two-hinged arch
// by the force method, both integrated over the true arc length.
//
// Why this is not the frame kernel with a polygon: the reference asks for H to
// 1e-9, and a forty-element polygon gives 77.1482 where the integral gives
// 77.1053. The polygon converges to the integral; it never reaches it. So the
// arch gets its own module, and the polygon stays what it is in the reference -
// an independent check, not the answer.
//
// The integrals are 8-point Gauss-Legendre on 2000 panels, the same quadrature
// the twin uses. Doubling the panels moves the result by less than 1e-12 m.

import 'dart:math' as math;

import './stiffness_kernel.dart';

/// The eight Gauss-Legendre abscissae and weights on [-1, 1].
const List<double> _gx = <double>[
  -0.9602898564975363,
  -0.7966664774136267,
  -0.5255324099163290,
  -0.1834346424956498,
  0.1834346424956498,
  0.5255324099163290,
  0.7966664774136267,
  0.9602898564975363,
];
const List<double> _gw = <double>[
  0.1012285362903763,
  0.2223810344533745,
  0.3137066458778873,
  0.3626837833783620,
  0.3626837833783620,
  0.3137066458778873,
  0.2223810344533745,
  0.1012285362903763,
];

/// 8-point Gauss-Legendre on [a, b], split into n equal panels.
double gauss(double Function(double) f, double a, double b, {int n = 2000}) {
  double total = 0;
  final double step = (b - a) / n;
  for (int i = 0; i < n; i++) {
    final double a0 = a + i * step;
    for (int g = 0; g < 8; g++) {
      total += f(a0 + step * (_gx[g] + 1) / 2) * _gw[g] * step / 2;
    }
  }
  return total;
}

/// A parabolic arch: y = 4 h x (L - x) / L^2, hinged at the springings, with one
/// vertical load P at the crown.
class ParabolicArch {
  ParabolicArch({
    required this.span,
    required this.rise,
    required this.ei,
    required this.ea,
    required this.p,
  }) {
    if (rise == 0) {
      throw const StiffnessReject(
          'R08', 'a three-hinged arch with zero rise is a beam, not an arch');
    }
    if (ei <= 0 || ea <= 0) {
      throw const StiffnessReject(
          'R12', 'the compatibility integral divides by EI and EA, so neither may be zero');
    }
  }

  final double span, rise, ei, ea, p;

  double get halfSpan => span / 2;

  /// The arch axis.
  double y(double x) => 4 * rise * x * (span - x) / (span * span);

  /// dy/dx.
  double slope(double x) => 4 * rise * (span - 2 * x) / (span * span);

  /// The arc length element.
  double ds(double x) {
    final double s = slope(x);
    return math.sqrt(1 + s * s);
  }

  /// cos and sin of the angle the axis makes with the horizontal.
  (double, double) direction(double x) {
    final double s = slope(x);
    final double c = 1 / math.sqrt(1 + s * s);
    return (c, s * c);
  }

  /// The shear at a station, signed: the load is at the crown, so the shear
  /// changes side there.
  double shear(double x) => x <= halfSpan ? p / 2 : -p / 2;

  /// The simply supported beam moment at a station, the primary structure's
  /// moment with the thrust removed.
  double beamMoment(double x) =>
      x <= halfSpan ? p / 2 * x : p / 2 * (span - x);

  /// The thrust of a three-hinged arch: exact, from statics alone.
  double get threeHingedThrust => p * span / (4 * rise);

  /// The thrust of a two-hinged arch, from the force method:
  ///   H = [int M0 y / EI ds - int V sin cos / EA ds]
  ///     / [int y^2 / EI ds + int cos^2 / EA ds]
  double get twoHingedThrust {
    final double num =
        gauss((double x) => beamMoment(x) * y(x) / ei * ds(x), 0, span) -
            gauss((double x) {
              final (double c, double s) = direction(x);
              return shear(x) * s * c / ea * ds(x);
            }, 0, span);
    final double den =
        gauss((double x) => y(x) * y(x) / ei * ds(x), 0, span) +
            gauss((double x) {
              final (double c, double _) = direction(x);
              return c * c / ea * ds(x);
            }, 0, span);
    return num / den;
  }

  /// The bending moment at a station once the thrust is in.
  double momentAt(double x, double h) => beamMoment(x) - h * y(x);

  /// The axial force at a station, compression negative.
  double axialAt(double x, double h) {
    final (double c, double s) = direction(x);
    return -(h * c + shear(x) * s);
  }

  /// Crown deflection of the three-hinged arch: the unit-load integral over the
  /// true arc, bending and axial, with m = M/P and n = N/P by linearity.
  double threeHingedCrownDeflection() {
    final double h = threeHingedThrust;
    final double integral = gauss((double x) {
      final double m = momentAt(x, h), n = axialAt(x, h);
      return (m * m / ei + n * n / ea) * ds(x);
    }, 0, span);
    // downward, so the sign is the reference's: a negative v
    return -integral / p;
  }

  /// Crown deflection of the two-hinged arch: the actual forces against the
  /// primary structure's response to a unit load at the crown.
  double twoHingedCrownDeflection() {
    final double h = twoHingedThrust;
    final double integral = gauss((double x) {
      final double m = momentAt(x, h), n = axialAt(x, h);
      final double mUnit = beamMoment(x) / p;
      final double s = direction(x).$2;
      final double nUnit = -(shear(x) / p) * s;
      return (m * mUnit / ei + n * nUnit / ea) * ds(x);
    }, 0, span);
    return -integral;
  }
}
