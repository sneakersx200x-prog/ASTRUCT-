// The properties of a T or an L section: area, centroid and second moment.
//
// Geometry, not a code clause. A second moment of area is arithmetic, and the
// only code numbers near it - the effective flange width and the deflection
// equations - are cited where they are used, not here.
//
// Why it exists: the beam deflection chain takes I_g and y_t, and for a flanged
// section those are not the web rectangle. Weighing the web and calling it the
// section understates I_g and overstates the deflection for a T, and for an L
// it cannot say where the centroid is at all.
//
// The reference tab's own example, so a reader can check the arithmetic against
// the thing this was written from: flange 1200 x 250, overall depth 700, web
// 300 wide. Area 435000 mm2, centroid 233.6 mm from the flange face (the tab
// prints 234), I 1.525e10 mm4 against the web rectangle's 8.575e9, a ratio of
// 1.78 (the tab prints 1.8).
import 'dart:math' as math;

/// A T section: a flange on top of a web, the two sharing the web's width where
/// they meet.
class TSection {
  const TSection({
    required this.flangeWidthMm,
    required this.flangeThicknessMm,
    required this.overallDepthMm,
    required this.webWidthMm,
  });

  final double flangeWidthMm, flangeThicknessMm, overallDepthMm, webWidthMm;

  /// The web's own depth below the flange.
  double get webDepthMm => overallDepthMm - flangeThicknessMm;
}

/// An L section: a vertical leg and a horizontal one, with the corner counted
/// once.
class LSection {
  const LSection({
    required this.verticalDepthMm,
    required this.horizontalWidthMm,
    required this.verticalThicknessMm,
    required this.horizontalThicknessMm,
  });

  final double verticalDepthMm, horizontalWidthMm;
  final double verticalThicknessMm, horizontalThicknessMm;
}

/// What a section comes to: the numbers a deflection or a stress needs.
class SectionProperties {
  const SectionProperties({
    required this.areaMm2,
    required this.centroidFromTopMm,
    required this.centroidFromLeftMm,
    required this.inertiaAboutXMm4,
    required this.inertiaAboutYMm4,
    required this.rectangleInertiaMm4,
  });

  final double areaMm2;

  /// The centroid measured down from the top face, and across from the left.
  final double centroidFromTopMm, centroidFromLeftMm;

  /// The second moment about the horizontal axis through the centroid: this is
  /// the I_g the deflection chain takes.
  final double inertiaAboutXMm4;

  /// The second moment about the vertical axis through the centroid.
  final double inertiaAboutYMm4;

  /// The bounding rectangle's own I, which is what the web-only reading gives.
  final double rectangleInertiaMm4;

  /// The flanged section against the rectangle it was cut from.
  double get ratioToRectangle =>
      rectangleInertiaMm4 > 0 ? inertiaAboutXMm4 / rectangleInertiaMm4 : 0;

  /// The distance from the centroid to the tension face, for M_cr. A T or an L
  /// under sagging has its tension face at the bottom, so this is the depth below
  /// the centroid.
  double tensionFibreFromBottom(double overallDepthMm) =>
      overallDepthMm - centroidFromTopMm;

  /// The same distance, from whichever face the caller says is in tension.
  /// [tensionFibreFromBottom] answers the sagging case; a cantilever needs the
  /// other one, and a function that only knows one of them answers wrongly.
  double tensionFibreMm(double overallDepthMm, TensionFace face) =>
      face == TensionFace.top
          ? centroidFromTopMm
          : tensionFibreFromBottom(overallDepthMm);
}

/// Which face of the section is in tension at the section being checked.
///
/// A rectangle is symmetric, so h/2 is right either way and the question never
/// came up. A flanged section is not: the centroid of a T sits near the flange,
/// so the distance to the bottom face is nearly twice the distance to the top,
/// and M_cr is that distance in the denominator. A beam in sagging is in
/// tension at the bottom; a cantilever is in tension at the top. Without the
/// face stated, one of the two is silently the other's number.
enum TensionFace { bottom, top }

/// The properties of a T section, by the hand formula.
///
/// Nothing in `lib` calls this. The T the beam designs and deflects on is
/// `teeSection()` in `tee_section.dart`, and it is what
/// `beam_deflection_for_line.dart` reads its I_g and y_t from. This stays
/// because five test files call it as an independent check of the same
/// arithmetic: deleting it would delete the check, not the dead weight.
SectionProperties tSectionProperties(TSection s) {
  final a1 = s.flangeWidthMm * s.flangeThicknessMm;
  final a2 = s.webWidthMm * s.webDepthMm;
  final y1 = s.flangeThicknessMm / 2;
  final y2 = s.flangeThicknessMm + s.webDepthMm / 2;
  final area = a1 + a2;
  final yc = (a1 * y1 + a2 * y2) / area;

  final i1 = s.flangeWidthMm * math.pow(s.flangeThicknessMm, 3) / 12 +
      a1 * math.pow(yc - y1, 2);
  final i2 = s.webWidthMm * math.pow(s.webDepthMm, 3) / 12 +
      a2 * math.pow(y2 - yc, 2);

  return SectionProperties(
    areaMm2: area,
    centroidFromTopMm: yc,
    centroidFromLeftMm: s.flangeWidthMm / 2,
    inertiaAboutXMm4: i1 + i2,
    inertiaAboutYMm4:
        s.flangeThicknessMm * math.pow(s.flangeWidthMm, 3) / 12 +
        s.webDepthMm * math.pow(s.webWidthMm, 3) / 12,
    rectangleInertiaMm4: s.webWidthMm * math.pow(s.overallDepthMm, 3) / 12,
  );
}

/// The properties of an L section: the vertical leg, plus the horizontal leg's
/// part beyond the vertical one, so the corner is counted once.
SectionProperties lSectionProperties(LSection s) {
  final a1 = s.verticalThicknessMm * s.verticalDepthMm;
  final a2 =
      (s.horizontalWidthMm - s.verticalThicknessMm) * s.horizontalThicknessMm;
  final y1 = s.verticalDepthMm / 2;
  final y2 = s.horizontalThicknessMm / 2;
  final x1 = s.verticalThicknessMm / 2;
  final x2 =
      s.verticalThicknessMm + (s.horizontalWidthMm - s.verticalThicknessMm) / 2;
  final area = a1 + a2;
  final yc = (a1 * y1 + a2 * y2) / area;
  final xc = (a1 * x1 + a2 * x2) / area;

  final ix = s.verticalThicknessMm * math.pow(s.verticalDepthMm, 3) / 12 +
      a1 * math.pow(yc - y1, 2) +
      (s.horizontalWidthMm - s.verticalThicknessMm) *
          math.pow(s.horizontalThicknessMm, 3) /
          12 +
      a2 * math.pow(y2 - yc, 2);
  final iy = s.verticalDepthMm * math.pow(s.verticalThicknessMm, 3) / 12 +
      a1 * math.pow(xc - x1, 2) +
      s.horizontalThicknessMm *
          math.pow(s.horizontalWidthMm - s.verticalThicknessMm, 3) /
          12 +
      a2 * math.pow(x2 - xc, 2);

  return SectionProperties(
    areaMm2: area,
    centroidFromTopMm: yc,
    centroidFromLeftMm: xc,
    inertiaAboutXMm4: ix,
    inertiaAboutYMm4: iy,
    rectangleInertiaMm4:
        s.verticalThicknessMm * math.pow(s.verticalDepthMm, 3) / 12,
  );
}
