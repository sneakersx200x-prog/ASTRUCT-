// ---------------------------------------------------------------------------
// Two-way solid slab: the panel is designed, not named.
//
// Two routes are computed and both are shown, because the workbook's own two
// disagree in standing:
//
// 1. The code route, ECP 203-2025: beta_p by Eq 4-82, then the moment shares
//    alpha and beta by Eq 6-8, with the span denominator 12/10/8 by end
//    continuity. Slabs!BW..BZ of the workbook carry exactly this.
// 2. The plate-coefficient route the workbook designs from (Slabs!X..AF): the
//    coefficients of جداول Tables rows 179..250, positive moments times
//    sl_kpos = 1.25, negative moments times sl_red = 0.75, both on the short
//    span squared. That table has no identified source in the code, which the
//    workbook itself records at Tables!A251; the table is ECP 203-2025 Table 6-1,
//    a REVIEW line and the code route is the one the app designs from.
//
// Thickness is the workbook's own solid-slab expression (Slabs!U):
//   t = a*(0.85 + fy/1600) / (15 + 25/(b/a) + 10*beta_p), a = short span.
// Pure Dart: no Flutter, no file.

import 'dart:math' as math;

import '../../input/tools/k_limits.dart';

import './slab_engine.dart' show flexureAs;
import './slab_thickness_path.dart';
import './slab_bar_size.dart';
import './slab_curtailment.dart';
import './slab_negative_reduction.dart';
import './slab_support_bottom_steel.dart';
import './slab_top_mesh.dart';
import '../../results/slab_thickness_verdict.dart';
import '../../input/tools/slab_two_way_tables.dart';
import '../../input/tools/bar_spacing.dart';
import '../../input/tools/slab_two_way_alpha_beta.dart';

/// Denominators for M+ by end continuity: simply supported, one end, both ends.
///
/// Eq 6-7-a/b/c, p. 6-8: Ms = α·w·a²/8 for a panel simply supported on its four
/// edges, /10 with one end continuous, /12 with both. The list read [12, 10, 8]
/// until now, which is those three values reversed: a simply supported panel was
/// given the smallest sagging moment of the three, a third under the clause's
/// own 8, and a panel continuous both ends the largest. The panel his sheet
/// pins is continuous one end, so its /10 was right and the reversal never
/// showed on it.
const List<double> _spanDenominator = [8, 10, 12];

/// The plate-coefficient line: what the page says, and the numbers this panel
/// took from it. One literal, so the clause harness tracks one promise and a
/// change to the sentence cannot leave half of it behind in the inventory.
const String kPlateCoefficientNote =
    'CODE-VERIFIED: the plate coefficients are ECP 203-2025 Table 6-1, clause 6-3-1-2 on printed p.6-8, and the continuity enters through the divisor of Eq [6-7a/b/c] - 8 for a span simply supported, 10 for continuous at one end, 12 for continuous at both - with Eq [6-8] as the closed form of the same two coefficients. The eleven alpha and beta pairs are the printed rows, read by ratio. The clause\'s limit is on the live load, not on the factored load: 5 kN/m2 against this model\'s {4}. The sagging moment is alpha w a^2 / {5} = {0} kN.m/m in the short direction and beta w b^2 / {6} = {1} kN.m/m in the long one, which is {2} and {3} mm2/m of bottom steel. The hogging moment over a support is the same magnitude from the same equation, multiplied by {7} where item 8 permits the reduction, and the top steel comes from it. No second coefficient table enters the design.';

/// The workbook's case number from its two continuity codes (Slabs!P):
/// CHOOSE(n*3+o+1, 1, 2, 5, 3, 4, 7, 6, 8, 9).
const List<int> _caseByContinuity = [1, 2, 5, 3, 4, 7, 6, 8, 9];

/// One line the sheet says about its own route: a key and the values that go in
/// it, never a finished sentence. A finished sentence cannot be translated - the
/// numbers inside it have to move with the words around them - and translating
/// one on the sheet breaks the moment the engine changes a word.
class ReviewLine {
  const ReviewLine(this.key, this.values);

  final String key;
  final List<String> values;
}

/// One moment against one limit, with the tolerance the sheet prints to.
bool flexureWithin(double momentKNm, double muLimKNm) =>
    momentKNm <= muLimKNm + 1e-9;

