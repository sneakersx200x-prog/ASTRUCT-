// A reinforced-concrete section: the concrete as any shape, the steel as layers
// of area at a depth, and the three analyses a design asks for.
//
//   1. The gross section, which is the concrete alone.
//   2. The transformed section on a modular ratio n = Es / Ec: the steel
//      counted as (n - 1) times its area of concrete, because the concrete it
//      displaces is already in the sum. Uncracked.
//   3. The cracked section: the concrete in tension ignored, the neutral axis
//      found from the first moment of the transformed area about it, and Icr
//      from the second moment about the same line.
//
// The coefficients come from the code layer. This file knows no code: it takes
// the two moduli, Es and Ec, as numbers and computes with them. Which gamma,
// which cube strength and which clause they came from is decided where the
// design is called, in codes/, and never here.
//
// This file speaks the engineer's language - a depth measured DOWN from the
// compression face, the way an effective depth d is written - and converts to
// the y-up geometry of geometry.dart in two places, marked CONVERSION. Those
// two lines are the only place a sign can be lost, and both are tested.
//
// What the cracked analysis is: the linear elastic cracked transformed section.
// It is mathematics - equilibrium of first moments about the neutral axis and
// the second moment about the same line - and it is the same rule the deck's
// deflection chain already applies to a rectangle (design/slab/
// slab_deflection.dart, crackedInertiaMm4, the root of b x^2 / 2 + n As (x - d)
// = 0). This file solves the same equation for any shape and any number of
// layers, and the test that it reproduces the rectangle's closed form exactly is
// what says the generalisation is the same rule and not a second one.
import 'dart:math' as math;

import 'geometry.dart';
import 'properties.dart';
import 'shapes.dart';

/// One layer of steel: its area and the depth of its centroid below the
/// compression face, in mm.
class SteelLayer {
  const SteelLayer({
    required this.areaMm2,
    required this.depthMm,
    this.label = '',
  });

  final double areaMm2;

  /// The depth of the layer's centroid below the compression face - the top of
  /// the section as it is placed. An effective depth d is one of these.
  final double depthMm;

  final String label;

  @override
  String toString() =>
      '${label.isEmpty ? 'layer' : label}: ${areaMm2.toStringAsFixed(0)} mm2 '
      'at ${depthMm.toStringAsFixed(1)} mm';
}

/// The cracked section: where the neutral axis is, and what is left of the
/// stiffness about it.
class CrackedSection {
  const CrackedSection({
    required this.naDepthMm,
    required this.icrMm4,
    required this.compressionAreaMm2,
    required this.steelOnlyMm4,
    required this.section,
  });

  /// The neutral axis, measured down from the compression face, mm.
  final double naDepthMm;

  /// The second moment of the cracked transformed section about the neutral
  /// axis, mm4. This is the Icr of the deflection chain, for any shape.
  final double icrMm4;

  /// The concrete area still in compression, mm2 - the part of the section
  /// above the neutral axis.
  final double compressionAreaMm2;

  /// The steel's own share of [icrMm4]: n As (d - x)^2 summed over the layers.
  /// Always less than [icrMm4] by the concrete's part, and reported because the
  /// two bounds a cracked stiffness has to sit between are this and the gross
  /// second moment.
  final double steelOnlyMm4;

  /// The section this came from, for the stress distribution that follows.
  final ReinforcedSection section;

  double get icrOverGross => icrMm4 / section.gross.ixMm4;

  @override
  String toString() => 'cracked: x ${naDepthMm.toStringAsFixed(2)} mm, '
      'Icr ${icrMm4.toStringAsExponential(4)} mm4 '
      '(${(icrOverGross * 100).toStringAsFixed(1)} % of gross)';
}

/// The stresses a service moment puts on the cracked section, MPa, tension
/// positive for the steel and compression positive for the concrete.
class CrackedStress {
  const CrackedStress({
    required this.momentKnm,
    required this.cracked,
    required this.concreteCompressionMpa,
    required this.steelTensionMpa,
    required this.steelCompressionMpa,
  });

  final double momentKnm;
  final CrackedSection cracked;

  /// The largest concrete compression, at the compression face.
  final double concreteCompressionMpa;

  /// The largest steel tension over the layers below the neutral axis. Zero
  /// when every layer is above it, which is a section under so little moment
  /// that it has not cracked, and the linear cracked model does not apply.
  final double steelTensionMpa;

  /// The largest steel compression over the layers above the neutral axis.
  final double steelCompressionMpa;

  @override
  String toString() => 'M ${momentKnm.toStringAsFixed(1)} kNm: concrete '
      '${concreteCompressionMpa.toStringAsFixed(2)} MPa, steel '
      '${steelTensionMpa.toStringAsFixed(1)} MPa';
}

