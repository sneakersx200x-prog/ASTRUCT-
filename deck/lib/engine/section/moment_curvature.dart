// The moment-curvature curve of a reinforced-concrete section, by strain
// compatibility: a concrete law in compression, an elastic-perfectly-plastic
// steel, and the neutral axis found for every curvature by equilibrium of the
// axial force.
//
// The coefficients come from the code layer. This file knows no code: the block
// strength fcd, the block depth ratio and the crushing strain are arguments,
// every one of them with no default, and which gamma and which clause produced
// them is decided where the design is called.
//
// At each curvature the neutral axis depth x solves
//
//   C(x, phi) + sum over layers of As sigma(phi (x - d))  =  N
//
// where C is the concrete's compression resultant. The left side is monotone in
// x - deeper means more concrete in compression and less steel in tension - so
// one bisection settles each point, with no starting guess and no convergence
// failure to explain away.
//
// Two concrete laws, and both are needed:
//
//   [ConcreteLaw.block]   a uniform stress over a depth of the block ratio times
//                         the neutral axis depth. This is the law an ultimate
//                         moment is computed with.
//   [ConcreteLaw.linear]  sigma = Ec phi y, the triangle. This is the law of the
//                         cracked elastic section, and it is here so that the
//                         same solver can be checked against the closed-form
//                         cracked stiffness instead of against itself.
import 'dart:math' as math;

import 'rc_section.dart';

/// The concrete's compression law.
class ConcreteLaw {
  /// The rectangular block: [fcdMpa] uniform over a depth of
  /// [blockDepthRatio] times the neutral axis depth, up to
  /// [ultimateStrain] at the compression face.
  const ConcreteLaw.block({
    required this.fcdMpa,
    required this.blockDepthRatio,
    required this.ultimateStrain,
  })  : isBlock = true,
        ecMpa = 0;

  /// The triangle: sigma = Ec * strain, up to [ultimateStrain] at the
  /// compression face.
  const ConcreteLaw.linear({required this.ecMpa, this.ultimateStrain = 0.003})
      : isBlock = false,
        fcdMpa = 0,
        blockDepthRatio = 0;

  final bool isBlock;
  final double fcdMpa, ecMpa, blockDepthRatio, ultimateStrain;
}

/// The steel's law: elastic to [fydMpa], then perfectly plastic.
///
/// No rupture strain: the curve stops at the concrete's ultimate strain, which
/// is the point a design is written at, and a steel that would have broken
/// before then is a section the caller has to look at rather than a number this
/// file invents.
class SteelLaw {
  const SteelLaw({required this.fydMpa, required this.esMpa});

  final double fydMpa, esMpa;

  double get yieldStrain => fydMpa / esMpa;

  /// The stress at a strain, compression positive.
  double stressMpa(double strain) {
    final elastic = strain * esMpa;
    if (elastic > fydMpa) return fydMpa;
    if (elastic < -fydMpa) return -fydMpa;
    return elastic;
  }
}

/// One point on the curve.
class MomentCurvaturePoint {
  const MomentCurvaturePoint({
    required this.curvaturePerMm,
    required this.momentKnm,
    required this.naDepthMm,
    required this.topFibreStrain,
    required this.maxSteelStrain,
    required this.concreteForceKn,
    required this.steelForceKn,
  });

  /// The curvature, 1/mm.
  final double curvaturePerMm;

  /// The moment, kN m, about the gross section's centroid.
  final double momentKnm;

  /// The neutral axis, mm below the compression face.
  final double naDepthMm;

  /// The concrete strain at the compression face, compression positive.
  final double topFibreStrain;

  /// The largest steel strain anywhere in the section, tension positive.
  final double maxSteelStrain;

  /// The two resultants at that point, kN, compression positive. They sum to
  /// the axial force and are reported so a reader can see the equilibrium hold.
  final double concreteForceKn, steelForceKn;

  @override
  String toString() => 'phi ${curvaturePerMm.toStringAsExponential(3)} 1/mm, '
      'M ${momentKnm.toStringAsFixed(1)} kN m, '
      'x ${naDepthMm.toStringAsFixed(1)} mm, '
      'eps_c ${topFibreStrain.toStringAsFixed(5)}, '
      'eps_s ${maxSteelStrain.toStringAsFixed(5)}';
}

/// The curve, its first yield and its ultimate point.
class MomentCurvature {
  MomentCurvature._({
    required this.section,
    required this.concrete,
    required this.steel,
    required this.axialForceKn,
    required this.points,
    required this.ultimate,
    required this.firstYield,
  });