/// The scope of table (6-1), read off the table's own caption on printed p.6-8:
/// its coefficients are for a solid slab resting on beams under a uniform live
/// load of 5 kN/m2 or less. Above that the page does not cover the panel and
/// this build holds no alternative method, so the panel is refused with its
/// number instead of being designed on coefficients used outside their page.
String? tableScopeRefusal({required double wLiveKnm2}) {
  if (wLiveKnm2 <= 5.0 + 1e-9) return null;
  // A refusal that names the reason and not the way out leaves the engineer
  // holding it. The two things he can do are here, in his order: the load may
  // be wrong, and the method this build does not have is the other way.
  return 'table 6-1 on printed p.6-8 is limited to a live load of 5 kN/m2 and '
      'this panel is at ${wLiveKnm2.toStringAsFixed(1)} kN/m2, so the panel is '
      'not designed: reduce the live load if this one is not the real one, or '
      'analyse the panel by another method - this build does not have one';
}

/// The three answers a deflection can have. The third is not a boolean, and
/// collapsing it into one is how a check that was never run reads as a pass.
enum SlabDeflectionState { exempt, computed, notComputed }

class TwoWayDesign {
  const TwoWayDesign({
    required this.shortSpan,
    required this.longSpan,
    required this.ratio,
    required this.twoWay,
    required this.betaP,
    required this.continuousEdgeM,
    required this.perimeterM,
    required this.continuousEdgeCount,
    required this.thicknessRequired,
    required this.thickness,
    required this.thicknessPath,
    required this.ltRatio,
    required this.alpha,
    required this.beta,
    required this.mPosShortCode,
    required this.mPosLongCode,
    required this.mPosShortTable,
    required this.mPosLongTable,
    required this.mPosShort,
    required this.mNegShort,
    required this.mPosLong,
    required this.mNegLong,
    required this.mMinTop,
    required this.asPosShort,
    required this.asNegShort,
    required this.asPosLong,
    required this.asNegLong,
    required this.asMinPerMetreMm2,
    required this.muLim,
    required this.muLimLong,
    required this.qu,
    required this.qcu,
    this.wuKnm2 = 0,
    this.shearShare = 0,
    this.shearFactor = 1,
    this.dShortMm = 0,
    this.dLongMm = 0,
    required this.caseNumber,
    required this.reviews,
    this.topMeshShort,
    this.topMeshLong,
    this.supportBottomShort,
    this.supportBottomLong,
    this.curtailment,
    this.negativeReduction,
  });

  final double shortSpan, longSpan, ratio;
  final bool twoWay;
  final double betaP;

  /// The continuous edges' total length, the perimeter, and how many edges the
  /// two continuity codes add up to. beta_p is the first over the second, and a
  /// screen prints all three so the number can be checked by eye.
  final double continuousEdgeM;
  final double perimeterM;
  final int continuousEdgeCount;
  final double thicknessRequired, thickness;

  /// Which code path set the thickness, and why, if it fell back.
  final SlabThickness thicknessPath;

  /// The span/effective-depth ratio the thickness requirement implies, which is
  /// the code's own deflection control for a two-way slab: his sheet carries no
  /// separate deflection calculation, it takes the thickness from this ratio.
  final double ltRatio;
  final double alpha, beta;
  final double mPosShortCode, mPosLongCode;
  final double mPosShortTable, mPosLongTable;
  final double mPosShort, mNegShort, mPosLong, mNegLong, mMinTop;
  final double asPosShort, asNegShort, asPosLong, asNegLong, asMinPerMetreMm2;

  /// بند ٩ ص.٦-٧: the top mesh each direction needs above 160 mm thickness.
  /// Null where the clause does not reach the slab.
  final SlabTopMeshRequirement? topMeshShort, topMeshLong;

  /// بند ٥ of the same clause, in each direction: the bottom steel that reaches
  /// the support against a third of the mid-span positive. Every bottom bar
  /// this app schedules runs to both supports, so the two areas are equal here
  /// and the floor is met - the check is what stops a later cut from passing in
  /// silence.
  final SlabSupportBottomSteel? supportBottomShort, supportBottomLong;

  /// بند ٣ of the same clause: whether half the main steel may stop at a fifth
  /// of the clear span, and where that is. The bars this app draws are arranged
  /// on the moment curve, so the permission does not arise and none is taken -
  /// the rule is carried so the report can say that, rather than leaving the
  /// clause unmentioned.
  final SlabCurtailmentRule? curtailment;

  /// بند ٨ of the same clause: whether the support moments may take the sheet's
  /// 0.75 at all. It is carried so the report says which condition decided, and
  /// so a design that keeps the full moment says why.
  final SlabNegativeReduction? negativeReduction;
  final double muLim, muLimLong, qu, qcu;