/// A concrete section with steel in it, placed the way it acts: the compression
/// face at the top.
class ReinforcedSection {
  ReinforcedSection({
    required this.concrete,
    required this.steel,
    required this.esMpa,
    required this.ecMpa,
    this.label = '',
  }) {
    if (esMpa <= 0 || ecMpa <= 0) {
      throw ArgumentError('both moduli are needed: Es $esMpa, Ec $ecMpa');
    }
    final h = overallDepthMm;
    for (final layer in steel) {
      if (layer.areaMm2 < 0) {
        throw ArgumentError('${layer.label}: a negative area');
      }
      if (layer.depthMm < -1e-9 || layer.depthMm > h + 1e-9) {
        throw ArgumentError(
          '${layer.label}: a depth of ${layer.depthMm} mm is outside the '
          'section, which is $h mm deep',
        );
      }
    }
  }

  /// The concrete, in the y-up coordinates of geometry.dart.
  final SectionShape concrete;

  /// The steel, as layers at depths below the compression face.
  final List<SteelLayer> steel;

  /// The two moduli, MPa. Neither has a default: Es is the steel's, Ec is the
  /// concrete's for this project (the code's 4400 sqrt(fcu) or a measured
  /// value), and a section analysis built on a modulus this file invented
  /// would be a number about another building.
  final double esMpa, ecMpa;

  final String label;

  double get modularRatio => esMpa / ecMpa;

  /// The compression face: the top of the section as it is placed.
  double get topYMm => concrete.bounds.maxYMm;

  double get overallDepthMm => concrete.bounds.depthMm;

  /// CONVERSION, the first of two: a depth below the compression face to a y.
  double yOfDepth(double depthMm) => topYMm - depthMm;

  /// CONVERSION, the second: a y back to a depth below the compression face.
  double depthOfY(double yMm) => topYMm - yMm;

  /// The concrete alone.
  SectionProperties get gross => SectionProperties.of(concrete);

  /// The uncracked transformed section: the concrete plus (n - 1) times the
  /// steel, because the steel stands where concrete already is in the sum.
  ///
  /// The steel is taken to sit on the concrete's own vertical centroid line: a
  /// uniaxial analysis about the horizontal axis has no use for where across
  /// the width a bar is, and inventing an x for it would be inventing a fact.
  /// That is exact for Ix and for the centroid's height, and says nothing about
  /// Iy, which is why the transformed section is reported for x only.
  SectionProperties get uncrackedTransformed {
    final n = modularRatio;
    final cx = gross.cxMm;
    var raw = concrete.moments;
    for (final layer in steel) {
      raw = raw +
          _pointArea(layer.areaMm2 * (n - 1), cx, yOfDepth(layer.depthMm));
    }
    return SectionProperties.fromRaw(
      raw,
      label: '${label.isEmpty ? concrete.label : label} (transformed, n = '
          '${n.toStringAsFixed(2)})',
      bounds: concrete.bounds,
    );
  }

  /// The cracked section, for bending about the horizontal axis with no axial
  /// force.
  ///
  /// The neutral axis is where the first moment of the transformed area about
  /// it is zero: the concrete above the line, plus n times every layer, each
  /// counted by its distance from the line. Written as a function of the depth
  /// x it is
  ///
  ///   f(x) = S_concrete(x) + sum over layers of n As (x - d)
  ///
  /// with S_concrete the first moment of the area above x about the line at x.
  /// f is strictly increasing in x - more depth means more concrete in
  /// compression and less steel in tension - so one bisection finds the root
  /// and no starting guess is needed.
  CrackedSection cracked({double toleranceMm = 1e-10}) {
    final h = overallDepthMm;
    final n = modularRatio;

    double f(double depthMm) {
      final yNa = yOfDepth(depthMm);
      final above = concrete.momentsAbove(yNa).about(0, yNa);
      var sum = above.firstAboutXMm3;
      for (final layer in steel) {
        sum += n * layer.areaMm2 * (depthMm - layer.depthMm);
      }
      return sum;
    }

    var lo = 0.0;
    var hi = h;
    var flo = f(lo);
    if (flo >= 0) {
      // No tension anywhere: the whole section is in compression, which the
      // cracked model has no business describing.
      throw StateError(
        '$label: the section is in compression throughout - the cracked '
        'analysis is for bending with a tension face',
      );
    }
    if (f(hi) <= 0) {
      throw StateError('$label: no neutral axis inside the section');
    }
    for (var i = 0; i < 200; i++) {
      final mid = (lo + hi) / 2;
      final fm = f(mid);
      if (fm == 0 || (hi - lo) < toleranceMm) {
        lo = mid;
        hi = mid;
        break;
      }
      if (fm < 0) {
        lo = mid;
        flo = fm;
      } else {
        hi = mid;
      }
    }
    final x = (lo + hi) / 2;
    final yNa = yOfDepth(x);
    final above = concrete.momentsAbove(yNa).about(0, yNa);
    var steelOnly = 0.0;
    for (final layer in steel) {
      final d = x - layer.depthMm;
      steelOnly += n * layer.areaMm2 * d * d;
    }
    return CrackedSection(
      naDepthMm: x,
      icrMm4: above.secondAboutXMm4 + steelOnly,
      compressionAreaMm2: above.areaMm2,
      steelOnlyMm4: steelOnly,
      section: this,
    );
  }