  /// The curve for a section under [axialForceKn] (compression positive), from
  /// a small curvature up to the curvature at which the compression face
  /// reaches the concrete's ultimate strain.
  ///
  /// [steps] is how many points are sampled along the way; the ultimate point
  /// is the last of them and is found exactly, not by where a sample landed.
  factory MomentCurvature.solve({
    required ReinforcedSection section,
    required ConcreteLaw concrete,
    required SteelLaw steel,
    double axialForceKn = 0,
    int steps = 60,
  }) {
    if (steps < 2) throw ArgumentError.value(steps, 'steps', 'at least two');
    final solver = _Solver(
      section: section,
      concrete: concrete,
      steel: steel,
      axialForceKn: axialForceKn,
    );
    final phiUltimate = solver.curvatureAtUltimateStrain();
    final points = <MomentCurvaturePoint>[];
    for (var i = 1; i <= steps; i++) {
      points.add(solver.pointAt(phiUltimate * i / steps));
    }
    final ultimate = solver.pointAt(phiUltimate);
    // The sampled last point and the exact ultimate differ in the last digits;
    // the exact one is what the report calls ultimate.
    points[points.length - 1] = ultimate;
    final yieldCurvature = solver.curvatureAtFirstYield(phiUltimate);
    return MomentCurvature._(
      section: section,
      concrete: concrete,
      steel: steel,
      axialForceKn: axialForceKn,
      points: points,
      ultimate: ultimate,
      firstYield:
          yieldCurvature == null ? null : solver.pointAt(yieldCurvature),
    );
  }

  final ReinforcedSection section;
  final ConcreteLaw concrete;
  final SteelLaw steel;
  final double axialForceKn;
  final List<MomentCurvaturePoint> points;

  /// The point where the compression face reaches the concrete's ultimate
  /// strain: the section's ultimate moment and curvature.
  final MomentCurvaturePoint ultimate;

  /// The first point where a steel layer reaches its yield strain, or null when
  /// the steel is still elastic at the ultimate strain - an over-reinforced
  /// section, whose failure is the concrete's and whose steel never yields.
  final MomentCurvaturePoint? firstYield;

  bool get steelYieldsBeforeUltimate => firstYield != null;

  /// The ultimate curvature, 1/mm.
  double get ultimateCurvaturePerMm => ultimate.curvaturePerMm;

  /// The ultimate moment, kN m.
  double get ultimateMomentKnm => ultimate.momentKnm;

  /// The curvature ductility: ultimate curvature over the curvature at first
  /// yield. Null when the steel never yields.
  double? get curvatureDuctility => firstYield == null
      ? null
      : ultimate.curvaturePerMm / firstYield!.curvaturePerMm;

  /// The point on the curve at a curvature, for a caller who wants one value
  /// rather than the polyline.
  MomentCurvaturePoint at(double curvaturePerMm) => _Solver(
        section: section,
        concrete: concrete,
        steel: steel,
        axialForceKn: axialForceKn,
      ).pointAt(curvaturePerMm);
}

/// The one solver, so the curve, the yield point and a single asked-for
/// curvature cannot be three slightly different calculations.
class _Solver {
  _Solver({
    required this.section,
    required this.concrete,
    required this.steel,
    required this.axialForceKn,
  });

  final ReinforcedSection section;
  final ConcreteLaw concrete;
  final SteelLaw steel;
  final double axialForceKn;

  double get _h => section.overallDepthMm;
  double get _yRef => section.gross.cyMm;
  double get _axialN => axialForceKn * 1000;