  /// The factored load the shear stress was computed from, in kN/m², and the
  /// share of it that reaches the support. Printed on the report so the shear
  /// stress can be reproduced from numbers on the page.
  final double wuKnm2;
  final double shearShare;

  /// The 1.15 the shear expression applies when the panel is continuous, and
  /// the effective depth it divides by.
  final double shearFactor;
  final double dShortMm;

  /// The long direction's depth, one bar lower than the short direction's. The
  /// minimum-thickness guard tests this one, because it is the smallest depth
  /// the panel uses.
  final double dLongMm;
  final int caseNumber;

  /// What the sheet says about its own route, as a key and the numbers that go
  /// in it. It was one finished English sentence with six values pasted into
  /// it, and a sheet that translates a finished sentence breaks the moment the
  /// engine changes a word: the Arabic page printed it in English and laid out
  /// right to left, which put its words in the wrong order.
  final List<ReviewLine> reviews;

  /// The verdict comes from slabThicknessVerdict, not from a comparison written
  /// here: the screen, the PDF and the report all read this one answer.
  bool get thicknessOk => slabThicknessVerdict(
    thicknessMm: thickness,
    requiredMm: thicknessRequired,
    clause: thicknessPath.basis.isEmpty ? '6-2-1-3-2' : thicknessPath.basis,
  ).meets;

  /// What the deflection answer actually is: the span/depth rule exempts the
  /// panel, a deflection was computed, or it could not be computed and the
  /// screen has to name the input it is missing.
  ///
  /// The verdict used to be `thicknessOk`: a thickness rule passing was
  /// reported as a deflection passing, and no deflection was ever computed -
  /// while [slabPanelDeflection] sits in this same folder, complete, and is
  /// called by the stairs alone. A panel with no exemption and no calculation
  /// has no answer, and saying so is the only honest one.
  SlabDeflectionState get deflectionState {
    if (thicknessPath.skipDeflectionAvailable) {
      return SlabDeflectionState.exempt;
    }
    // This design carries no service moment (the app's slab did:
    // serviceMPosShort and its three siblings), so [slabPanelDeflection] has
    // nothing to read. That is the one input the calculation opens with, and it
    // is named below rather than left as a bare "not computed".
    return SlabDeflectionState.notComputed;
  }

  /// The input the calculation is waiting for, named. Null when it is exempt.
  String? get deflectionMissingInput =>
      deflectionState == SlabDeflectionState.notComputed
          ? 'the service moment (this design carries no service loads yet)'
          : null;

  /// A pass only when a deflection was computed and came within its limit. An
  /// exempt panel is exempt, not passing; a panel with no calculation is not
  /// computed, and it is not a pass either.
  bool get deflectionOk => deflectionState == SlabDeflectionState.computed;

  /// The line a screen or a sheet prints for the deflection.
  String get deflectionLine => switch (deflectionState) {
    SlabDeflectionState.exempt =>
      'deflection: exempt - the span/depth rule covers this panel, so no '
          'calculation is required',
    SlabDeflectionState.computed => 'deflection: computed, within its limit',
    SlabDeflectionState.notComputed =>
      'deflection: not computed - missing ${deflectionMissingInput!}',
  };
  /// Each direction is judged against its own section's limit. The long
  /// direction's steel sits below the short direction's, so its effective depth
  /// is one bar diameter smaller and its limit is lower - and the two used to
  /// be compared against one limit computed at the short direction's depth,
  /// which raised the long direction's limit by 16 to 20 per cent and let a
  /// section that cannot carry its hogging moment read as passing.
  bool get flexureOk =>
      [mPosShort, mNegShort, mPosShortCode].every(
        (m) => flexureWithin(m, muLim),
      ) &&
      [mPosLong, mNegLong, mPosLongCode].every((m) => flexureWithin(m, muLimLong));
  bool get shearOk => qu <= qcu;

  /// Steel weight per square metre from the required areas, the top steel
  /// counted at 0.4 of its area. This is what the section needs, not what the
  /// bars weigh: his sheet weighs the areas its chosen bars provide
  /// (Slabs!AU24 = ((BH + BJ) + 0.4*(BI + BK)) * 0.00785), which is larger
  /// because every bar rounds up. Use [steelWeightFromProvided] once a bar and
  /// spacing have been chosen.
  double get steelKgPerM2 =>
      (asPosShort + asNegShort * 0.4 + asPosLong + asNegLong * 0.4) *
      7850 /
      1e6;

  /// The four required areas, in the order the bars are listed.
  List<double> get requiredAreas => [
    asPosShort,
    asNegShort,
    asPosLong,
    asNegLong,
  ];

