// What a section comes to, in the numbers a design asks for and in the units
// the field names carry: mm, mm2, mm3, mm4.
//
// One analysis, from the six integrals of geometry.dart. There is no second
// copy of the arithmetic for a shape that "is a rectangle, so it is easy": a
// rectangle goes through the same path as a polygon, and the tests check the
// path against b h^3 / 12 rather than a special case against itself.
//
// Two numbers here are not integrals:
//
//   the plastic modulus Z, which needs the axis that halves the area, and
//   is found by bisection as §5.3 of the specification requires - never by
//   summing A_i |d_i| over rectangles, which is wrong for everything that is
//   not a rectangle;
//
//   the elastic moduli S, which are I over the distance to the extreme fibre,
//   and are therefore only as meaningful as the fibre is: a disconnected
//   section has an area and an inertia and no single fibre, which is why Z is
//   withheld for one and S is given with a warning.
import 'dart:math' as math;

import 'geometry.dart';
import 'shapes.dart';
import 'validation.dart';

/// The properties of one section about its own centroid.
class SectionProperties {
  const SectionProperties({
    required this.label,
    required this.areaMm2,
    required this.cxMm,
    required this.cyMm,
    required this.ixMm4,
    required this.iyMm4,
    required this.ixyMm4,
    required this.i1Mm4,
    required this.i2Mm4,
    required this.thetaPDeg,
    required this.rxMm,
    required this.ryMm,
    required this.sxTopMm3,
    required this.sxBottomMm3,
    required this.syLeftMm3,
    required this.syRightMm3,
    required this.zxMm3,
    required this.zyMm3,
    required this.yPnaMm,
    required this.isConnected,
    required this.warnings,
    required this.bounds,
  });

  /// The analysis from six integrals alone, for a section that is not a shape:
  /// a transformed section - concrete plus steel on a modular ratio - has
  /// integrals and a box and no outline of its own.
  factory SectionProperties.fromRaw(
    RawMoments raw, {
    required String label,
    required Bounds bounds,
  }) {
    if (raw.areaMm2 <= 0) {
      throw SectionGeometryException(
        SectionGeometryError.zeroArea,
        'the area is ${raw.areaMm2} mm2',
        where: label,
      );
    }
    final centred = raw.aboutCentroid;
    final ix = centred.secondAboutXMm4;
    final iy = centred.secondAboutYMm4;
    final ixy = centred.productMm4;
    final radius = math.sqrt(math.pow((ix - iy) / 2, 2) + ixy * ixy);
    final theta = (ixy.abs() < 1e-12 && (ix - iy).abs() < 1e-12)
        ? 0.0
        : 0.5 * math.atan2(-2 * ixy, ix - iy) * 180 / math.pi;
    final cTop = bounds.maxYMm - raw.centroidYMm;
    final cBottom = raw.centroidYMm - bounds.minYMm;
    final cLeft = raw.centroidXMm - bounds.minXMm;
    final cRight = bounds.maxXMm - raw.centroidXMm;
    double mod(double i, double c) => c == 0 ? double.nan : i / c;
    return SectionProperties(
      label: label,
      areaMm2: raw.areaMm2,
      cxMm: raw.centroidXMm,
      cyMm: raw.centroidYMm,
      ixMm4: ix,
      iyMm4: iy,
      ixyMm4: ixy,
      i1Mm4: (ix + iy) / 2 + radius,
      i2Mm4: (ix + iy) / 2 - radius,
      thetaPDeg: theta,
      rxMm: math.sqrt(ix / raw.areaMm2),
      ryMm: math.sqrt(iy / raw.areaMm2),
      sxTopMm3: mod(ix, cTop),
      sxBottomMm3: mod(ix, cBottom),
      syLeftMm3: mod(iy, cLeft),
      syRightMm3: mod(iy, cRight),
      zxMm3: null,
      zyMm3: null,
      yPnaMm: null,
      isConnected: true,
      warnings: const <SectionWarning>[],
      bounds: bounds,
    );
  }

  /// The section, analysed.
  factory SectionProperties.of(
    SectionShape shape, {
    List<SectionWarning> warnings = const <SectionWarning>[],
  }) =>
      analyseSection(shape, warnings: warnings);

  final String label;

  final double areaMm2;

  /// The centroid, in the coordinates the shape was placed in.
  final double cxMm, cyMm;

  /// The second moments and the product, about the centroidal axes.
  final double ixMm4, iyMm4, ixyMm4;

  /// The principal moments, larger first, and the angle of the axis of the
  /// larger one from +x, positive counter-clockwise, in degrees.
  ///
  /// Reported as information and never used in place of Ix in a design
  /// calculation: a design talks about the axis the bending is on, and
  /// silently turning the section is an unsafe kind of quiet.
  final double i1Mm4, i2Mm4, thetaPDeg;

  final double rxMm, ryMm;

  /// The elastic section modulus at each extreme fibre, mm3.
  final double sxTopMm3, sxBottomMm3, syLeftMm3, syRightMm3;

  /// The plastic modulus, mm3, or null when the section is not one piece.
  final double? zxMm3, zyMm3;

