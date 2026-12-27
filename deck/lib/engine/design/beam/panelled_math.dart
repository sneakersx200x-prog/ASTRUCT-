// The arithmetic the panelled-beam module stands on, kept in one file with no
// import but dart:math.
//
// Why it is a copy and not an import: the app's own versions live in
// slab_engine.dart and beam_engine.dart, and beam_engine.dart reaches l10n.dart
// through torsion_engine.dart, which reaches the Flutter application state. A
// module that will be carried into a clean engine cannot import that chain, so
// the three pieces it needs are restated here and a test compares them against
// the app's own on a grid of values - two sources that are compared rather than
// trusted, and a difference is a red test instead of a quiet drift.
//
// Nothing here is new engineering: every rule is the app's, with its clause.

import 'dart:math' as math;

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

/// The percentage of A_c the minimum steel of a beam is taken at, from the
/// clause's own table: 0.25 for mild steel, 0.15 for deformed steel at
/// f_cu <= 30, 0.18 at f_cu >= 40, and linear between. Copied from
/// beam_engine.dart.
double panelledMinSteelPercent(double fcu, {bool? mildSteel}) {
  if (mildSteel == null || mildSteel) return 0.25;
  if (fcu <= 30) return 0.15;
  if (fcu >= 40) return 0.18;
  return 0.15 + (fcu - 30) / 10 * (0.18 - 0.15);
}

/// A_c for the percentage floor: the web, b_w x h.
///
/// The last line of cl 4-2-1-2-4-ج p.4-10 is «مع ملاحظة أنه في حالة القطاعات
/// بشكل Τ أو Ι، يتم حساب الحد الأدنى لصلب التسليح باستخدام عرض الجذع» — in a T
/// or an I section the minimum steel is computed on the web width. So the
/// flange is not in this area, however wide the slab overhangs: on a 250 x 600
/// web with a 140 mm flange the difference is 150 000 mm2 against 290 000, and
/// the floor it sets is 375 mm2 against 725 - the clause's number against
/// nearly twice it on every beam in the building.
double panelledConcreteAreaMm2({
  required double widthMm,
  required double depthMm,
  double flangeWidthMm = 0,
  double flangeThicknessMm = 0,
}) {
  return widthMm * depthMm;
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

/// The minimum steel of cl 4-2-1-2-4-ج p.4-10, copied from beam_engine.dart's
/// beamAsMinMm2 with the same three parts:
///
///  1. mu_min = max(0.225 sqrt(f_cu)/f_y, 1.1/f_y) on b·d, the root over f_cu
///     alone (Eq 4-9).
///  2. where the computed ratio is below mu_min, the ratio taken is the
///     computed increased by 30 per cent of itself, and the result does not
///     exceed mu_min: at every f_cu and f_y this app designs for the cap binds
///     and the floor is mu_min·b·d.
///  3. the percentage floor of the clause's table, on A_c and not on b·d.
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
  final bd = widthMm * effectiveDepthMm;
  final muMin = panelledMaxOf2(0.225 * panelledSqrt(fcu) / fy, 1.1 / fy);
  final mu = bd <= 0 ? 0.0 : asFlexMm2 / bd;
  final ratio = mu < muMin ? panelledMinOf2(1.30 * mu, muMin) : muMin;
  final ratioFloorMm2 = ratio * bd;
  final acMm2 = panelledConcreteAreaMm2(
    widthMm: widthMm,
    depthMm: depthMm,
    flangeWidthMm: flangeWidthMm,
    flangeThicknessMm: flangeThicknessMm,
  );
  final percent = panelledMinSteelPercent(fcu, mildSteel: mildSteel);
  final percentFloorMm2 = percent / 100 * acMm2;
  final ratioGoverns = ratioFloorMm2 >= percentFloorMm2;
  final mm2 = ratioGoverns ? ratioFloorMm2 : percentFloorMm2;
  final steelWord = mildSteel == null
      ? 'steel not said, so the mild 0.25 percent stands in for it'
      : mildSteel
      ? 'mild steel, 0.25 percent'
      : 'deformed steel, $percent percent at f_cu $fcu';
  return PanelledMinSteel(
    mm2: mm2,
    ratioFloorMm2: ratioFloorMm2,
    percentFloorMm2: percentFloorMm2,
    muMin: muMin,
    governing: ratioGoverns ? 'mu_min b d' : 'percentage of A_c',
    note:
        'cl ٤-٢-١-٢-٤-ج p.4-10: ${mm2.toStringAsFixed(0)} mm2, set by '
        '${ratioGoverns ? "mu_min b d" : "the percentage of A_c"}, $steelWord',
  );
}

/// Kept so a caller that needs pi does not import dart:math itself.
const double panelledPi = math.pi;