  /// The first area the schedule cannot provide at a buildable spacing, or null
  /// when every one of the four can be built.
  SlabBarChoice? get barRefusal {
    for (final r in requiredAreas) {
      final c = chooseBar(r);
      if (c.refused) return c;
    }
    return null;
  }

  /// The four bar lines the design calls for, chosen by the app. Empty when a
  /// panel cannot be reinforced within the clause's spacing - [barRefusal] then
  /// carries what it needs, what the spacing allows and the shortfall.
  List<BarLine> get bars => [
    for (final r in requiredAreas)
      if (chooseBar(r).line case final line?) line,
  ];

  /// The weight of the bars actually chosen, by his own expression.
  double get steelKgPerM2Provided {
    final b = bars;
    // A panel that cannot be reinforced has no bars to weigh: a zero here is
    // the honest answer to "what do the chosen bars weigh" when none was
    // chosen, and [barRefusal] is what says why.
    if (b.length < 4) return 0;
    return steelWeightFromProvided(
      shortSagging: b[0].providedMm2,
      shortHogging: b[1].providedMm2,
      longSagging: b[2].providedMm2,
      longHogging: b[3].providedMm2,
    );
  }

  /// His sheet's own weight expression, on the areas the chosen bars provide.
  static double steelWeightFromProvided({
    required double shortSagging,
    required double shortHogging,
    required double longSagging,
    required double longHogging,
  }) =>
      ((shortSagging + longSagging) + 0.4 * (shortHogging + longHogging)) *
      0.00785;
}

double _clamp(double v, double lo, double hi) =>
    v < lo ? lo : (v > hi ? hi : v);

/// One bar line: the diameter, the spacing and the area it provides per metre.
class BarLine {
  const BarLine({
    required this.diameter,
    required this.spacingMm,
    required this.providedMm2,
  });
  final double diameter;
  final double spacingMm;
  final double providedMm2;

  /// The way a bar is called on a drawing: 10 @ 180.
  String get call =>
      '${diameter.toStringAsFixed(0)} @ ${spacingMm.toStringAsFixed(0)}';
}

/// The widest bar spacing a slab may be called at: cl 6-2-1-2-3, 200 mm for the
/// main steel of a solid slab. It was written as a bare 250 in two places in
/// [chooseBar], which is the sheet's flexural limit for a different element and
/// was corrected on the sheet at build112; the engine had gone back to it.
const double kSlabMaxSpacingMm = 200;

/// The tightest spacing this app will call a slab bar at, mm. Below it the bar
/// is not buildable as a slab bar, and the design is refused rather than called.
const double kSlabMinSpacingMm = 75;

/// The diameters his schedule carries, smallest first.
const List<double> kSlabBars = [10, 12, 16];

/// The tension anchorage length, from his own workbook (أشكال الحديد Bars,
/// L39 and L40): a floor of 40 diameters and 300 mm, and a factor on the
/// diameter that tightens as the concrete weakens, 60 at fcu 20 down to 40 at
/// fcu 45 and above, times 1.3 for a top bar. No value here is from memory: the
/// ladder is his cells.
double anchorageLengthMm({
  required double barMm,
  required double fcu,
  bool top = false,
}) {
  final double k;
  if (fcu <= 20) {
    k = 60;
  } else if (fcu <= 25) {
    k = 55;
  } else if (fcu <= 30) {
    k = 50;
  } else if (fcu <= 35) {
    k = 45;
  } else if (fcu <= 40) {
    k = 42;
  } else {
    k = 40;
  }
  final base = math.max(40 * barMm, 300.0);
  final byGrade = (top ? 1.3 : 1.0) * k * barMm;
  return math.max(base, byGrade);
}

/// Picks the smallest code diameter that gives a spacing inside the code limits,
/// then the spacing at or below the required area. Nothing is assumed about his
/// own bar choice: this is the app choosing, and the number it prints is the one
/// the bars actually provide.
/// What a slab's steel can be, or why it cannot be put in.
///
/// [line] is the bar the app calls; null means the panel cannot be reinforced
/// within the spacing a slab bar may be called at, and then [maxProvidedMm2] is
/// the most any bar of the schedule provides at the tightest buildable spacing
/// and [shortfallMm2] is what the panel still needs on top of it.
///
/// This used to fall back to the largest bar at the tightest spacing and return
/// it as the design, which is a section that cannot be built and a row that says
/// nothing about it. A refusal carries the three numbers instead: what the panel
/// needs, what the spacing can give, and the difference.
class SlabBarChoice {
  const SlabBarChoice({
    required this.line,
    required this.requiredMm2,
    required this.maxProvidedMm2,
  });