  /// The axis that halves the area, for the plastic modulus about x, mm: a y.
  final double? yPnaMm;

  final bool isConnected;

  final List<SectionWarning> warnings;

  /// The box the shape was drawn in.
  final Bounds bounds;

  double get overallDepthMm => bounds.depthMm;
  double get overallWidthMm => bounds.widthMm;

  /// The distances from the centroid to the four extreme fibres, mm.
  double get cTopMm => bounds.maxYMm - cyMm;
  double get cBottomMm => cyMm - bounds.minYMm;
  double get cLeftMm => cxMm - bounds.minXMm;
  double get cRightMm => bounds.maxXMm - cxMm;

  /// The smaller modulus about x: the fibre that governs when the sign of the
  /// moment is not known.
  double get sxMinMm3 => math.min(sxTopMm3, sxBottomMm3);

  /// The second moment about the axis at [angleRad] from +x through the
  /// centroid: the rotation the principal angle comes from, kept public because
  /// a check that the principal moments are invariant needs to rotate
  /// something.
  double ixAtAngleMm4(double angleRad) {
    final c = math.cos(angleRad);
    final s = math.sin(angleRad);
    return ixMm4 * c * c - 2 * ixyMm4 * s * c + iyMm4 * s * s;
  }

  bool get hasWarning => warnings.isNotEmpty;

  bool warns(SectionWarningKind kind) => warnings.any((w) => w.kind == kind);

  /// The warnings that say something is wrong with the section: a neck too thin
  /// to bisect cleanly, axes that are not the drawn ones, parts that do not
  /// touch.
  List<SectionWarning> get defects => warnings
      .where(
        (w) =>
            w.kind == SectionWarningKind.slenderNeck ||
            w.kind == SectionWarningKind.principalAxesRotated ||
            w.kind == SectionWarningKind.disconnectedSection,
      )
      .toList(growable: false);

  /// The warnings that only say what the engine did to the input: it reversed a
  /// clockwise outline, it dropped a vertex that sat on a straight line. A
  /// screen shows these under notes, not under warnings: the section is not in
  /// trouble, the drawing was.
  List<SectionWarning> get notes => warnings
      .where(
        (w) =>
            w.kind == SectionWarningKind.collinearVertex ||
            w.kind == SectionWarningKind.windingReversed,
      )
      .toList(growable: false);

  @override
  String toString() => '$label: A ${areaMm2.toStringAsFixed(1)} mm2, '
      'C (${cxMm.toStringAsFixed(2)}, ${cyMm.toStringAsFixed(2)}), '
      'Ix ${ixMm4.toStringAsExponential(4)}, '
      'Iy ${iyMm4.toStringAsExponential(4)}, '
      'Ixy ${ixyMm4.toStringAsExponential(4)}, '
      'theta_p ${thetaPDeg.toStringAsFixed(3)} deg'
      '${isConnected ? '' : ' [disconnected]'}';
}

/// The analysis itself: six integrals in, everything above out.
SectionProperties analyseSection(
  SectionShape shape, {
  List<SectionWarning> warnings = const <SectionWarning>[],
}) {
  final raw = shape.moments;
  if (raw.areaMm2 <= 0) {
    throw SectionGeometryException(
      SectionGeometryError.zeroArea,
      'the area is ${raw.areaMm2} mm2 after the voids; the input is wrong, '
      'not the section',
      where: shape.label,
    );
  }
  final allWarnings = <SectionWarning>[...warnings];
  final bounds = shape.bounds;
  final centred = raw.aboutCentroid;
  final ix = centred.secondAboutXMm4;
  final iy = centred.secondAboutYMm4;
  final ixy = centred.productMm4;

  final radius = math.sqrt(math.pow((ix - iy) / 2, 2) + ixy * ixy);
  final i1 = (ix + iy) / 2 + radius;
  final i2 = (ix + iy) / 2 - radius;
  final theta = (ixy.abs() < 1e-12 && (ix - iy).abs() < 1e-12)
      ? 0.0
      : 0.5 * math.atan2(-2 * ixy, ix - iy) * 180 / math.pi;

  if (ixy.abs() > 1e-6 * math.max(ix, iy)) {
    allWarnings.add(
      SectionWarning(
        SectionWarningKind.principalAxesRotated,
        'the principal axes are not the drawn axes: Ixy is '
        '${(ixy.abs() / math.max(ix, iy) * 100).toStringAsFixed(3)} % of the '
        'larger second moment, and theta_p is ${theta.toStringAsFixed(3)} deg',
        value: theta,
      ),
    );
  }

  final connected = shape.isSinglePiece;
  if (!connected) {
    allWarnings.add(
      const SectionWarning(
        SectionWarningKind.disconnectedSection,
        'the parts do not touch: the area and the second moments are right, '
        'and the plastic modulus is withheld because a section that is not one '
        'piece has no single extreme fibre',
      ),
    );
  }

  final cTop = bounds.maxYMm - raw.centroidYMm;
  final cBottom = raw.centroidYMm - bounds.minYMm;
  final cLeft = raw.centroidXMm - bounds.minXMm;
  final cRight = bounds.maxXMm - raw.centroidXMm;

  double mod(double i, double c) => c == 0 ? double.nan : i / c;

  final plasticX = _plasticAboutX(shape, raw, bounds);
  final plasticY = _plasticAboutY(shape, raw, bounds);

  return SectionProperties(
    label: shape.label,
    areaMm2: raw.areaMm2,
    cxMm: raw.centroidXMm,
    cyMm: raw.centroidYMm,
    ixMm4: ix,
    iyMm4: iy,
    ixyMm4: ixy,
    i1Mm4: i1,
    i2Mm4: i2,
    thetaPDeg: theta,
    rxMm: math.sqrt(ix / raw.areaMm2),
    ryMm: math.sqrt(iy / raw.areaMm2),
    sxTopMm3: mod(ix, cTop),
    sxBottomMm3: mod(ix, cBottom),
    syLeftMm3: mod(iy, cLeft),
    syRightMm3: mod(iy, cRight),
    zxMm3: connected ? plasticX.modulusMm3 : null,
    zyMm3: connected ? plasticY.modulusMm3 : null,
    yPnaMm: connected ? plasticX.pnaMm : null,
    isConnected: connected,
    warnings: List<SectionWarning>.unmodifiable(allWarnings),
    bounds: bounds,
  );
}