  /// The stresses under a service moment, on the cracked section: the linear
  /// elastic distribution, sigma = M y / Icr with the steel at n times the
  /// concrete's strain.
  ///
  /// A moment below the section's cracking moment does not put the section in
  /// this state at all, and the linear cracked numbers then overstate both
  /// stresses. There is no cracking moment here to compare against: it needs
  /// the concrete's tensile strength, which is a code value this file has not
  /// read, and inventing it would be exactly the guess the rule forbids. The
  /// caller who knows it can compare before believing the numbers.
  CrackedStress stressUnder(double momentKnm) {
    final cracked = this.cracked();
    final m = momentKnm * 1e6; // N mm
    final x = cracked.naDepthMm;
    final icr = cracked.icrMm4;
    final n = modularRatio;
    var tension = 0.0;
    var compression = 0.0;
    for (final layer in steel) {
      final sigma = n * m * (layer.depthMm - x) / icr;
      if (sigma > tension) tension = sigma;
      if (-sigma > compression) compression = -sigma;
    }
    return CrackedStress(
      momentKnm: momentKnm,
      cracked: cracked,
      concreteCompressionMpa: m * x / icr,
      steelTensionMpa: tension,
      steelCompressionMpa: compression,
    );
  }
}

/// The six integrals of an area concentrated at a point: what a steel layer is
/// in a transformed section.
RawMoments _pointArea(double areaMm2, double xMm, double yMm) => RawMoments(
      areaMm2: areaMm2,
      firstAboutXMm3: areaMm2 * yMm,
      firstAboutYMm3: areaMm2 * xMm,
      secondAboutXMm4: areaMm2 * yMm * yMm,
      secondAboutYMm4: areaMm2 * xMm * xMm,
      productMm4: areaMm2 * xMm * yMm,
    );

/// A rectangular section with one layer of steel, which is the case every
/// textbook example is written for and the one the tests check against the
/// closed form. A convenience, not a second engine: it builds a
/// [ReinforcedSection] and nothing else.
ReinforcedSection rectangularReinforced({
  required double widthMm,
  required double overallDepthMm,
  required double asMm2,
  required double effectiveDepthMm,
  required double esMpa,
  required double ecMpa,
  double asDashMm2 = 0,
  double asDashDepthMm = 0,
  String label = 'rectangle',
}) {
  final steel = <SteelLayer>[
    SteelLayer(areaMm2: asMm2, depthMm: effectiveDepthMm, label: 'tension'),
    if (asDashMm2 > 0)
      SteelLayer(
        areaMm2: asDashMm2,
        depthMm: asDashDepthMm,
        label: 'compression',
      ),
  ];
  return ReinforcedSection(
    concrete: RectangleSection(
      widthMm: widthMm,
      depthMm: overallDepthMm,
      label: label,
    ),
    steel: steel,
    esMpa: esMpa,
    ecMpa: ecMpa,
    label: label,
  );
}

/// The neutral axis of a singly reinforced rectangle, in closed form: the
/// positive root of b x^2 / 2 + n As x - n As d = 0.
///
/// Here so a test can compare the general solver with the algebra, and so a
/// reader can see that the general solver is this equation with the rectangle
/// integrated instead of assumed.
double crackedNeutralAxisRectangleMm({
  required double widthMm,
  required double effectiveDepthMm,
  required double asMm2,
  required double modularRatio,
}) {
  final nAs = modularRatio * asMm2;
  final a = widthMm / 2;
  final disc = nAs * nAs + 4 * a * nAs * effectiveDepthMm;
  return (-nAs + math.sqrt(disc)) / (2 * a);
}

/// Icr of a singly reinforced rectangle, in closed form, from the same root:
/// b x^3 / 3 + n As (d - x)^2.
double crackedInertiaRectangleMm4({
  required double widthMm,
  required double effectiveDepthMm,
  required double asMm2,
  required double modularRatio,
}) {
  final x = crackedNeutralAxisRectangleMm(
    widthMm: widthMm,
    effectiveDepthMm: effectiveDepthMm,
    asMm2: asMm2,
    modularRatio: modularRatio,
  );
  final nAs = modularRatio * asMm2;
  return widthMm * x * x * x / 3 +
      nAs * (effectiveDepthMm - x) * (effectiveDepthMm - x);
}