  final BarLine? line;
  final double requiredMm2;
  final double maxProvidedMm2;

  bool get refused => line == null;

  double get shortfallMm2 => refused ? requiredMm2 - maxProvidedMm2 : 0;
}

/// The bar for [requiredMm2], or the refusal with its numbers.
SlabBarChoice chooseBar(double requiredMm2) {
  // بند ٨ of 6-2-1-2-3: a deformed bar below 8 mm is not a main bar this clause
  // allows, so the list the chooser walks is the list that clears the floor.
  // Today kSlabBars starts at 10 mm and nothing is filtered; the filter is here
  // so that an edit to that constant cannot put a 6 mm deformed bar in a slab.
  final bars = slabBarsAllowedByClause(
    diameters: kSlabBars,
    form: SlabBarForm.deformed,
  );
  if (bars.isEmpty) {
    throw StateError(
      'no bar in kSlabBars clears the item 8 floor for a deformed bar',
    );
  }
  final largest = bars.last;
  final largestArea = math.pi * largest * largest / 4;
  final mostProvided = 1000 / kSlabMinSpacingMm * largestArea;
  for (final d in bars) {
    final area = math.pi * d * d / 4;
    if (requiredMm2 <= 0)
      return SlabBarChoice(
        line: BarLine(
          diameter: d,
          spacingMm: kSlabMaxSpacingMm,
          providedMm2: 1000 / kSlabMaxSpacingMm * area,
        ),
        requiredMm2: requiredMm2,
        maxProvidedMm2: mostProvided,
      );
    // 5 mm: the workbook's own grid for a solid slab's bars - Slabs!BD24 is
    // FLOOR(MIN(200, abar_s*1000/AG24), 5). The app rounded to 25 here, which
    // is tighter than the sheet and so printed more steel than the sheet asks
    // for; the sheet is the source.
    final spacing = roundDownToGrid(1000 * area / requiredMm2, BarGrid.practice5);
    if (spacing < kSlabMinSpacingMm) continue;
    final s = math.min(spacing, kSlabMaxSpacingMm);
    return SlabBarChoice(
      line: BarLine(diameter: d, spacingMm: s, providedMm2: 1000 / s * area),
      requiredMm2: requiredMm2,
      maxProvidedMm2: mostProvided,
    );
  }
  // No bar of the schedule gives the area at a spacing a slab bar may be
  // called at. The largest at the tightest spacing is still carried, so the
  // refusal can print what the spacing allows against what is needed.
  return SlabBarChoice(
    line: null,
    requiredMm2: requiredMm2,
    maxProvidedMm2: mostProvided,
  );
}

/// Interpolates one coefficient of the plate table at [ratio] for [caseNumber].
double _coefficient(int caseNumber, double ratio, int column) {
  final r = kTwoWayRatios;
  var v = 1;
  for (var i = 0; i < r.length; i++) {
    if (r[i] <= ratio + 1e-12) v = i + 1;
  }
  v = v.clamp(1, r.length - 1);
  final lo = (caseNumber - 1) * 8 + (v - 1);
  final hi = lo + 1;
  final w = (ratio - r[v - 1]) / (r[v] - r[v - 1]);
  final a = kTwoWayCoefficients[lo][column];
  final b = kTwoWayCoefficients[hi][column];
  return a + w * (b - a);
}