/// The plastic modulus about one axis: the axis that halves the area, then
/// twice the first moment of one half about it.
class _Plastic {
  const _Plastic(this.pnaMm, this.modulusMm3);
  final double pnaMm;
  final double modulusMm3;
}

/// How many bisection steps the specification allows, and how close it stops.
const int _kPlasticSteps = 200;
const double _kPlasticToleranceMm = 1e-9;

/// About x: the axis is a height, the halves are above and below it.
_Plastic _plasticAboutX(SectionShape shape, RawMoments total, Bounds bounds) {
  final half = total.areaMm2 / 2;
  var lo = bounds.minYMm;
  var hi = bounds.maxYMm;
  for (var i = 0; i < _kPlasticSteps; i++) {
    final mid = (lo + hi) / 2;
    // The area below the line is the whole minus the part above it; there is
    // no second integration and no second rule.
    final below = total.areaMm2 - shape.momentsAbove(mid).areaMm2;
    if (below < half) {
      lo = mid;
    } else {
      hi = mid;
    }
    if (hi - lo < _kPlasticToleranceMm) break;
  }
  final yP = (lo + hi) / 2;
  final above = shape.momentsAbove(yP);
  final aLower = total.areaMm2 - above.areaMm2;
  final qxLower = total.firstAboutXMm3 - above.firstAboutXMm3;
  // The first moment of the lower half about the line, positive:
  //   S = yP A_lower - Qx_lower.
  final s = yP * aLower - qxLower;
  return _Plastic(yP, 2 * s);
}

/// About y: the same procedure with x for y, so the two moduli cannot be two
/// different methods.
_Plastic _plasticAboutY(SectionShape shape, RawMoments total, Bounds bounds) {
  final half = total.areaMm2 / 2;
  var lo = bounds.minXMm;
  var hi = bounds.maxXMm;
  for (var i = 0; i < _kPlasticSteps; i++) {
    final mid = (lo + hi) / 2;
    final left = _areaLeftOf(shape, mid, bounds);
    if (left < half) {
      lo = mid;
    } else {
      hi = mid;
    }
    if (hi - lo < _kPlasticToleranceMm) break;
  }
  final xP = (lo + hi) / 2;
  final aLeft = _areaLeftOf(shape, xP, bounds);
  final qyLeft = _firstMomentLeftOf(shape, xP, bounds);
  final s = xP * aLeft - qyLeft;
  return _Plastic(xP, 2 * s);
}

/// The area left of a vertical line.
///
/// A vertical cut has no closed form in this file, so it is measured on the
/// outline: the strips of the polygon whose x is below the line, integrated by
/// the same Green's theorem after clipping in x. The clip is the horizontal
/// one with the axes swapped, which keeps one piece of geometry instead of two.
double _areaLeftOf(SectionShape shape, double xMm, Bounds bounds) =>
    _clipLeft(shape.outline, xMm, bounds).areaMm2;

double _firstMomentLeftOf(SectionShape shape, double xMm, Bounds bounds) =>
    _clipLeft(shape.outline, xMm, bounds).firstAboutYMm3;

RawMoments _clipLeft(List<Point2> points, double xCutMm, Bounds bounds) {
  // Rotate the plane by -90 degrees: x' = y, y' = -x. A vertical line becomes a
  // horizontal one, the existing clip does the work, and rotating back returns
  // the integrals. For a composite the caller sums its parts, so this is the
  // single-outline path only.
  final rotated =
      points.map((p) => Point2(p.yMm, -p.xMm)).toList(growable: false);
  final clipped = clipAbove(rotated, -xCutMm);
  if (clipped.length < 3) return RawMoments.zero;
  return polygonMoments(clipped).rotated(-math.pi / 2);
}