  /// The state at one curvature: the neutral axis found by equilibrium, and
  /// what that state carries.
  MomentCurvaturePoint pointAt(double curvature) {
    final x = _naDepth(curvature);
    final yNa = section.yOfDepth(x);

    var concreteForce = 0.0;
    var concreteY = 0.0;
    if (concrete.isBlock) {
      final a = math.min(concrete.blockDepthRatio * x, _h);
      final region = section.concrete.momentsAbove(section.yOfDepth(a));
      concreteForce = concrete.fcdMpa * region.areaMm2;
      concreteY = region.areaMm2 == 0
          ? section.topYMm
          : region.firstAboutXMm3 / region.areaMm2;
    } else {
      final region = section.concrete.momentsAbove(yNa).about(0, yNa);
      final s = region.firstAboutXMm3;
      concreteForce = concrete.ecMpa * curvature * s;
      // The resultant of a triangular distribution sits at I / S above the
      // neutral axis, not at the centroid of the area.
      concreteY = s == 0 ? yNa : yNa + region.secondAboutXMm4 / s;
    }

    var steelForce = 0.0;
    var maxTension = 0.0;
    for (final layer in section.steel) {
      final strain = curvature * (x - layer.depthMm);
      final force = steel.stressMpa(strain) * layer.areaMm2;
      steelForce += force;
      if (-strain > maxTension) maxTension = -strain;
    }

    // The moment about the gross centroid, positive when the compression face
    // is the one carrying compression.
    var moment = concreteForce * (concreteY - _yRef);
    for (final layer in section.steel) {
      final strain = curvature * (x - layer.depthMm);
      final force = steel.stressMpa(strain) * layer.areaMm2;
      moment += force * (section.yOfDepth(layer.depthMm) - _yRef);
    }

    return MomentCurvaturePoint(
      curvaturePerMm: curvature,
      momentKnm: moment / 1e6,
      naDepthMm: x,
      topFibreStrain: curvature * x,
      maxSteelStrain: maxTension,
      concreteForceKn: concreteForce / 1000,
      steelForceKn: steelForce / 1000,
    );
  }

  /// The equilibrium residual at a neutral axis depth and a curvature, N.
  double _residual(double depth, double curvature) {
    var sum = 0.0;
    if (concrete.isBlock) {
      final a = math.min(concrete.blockDepthRatio * depth, _h);
      sum += concrete.fcdMpa *
          section.concrete.momentsAbove(section.yOfDepth(a)).areaMm2;
    } else {
      final yNa = section.yOfDepth(depth);
      final s = section.concrete.momentsAbove(yNa).about(0, yNa).firstAboutXMm3;
      sum += concrete.ecMpa * curvature * s;
    }
    for (final layer in section.steel) {
      sum +=
          steel.stressMpa(curvature * (depth - layer.depthMm)) * layer.areaMm2;
    }
    return sum - _axialN;
  }

  /// The neutral axis depth for a curvature, by bisection on a residual that is
  /// monotone in the depth: deeper means more concrete in compression and less
  /// steel in tension, so the residual only ever increases.
  double _naDepth(double curvature) {
    if (_residual(0, curvature) >= 0) return _h; // compression throughout
    if (_residual(_h, curvature) <= 0) return 0; // tension throughout
    var lo = 0.0;
    var hi = _h;
    for (var i = 0; i < 200; i++) {
      final mid = (lo + hi) / 2;
      if (_residual(mid, curvature) < 0) {
        lo = mid;
      } else {
        hi = mid;
      }
      if (hi - lo < 1e-11 * (1 + _h)) break;
    }
    return (lo + hi) / 2;
  }

  /// The curvature at which the compression face reaches the ultimate strain.
  ///
  /// phi x(phi) is increasing in phi - the axis rises as the curvature grows -
  /// so the root is bracketed by doubling from a small curvature and then
  /// bisected.
  double curvatureAtUltimateStrain() {
    final target = concrete.ultimateStrain;
    double g(double phi) => pointAt(phi).topFibreStrain - target;
    var hi = 1e-9;
    var gHi = g(hi);
    var guard = 0;
    while (gHi < 0 && guard < 80) {
      hi *= 4;
      gHi = g(hi);
      guard++;
    }
    if (gHi < 0) {
      throw StateError(
        '${section.label}: no curvature reaches a compression-face strain of '
        '$target',
      );
    }
    var lo = hi / 4;
    for (var i = 0; i < 200; i++) {
      final mid = (lo + hi) / 2;
      if (g(mid) < 0) {
        lo = mid;
      } else {
        hi = mid;
      }
      if (hi - lo < 1e-14 * (1 + hi)) break;
    }
    return (lo + hi) / 2;
  }

  /// The curvature at which a steel layer first yields, or null when none does
  /// before [phiUltimate].
  double? curvatureAtFirstYield(double phiUltimate) {
    final target = steel.yieldStrain;
    if (pointAt(phiUltimate).maxSteelStrain < target) return null;
    var lo = 0.0;
    var hi = phiUltimate;
    for (var i = 0; i < 200; i++) {
      final mid = (lo + hi) / 2;
      if (pointAt(mid).maxSteelStrain < target) {
        lo = mid;
      } else {
        hi = mid;
      }
      if (hi - lo < 1e-14 * (1 + hi)) break;
    }
    return (lo + hi) / 2;
  }
}
