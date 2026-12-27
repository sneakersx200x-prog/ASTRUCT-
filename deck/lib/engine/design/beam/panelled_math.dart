// The arithmetic the panelled-beam module stands on.
//
// This file used to restate the app's own rules on the argument that
// beam_engine.dart reached the Flutter application state through
// torsion_engine.dart, so a clean module could not import it. That is no longer
// true - torsion_engine imports dart:math and bar_spacing and nothing else - so
// the copies of the minimum-steel clause are gone and this file imports the one
// implementation. Two copies compared by a test still drift between the
// comparisons; one implementation cannot.

import 'dart:math' as math;

import 'beam_engine.dart';

/// The square root, by Newton's method, so the engine carries no dependency on
/// a platform maths library. Copied from slab_engine.dart.
double panelledSqrt(double v) {
  if (v <= 0) return 0;
  var g = v > 1 ? v / 2 : 1.0;
  for (var i = 0; i < 60; i++) {
    final n = 0.5 * (g + v / g);
    if ((n - g).abs() < 1e-12) return n;
    g = n;
  }
  return g;
}

double panelledMaxOf2(double a, double b) => a > b ? a : b;
double panelledMinOf2(double a, double b) => a < b ? a : b;

/// The steel a rectangular section needs for [momentKnm], by the parabolic
/// stress block: the compression block depth x from equilibrium, then
/// As = fcd b x / fyd. Copied from slab_engine.dart's flexureAs.
///
/// Infinity when the concrete is exhausted before the steel yields: the caller
/// refuses the section rather than designing it.
double panelledFlexureAs(
  double momentKnm,
  double d,
  double fcd,
  double fyd, {
  double b = 1000,
}) {
  if (momentKnm <= 0) return 0;
  final disc = d * d - 2 * momentKnm * 1e6 / (fcd * b);
  if (disc <= 0) return double.infinity;
  final x = d - panelledSqrt(disc);
  return fcd * b * x / fyd;
}


/// The minimum steel of a beam, cl 4-2-1-2-4-ج p.4-10, all three parts of it
/// kept separate so a caller can say which one governs.
class PanelledMinSteel {
  const PanelledMinSteel({
    required this.mm2,
    required this.ratioFloorMm2,
    required this.percentFloorMm2,
    required this.muMin,
    required this.governing,
    required this.note,
  });

  final double mm2;
  final double ratioFloorMm2;
  final double percentFloorMm2;
  final double muMin;

  /// 'mu_min b d' or 'percentage of A_c'.
  final String governing;

  /// The clause, the number and which part of it set it, in words for the row.
  final String note;
}

/// The minimum steel of cl 4-2-1-2-4-ج p.4-10.
///
/// This used to be a copy of beam_engine.dart's beamAsMinMm2, with the note
/// that beam_engine reached the application state through torsion_engine and a
/// clean module could not import it. That reason is no longer true - torsion
/// engine imports dart:math and bar_spacing and nothing else - so the copy is
/// gone and this calls the one implementation. Two copies of a clause are two
/// numbers waiting to disagree; the comment that justified them was worse than
/// no comment, because it stopped the next reader from asking.
PanelledMinSteel panelledAsMinMm2({
  required double widthMm,
  required double effectiveDepthMm,
  required double depthMm,
  required double fcu,
  required double fy,
  required double asFlexMm2,
  double flangeWidthMm = 0,
  double flangeThicknessMm = 0,
  bool? mildSteel,
}) {
  final BeamMinSteel r = beamAsMinMm2(
    widthMm: widthMm,
    effectiveDepthMm: effectiveDepthMm,
    depthMm: depthMm,
    fcu: fcu,
    fy: fy,
    asFlexMm2: asFlexMm2,
    flangeWidthMm: flangeWidthMm,
    flangeThicknessMm: flangeThicknessMm,
    mildSteel: mildSteel,
  );
  return PanelledMinSteel(
    mm2: r.mm2,
    ratioFloorMm2: r.ratioFloorMm2,
    percentFloorMm2: r.percentFloorMm2,
    muMin: r.muMin,
    governing: r.governing,
    note: r.note,
  );
}

/// Kept so a caller that needs pi does not import dart:math itself.
const double panelledPi = math.pi;