TwoWayDesign? designTwoWaySolid({
  required double shortSpan,
  required double longSpan,
  required double wuKnm2,
  required double wDeadKnm2,
  required double wLiveKnm2,
  required double fcu,
  required double fy,
  required double coverMm,
  required double barMm,
  required int shortContinuity,
  required int longContinuity,
  double? thicknessOverrideMm,
  bool ordinaryUse = true,
  bool finishesTolerate = true,
  bool stiffnessChecked = false,
  // Not stated is NOT monolithic: the reduction is a permission, and a
  // permission nobody granted is not taken. The project states it.
  bool monolithic = false,

  /// The span the panel runs into at a support, in metres, when the caller
  /// knows it from the plan. Null when it does not: the curtailment row is then
  /// not computed, with that reason, rather than refused on a general sentence.
  double? adjacentSpanMm,
}) {
  // A panel with no span is not a panel. The guard is here, before any of the
  // arithmetic, because a zero span used to come back as a design with a zero
  // moment and minimum steel, which reads as a pass.
  if (shortSpan <= 0 || longSpan <= 0 || fcu <= 0 || fy <= 0) return null;
  // A live load past the table's caption puts the whole method outside its page.
  if (tableScopeRefusal(wLiveKnm2: wLiveKnm2) != null) return null;
  final s = shortSpan, l = longSpan;
  final ratio = l / s;
  final n = shortContinuity.clamp(0, 2);
  final o = longContinuity.clamp(0, 2);
  final fcd = 0.67 * fcu / 1.5;
  final fyd = fy / 1.15;

  // beta_p is the length of the panel's continuous edges over its perimeter,
  // as the page puts it (cl. 4-3-1-3-2, p. 4-66). It is the ratio of continuous
  // edge, not one minus it: inverted, a panel with no continuous edge came out
  // with beta_p 1, which is a fully continuous panel, and sized it thinner than
  // the code asks in exactly the case the code protects most.
  // The continuous edges, named: in the short direction a continuous edge runs
  // the long way (length l), and in the long direction it runs the short way
  // (length s). beta_p is their total over the perimeter, and both are carried
  // out so a screen can print where the number came from.
  final continuousEdgeM = n * l + o * s;
  final perimeterM = 2 * (s + l);
  final betaP = continuousEdgeM / perimeterM;
  // The thickness is a code path with conditions, not one formula applied to
  // every panel: Eq 4-82 while its conditions stand, the span/depth ratios of
  // 6-2-1-3-2 when one of them does not, and the row says which happened.
  final thicknessPath = slabThickness(
    shortMm: s * 1000,
    longMm: l * 1000,
    liveKnm2: wLiveKnm2,
    fy: fy,
    betaP: betaP,
    shortContinuity: n,
    ordinaryUse: ordinaryUse,
    finishesTolerate: finishesTolerate,
    stiffnessChecked: stiffnessChecked,
  );
  final thicknessRequired = math.max(100.0, thicknessPath.requiredMm);
  final thickness =
      thicknessOverrideMm ??
      math.max(120.0, (thicknessRequired / 10).ceilToDouble() * 10);

  // A thickness that leaves no effective depth is not a design either: the
  // smallest depth this panel uses is the long direction's, one bar below the
  // short direction's. Cover, bar and half a bar are 25 + 16 + 8 = 49 mm, so a
  // 45 mm slab has no concrete above the steel. Before this guard it came back
  // as a design with d = -4 mm and steel areas computed from it.
  final leastDepthMm = thickness - coverMm - barMm - barMm / 2;
  if (thickness <= 0 || leastDepthMm <= 0) return null;

  // Table (6-1) p.6-8: one alpha and one beta per ratio, and the continuity
  // enters through the divisor of Eq [6-7]. The printed rows are what the design
  // uses; Eq [6-8] answers only outside the table's range.
  final tableAlpha = twoWayAlphaFor(ratio);
  final tableBeta = twoWayBetaFor(ratio);
  final mPosShortCode = tableAlpha.value * wuKnm2 * s * s / _spanDenominator[n];
  final mPosLongCode = tableBeta.value * wuKnm2 * l * l / _spanDenominator[o];

  final caseNumber = _caseByContinuity[n * 3 + o];
  // columns: 2 = beta- short, 3 = beta+ short, 4 = beta- long, 5 = beta+ long
  final bPlusShort = _coefficient(caseNumber, ratio, 3);
  final bPlusLong = _coefficient(caseNumber, ratio, 5);
  // The support moments are the code's own, from table (6-1) p.6-8 and Eqs
  // [6-7b] and [6-7c]: the same magnitude as the span moment, taken negative at
  // the support the slab runs over, with the divisor set by how many ends are
  // continuous (10 for one, 12 for two). A span simply supported at both ends
  // has no support moment at all.
  //
  // Before this the support moments came from a nine-case coefficient table
  // whose source was never identified, and whose interior case - all four edges
  // continuous, the most restrained panel in the building - printed zero in its
  // negative column. Every interior panel therefore had no top steel by moment,
  // and the check that compares the top steel with the requirement could not
  // fail because the requirement was zero.
  final codeAlpha = twoWayAlphaFor(ratio);
  final codeBeta = twoWayBetaFor(ratio);
  final mPosShortTable = 1.25 * bPlusShort * wuKnm2 * s * s;
  // 6-2-1-2-3 item 8, printed p.6-6 (PDF 197, footer +191) - بند ٨ ص.٦-٦:
  // the workbook's 0.75 on the support moments is a reduction, and
  // a reduction needs the clause's two conditions - a live load over twice the
  // dead, and a slab cast monolithically with its beams. Before this the 0.75
  // was applied to every panel, which is less top steel than the section is
  // asked for wherever the conditions do not hold.
  final negativeReduction = slabNegativeReduction(
    liveKnm2: wLiveKnm2,
    deadKnm2: wDeadKnm2,
    monolithic: monolithic,
  );
  final negFactor = negativeReduction.factor;
  final mNegShort =
      n == 0 ? 0.0 : negFactor * codeAlpha.value * wuKnm2 * s * s / twoWayDivisor(n);
  final mPosLongTable = 1.25 * bPlusLong * wuKnm2 * s * s;
  final mNegLong =
      o == 0 ? 0.0 : negFactor * codeBeta.value * wuKnm2 * l * l / twoWayDivisor(o);
  // One route, the code's. The design used to take the larger of this and a
  // nine-case coefficient table multiplied by the workbook's 1.25 - a table
  // whose source was never identified, and which gave an interior panel 21.45
  // kN.m/m where table (6-1) gives 10.78. Taking the larger of a number with a
  // source and a number without one is not a safety margin; it is an unidentified
  // number deciding the steel. The old value is carried on the result for the
  // report, so the change is visible rather than silent.
  final mPosShort = mPosShortCode;
  final mPosLong = mPosLongCode;

  // Eq 6-5: a minimum mid-span moment when the live load is heavy against the
  // dead, which also asks for top steel over the middle of the span.
  // The mid-span negative of item 8, off the same decision as the support
  // moments: one clause, one set of conditions, one place they are read. Before
  // this the mid-span case carried its own copy of the live-over-dead test and
  // the support case carried none.
  final mMinTop = negativeReduction.allowed
      ? (wDeadKnm2 - wLiveKnm2 / 2) * s * s / 24
      : 0.0;

  final dShort = thickness - coverMm - barMm / 2;
  final dLong = thickness - coverMm - barMm - barMm / 2;
  // 6-2-1-2-3, p. 6-6: two floors on the main-direction steel, both ratios of
  // the gross section Ac = 1000 t, not of the effective depth. The page prints
  // 0.6/f_y as a closed formula (there is no interpolation over f_y) and a
  // second floor by steel type; the larger governs. One function for every slab
  // in the app: minimumSlabSteelPerMeterMm2 in k_limits.dart, so this engine and
  // the ribbed topping cannot end up with two different floors.
  //
  // The class comes from the grade. A grade the clause does not sort (between
  // 280 and 360) has no class, and the function then applies the mild floor -
  // the larger one - and slabSteelClassAssumed says it did.
  //
  // The null case is unreachable here: designTwoWaySolid has already refused
  // fcu <= 0, fy <= 0 and a thickness that leaves no effective depth.
  final asMinPerMetreMm2 = minimumSlabSteelPerMeterMm2(
    thicknessMm: thickness,
    fy: fy,
    fcu: fcu,
    steelClass: slabSteelClassForFy(fy),
  )!;
  double steel(double m, double d) =>
      m <= 0 ? 0.0 : math.max(flexureAs(m, d, fcd, fyd), asMinPerMetreMm2);

  final asPosShort = steel(mPosShort, dShort);
  final asNegShort = steel(mNegShort, dShort);
  final asPosLong = steel(mPosLong, dLong);
  final asNegLong = steel(mNegLong, dLong);

  // بند ٩ ص.٦-٧ sits in 6-2-1-2-3, the reinforcement section of the ONE-WAY
  // slab: a top mesh above 160 mm, not less than 20 % of the main steel in each
  // direction and at least 5 φ8/m, the greater governing. A two-way slab
  // reaches it by reference, not by its own section: 6-2-1-3-4 (ص.٦-٩) has
  // only items أ and ب, and أ ends «وبالنسبة للاشتراطات الأخرى للتسليح يرجع
  // للبند (6-2-1-2-3)».
  final curtailment = slabCurtailmentRule(
    clearSpanMm: s * 1000,
    // «ربع أكبر البحرين» - a quarter of the larger of the two spans, the
    // panel's own and the one it runs into. With no neighbour stated the
    // panel's own larger span stands in, and the row says the neighbour is not
    // known.
    largerSpanMm: adjacentSpanMm != null && adjacentSpanMm > s * 1000
        ? adjacentSpanMm
        : (s > l ? s : l) * 1000,
    // The span the panel runs into, when the caller knows it: a panel in a line
    // has its neighbour's span from the plan, and the clause's first condition
    // is a comparison between them. Null only when the caller cannot say, and
    // then the row is not computed rather than refused.
    spansWithinTolerance: adjacentSpanMm == null
        ? null
        : slabSpansWithinCurtailmentTolerance(
            spanMm: s * 1000,
            adjacentSpanMm: adjacentSpanMm,
          ),
    ordinaryLoading: ordinaryUse,
    // The bars this app schedules are one line of the same diameter at one
    // spacing, so they are NOT laid to follow the moment curve - which is the
    // condition the clause's permission is written for. This was `true`, and
    // `true` meant "they follow the curve", so the permission could never
    // apply and half the main steel was never curtailed.
    barsFollowMomentCurve: false,
  );
  final supportBottomShort = slabSupportBottomSteel(
    midSpanPositiveMm2PerM: asPosShort,
    providedAtSupportMm2PerM: asPosShort,
  );
  final supportBottomLong = slabSupportBottomSteel(
    midSpanPositiveMm2PerM: asPosLong,
    providedAtSupportMm2PerM: asPosLong,
  );
  final topMeshShort = slabTopMeshRequirement(
    thicknessMm: thickness,
    mainMm2PerM: asPosShort,
  );
  final topMeshLong = slabTopMeshRequirement(
    thicknessMm: thickness,
    mainMm2PerM: asPosLong,
  );

  final muLim = kKlimFor(fy) * fcd * 1000 * dShort * dShort / 1e6;
  final muLimLong = kKlimFor(fy) * fcd * 1000 * dLong * dLong / 1e6;
  final share = math.pow(ratio, 4) / (1 + math.pow(ratio, 4));
  final qu =
      wuKnm2 * s / 2 * share * (n >= 1 ? 1.15 : 1.0) * 1000 / (1000 * dShort);
  // The limit the check uses is the limit the page prints: 0.16 sqrt(fcu/gamma_c)
  // for a solid slab, in the failing case as well. The old halving to 0.12 when
  // the demand exceeded it showed a limit the clause does not state.
  final qcu = 0.16 * math.sqrt(fcu / 1.5);

  return TwoWayDesign(
    shortSpan: s,
    longSpan: l,
    ratio: ratio,
    // cl 4-3-1-3: a panel is two-way while the long span does not exceed twice
    // the short one, so a panel at exactly 2.0 is designed as two-way. The
    // comparison used to be a strict `<`, which put a 2.0 panel on the one-way
    // path and made the method depend on the boundary rather than on the clause.
    twoWay: ratio <= 2.0,
    betaP: betaP,
    continuousEdgeM: continuousEdgeM,
    perimeterM: perimeterM,
    continuousEdgeCount: n + o,
    thicknessRequired: thicknessRequired,
    thickness: thickness,
    thicknessPath: thicknessPath,
    ltRatio: shortSpan * 1000 / thicknessRequired,
    alpha: tableAlpha.value,
    beta: tableBeta.value,
    mPosShortCode: mPosShortCode,
    mPosLongCode: mPosLongCode,
    mPosShortTable: mPosShortTable,
    mPosLongTable: mPosLongTable,
    mPosShort: mPosShort,
    mNegShort: mNegShort,
    mPosLong: mPosLong,
    mNegLong: mNegLong,
    mMinTop: mMinTop,
    asPosShort: asPosShort,
    asNegShort: asNegShort,
    asPosLong: asPosLong,
    asNegLong: asNegLong,
    asMinPerMetreMm2: asMinPerMetreMm2,
    muLim: muLim,
    muLimLong: muLimLong,
    qu: qu,
    qcu: qcu,
    wuKnm2: wuKnm2,
    shearShare: share.toDouble(),
    shearFactor: n >= 1 ? 1.15 : 1.0,
    dShortMm: dShort,
    curtailment: curtailment,
    negativeReduction: negativeReduction,
    supportBottomShort: supportBottomShort,
    supportBottomLong: supportBottomLong,
    topMeshShort: topMeshShort,
    topMeshLong: topMeshLong,
    dLongMm: dLong,
    caseNumber: caseNumber,
    reviews: [
      ReviewLine(kPlateCoefficientNote, <String>[
        mPosShort.toStringAsFixed(2),
        mPosLong.toStringAsFixed(2),
        asPosShort.toStringAsFixed(0),
        asPosLong.toStringAsFixed(0),
        wLiveKnm2.toStringAsFixed(1),
        _spanDenominator[n].toStringAsFixed(0),
        _spanDenominator[o].toStringAsFixed(0),
        negFactor.toStringAsFixed(2),
      ]),
    ],
  );
}
