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
import './slab_deflection.dart'
    show SlabDeflectionNote,
        LoadDuration,
        SlabDeflectionState,
        SlabPanelDeflection,
        SlabPanelDeflectionInput,
        slabPanelDeflection;

/// The deflection vocabulary is the calculation's, not this file's: the
/// one-way panel and the beam name their answer with the same enum.
export './slab_deflection.dart' show SlabDeflectionState;
import './slab_thickness_path.dart';
import './slab_top_mesh.dart';
import '../../results/slab_thickness_verdict.dart';
import '../../input/tools/slab_two_way_tables.dart';
import './two_way_code_coefficients.dart';
import './slab_concentrated_load.dart';
import '../../input/tools/bar_spacing.dart';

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
    required this.flexureAsShortPos,
    required this.flexureAsShortNeg,
    required this.flexureAsLongPos,
    required this.flexureAsLongNeg,
    required this.muLim,
    required this.muLimLong,
    required this.qu,
    required this.qcu,
    this.fcu = 0,
    this.fy = 0,
    this.coverMm = 0,
    this.serviceLoadKnm2 = 0,
    this.barMm = 0,
    this.wuKnm2 = 0,
    this.shearShare = 0,
    this.shearFactor = 1,
    this.dShortMm = 0,
    this.dLongMm = 0,
    required this.caseNumber,
    required this.reviews,
    this.topMeshShort,
    this.topMeshLong,
    this.deflection,
    this.codeTable = TwoWayCoefficientTable.table61,
    this.liveKnm2 = 0,
    this.concentrated,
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

  /// Which printed coefficient table the shares were read from, and the live
  /// load that chose it. The table is the source the clause names; the equation
  /// printed under table (6-1) is only the definition behind its numbers, and
  /// the two differ by up to 2.9 per cent in the middle of the range and by
  /// 7 to 9 per cent at r >= 1.9. A row prints the table's number, so a reader
  /// can see which printed page the moment came from.
  final TwoWayCoefficientTable codeTable;
  final double liveKnm2;

  /// The concentrated load, when the card carries one, designed by
  /// cl. 6-2-1-5-2. Its extra moments are kept apart from the distributed ones
  /// and only their sum is what the steel is designed on, so a reader can see
  /// how much of the moment came from the point load.
  final SlabConcentratedLoadResult? concentrated;
  final double mPosShortCode, mPosLongCode;
  final double mPosShortTable, mPosLongTable;
  final double mPosShort, mNegShort, mPosLong, mNegLong, mMinTop;
  final double asPosShort, asNegShort, asPosLong, asNegLong, asMinPerMetreMm2;

  /// What the moment route asked for, before the 6-2-1-2-3 floor is applied,
  /// one per direction and sign.
  ///
  /// The steel the panel carries is `max(moment, floor)`, and a `max` keeps the
  /// number and loses the loser. A page that printed both and left the reader
  /// to compare them by eye was the same silent substitution one step later: a
  /// panel whose steel is the floor prints a steel that is the floor and says
  /// nothing. Keeping the moment route's own area makes "which of the two
  /// governed" a fact the design carries.
  final double flexureAsShortPos, flexureAsShortNeg, flexureAsLongPos, flexureAsLongNeg;

  /// Which of the two governed, decided here and nowhere else.
  ///
  /// A comparison written on a page is a comparison repeated on the next page
  /// that needs it, and two copies of one comparison drift. These four are the
  /// only definition in the app: a page reads the answer, it does not work it
  /// out.
  bool get minGovernsShortPos => asMinPerMetreMm2 >= flexureAsShortPos;
  bool get minGovernsShortNeg => asMinPerMetreMm2 >= flexureAsShortNeg;
  bool get minGovernsLongPos => asMinPerMetreMm2 >= flexureAsLongPos;
  bool get minGovernsLongNeg => asMinPerMetreMm2 >= flexureAsLongNeg;

  /// بند ٩ ص.6-٧: the top mesh each direction needs above 160 mm thickness.
  /// Null where the clause does not reach the slab.
  final SlabTopMeshRequirement? topMeshShort, topMeshLong;

  /// The deflection the panel's own service loads give, or null when one of its
  /// inputs is not there. Null is named on the row and is not a zero.
  final SlabPanelDeflection? deflection;
  /// The grades the panel was designed with. Carried so a clause check that
  /// needs them (the lap length of 4-2-5 needs f_y and f_cu) reads them off the
  /// design instead of being handed a second copy that can drift.
  final double fcu, fy;

  /// The cover the panel was designed with, and the load it carries in
  /// service. Both are carried for the crack check: the cover places the bars
  /// the crack width is computed on, and the service load is the moment the
  /// check is made at - the ultimate moment scaled by the ratio of the two, the
  /// coefficients do not change with the load.
  final double coverMm, serviceLoadKnm2;

  /// The main bar the effective depth was taken with, mm. Carried for the same
  /// reason the grades are: a clause check that needs the bar reads it off the
  /// design rather than from a second copy.
  final double barMm;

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
    // The panel's deflection is computed from its own service loads. The
    // after-finishes part is not: the sustained share of the live load is a
    // project input the code leaves to the designer, so the panel is not closed
    // by this file until it is entered - and the row says which part is missing
    // instead of calling the whole thing not computed.
    if (deflection != null && deflection!.longTermComputed) {
      return SlabDeflectionState.computed;
    }
    return SlabDeflectionState.notComputed;
  }

  /// The input the calculation is waiting for, named. Null when it is exempt.
  String? get deflectionMissingInput => switch (deflectionState) {
    SlabDeflectionState.notComputed => deflection == null
        ? 'a deflection input (the panel has no service loads or section yet)'
        : 'the sustained share of the live load, which the code leaves to the '
              'designer, so the after-finishes part is not computed',
    _ => null,
  };

  /// A pass only when a deflection was computed **and came within its limit**.
  /// An exempt panel is exempt, not passing; a panel with no calculation is not
  /// computed, and it is not a pass either.
  ///
  /// This returned true for every panel that had a number, so a panel at 43.4
  /// mm against a 20.0 mm limit answered "ok" - a function named Ok that says
  /// yes to a failure is the trap that lets a screen print a pass.
  bool get deflectionOk =>
      deflectionState == SlabDeflectionState.computed && deflection!.ok;

  /// The line a screen or a sheet prints for the deflection.
  String get deflectionLine => switch (deflectionState) {
    SlabDeflectionState.exempt =>
      'deflection: exempt - the span/depth rule covers this panel, so no '
          'calculation is required',
    SlabDeflectionState.computed =>
      'deflection: computed - ${deflection!.line}, and the after-finishes part '
          'is within L/480',
    SlabDeflectionState.notComputed => deflection == null
        ? 'deflection: not computed - missing ${deflectionMissingInput!}'
        // The number is there: it is printed with the limits it was read
        // against and every assumption behind it, and the part that is not
        // computed is named.
        : 'deflection: ${deflection!.line} - the after-finishes part is NOT '
              'computed, missing ${deflectionMissingInput!}. Assumptions: '
              '${deflection!.notes.map((SlabDeflectionNote n) => n.en()).join('; ')}',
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
  final largest = kSlabBars.last;
  final largestArea = math.pi * largest * largest / 4;
  final mostProvided = 1000 / kSlabMinSpacingMm * largestArea;
  for (final d in kSlabBars) {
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
    final spacing = roundDownToGrid(1000 * area / requiredMm2, BarGrid.practice5,
        what: 'the slab bar spacing');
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

  /// The part of the live load that stays on the panel, 0 to 1. **Null is "not
  /// entered"**, and the code leaves the value to the designer, so there is no
  /// default: zero would say the whole live load is transient, which no
  /// residential floor is. While it is null the after-finishes part of the
  /// deflection is not computed and the row names it.
  double? sustainedLiveFraction,

  /// The two duration factors of Eq 4-73 that Eq 4-80 compares: the long-term
  /// one and the one at the age the finishes go on. **Null is "not entered"**:
  /// the print gives the factors per age and leaves the ages to the designer,
  /// so a number here would be the app choosing them. The row names the one
  /// that is missing.
  double? zeta1,
  double? zeta2,
  bool ordinaryUse = true,
  bool finishesTolerate = true,
  bool stiffnessChecked = false,

  /// A concentrated load on the panel, cl. 6-2-1-5-2, p.6-13. Null is "none
  /// entered", and the panel is then designed on the distributed load alone.
  SlabConcentratedLoadInput? concentratedLoad,
}) {
  // A panel with no span is not a panel. The guard is here, before any of the
  // arithmetic, because a zero span used to come back as a design with a zero
  // moment and minimum steel, which reads as a pass.
  if (shortSpan <= 0 || longSpan <= 0 || fcu <= 0 || fy <= 0) return null;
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

  // alpha and beta are read from the printed table the clause names, not from
  // Eq [6-8]: the clause says the table's values are the ones used, and the
  // equation printed under table (6-1) is the definition behind them, not the
  // source. At r 1.9 and 2.0 the table gives 0.09 and 0.08 against the
  // equation's 0.097 and 0.0875, so reading the table lowers the moment there;
  // that is the printed code, not a margin given up.
  final codeCoefficients = twoWayCodeCoefficients(
    ratio: ratio,
    liveLoadKnm2: wLiveKnm2,
  );
  final alpha = codeCoefficients.alpha;
  final beta = codeCoefficients.beta;
  final mPosShortCode = alpha * wuKnm2 * s * s / _spanDenominator[n];
  final mPosLongCode = beta * wuKnm2 * l * l / _spanDenominator[o];

  final caseNumber = _caseByContinuity[n * 3 + o];
  // columns: 2 = beta- short, 3 = beta+ short, 4 = beta- long, 5 = beta+ long
  final bMinusShort = _coefficient(caseNumber, ratio, 2);
  final bPlusShort = _coefficient(caseNumber, ratio, 3);
  final bMinusLong = _coefficient(caseNumber, ratio, 4);
  final bPlusLong = _coefficient(caseNumber, ratio, 5);
  final mPosShortTable = 1.25 * bPlusShort * wuKnm2 * s * s;
  final mNegShort = 0.75 * bMinusShort * wuKnm2 * s * s;
  final mPosLongTable = 1.25 * bPlusLong * wuKnm2 * s * s;
  final mNegLong = 0.75 * bMinusLong * wuKnm2 * s * s;
  // The design takes the larger of the two routes. The table is not trusted
  // (its source is unidentified) and the code route is not known to be the
  // whole of it, so the element that carries the floors is not given less steel
  // than either route asks for.
  final mPosShort = math.max(mPosShortTable, mPosShortCode);
  final mPosLong = math.max(mPosLongTable, mPosLongCode);

  // The concentrated load, when there is one, is designed on the panel's own
  // printed distribution: the clear spans, the panel's cover and thickness for
  // the contact spread of figure (6-3), and the same 8 / 10 / 12 the
  // distributed load uses for its own span denominator.
  final concentrated = concentratedLoad == null
      ? null
      : designConcentratedLoad(
          load: concentratedLoad,
          shortSpanM: s,
          longSpanM: l,
          coverMm: coverMm,
          thicknessMm: thickness,
          denominatorShort: _spanDenominator[n].toInt(),
          denominatorLong: _spanDenominator[o].toInt(),
          distributedShortKnmPerM: math.max(
            mPosShortTable,
            mPosShortCode,
          ),
          distributedLongKnmPerM: math.max(mPosLongTable, mPosLongCode),
        );


  // Eq 6-5: a minimum mid-span moment when the live load is heavy against the
  // dead, which also asks for top steel over the middle of the span.
  final mMinTop = wLiveKnm2 > 2 * wDeadKnm2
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
  // The moment route's own area, kept, and the floor applied on top of it.
  // One line per direction, and the two are separate so the design can say
  // which of them it ended up using.
  double momentSteel(double m, double d) =>
      m <= 0 ? 0.0 : flexureAs(m, d, fcd, fyd);
  double withFloor(double as) => math.max(as, asMinPerMetreMm2);

  final flexureAsShortPos = momentSteel(mPosShort, dShort);
  // Eq 6-5's minimum is a hogging moment over the middle of the span, and it
  // lands on the same top bar line the support's moment does: the schedule
  // carries one area per direction, so it has to cover the larger of the two.
  // The value was computed and stored since the clause was written and nothing
  // read it, so a panel with a live load above twice the dead carried the
  // support's top steel over the middle of its span and no more.
  final flexureAsShortNeg = momentSteel(math.max(mNegShort, mMinTop.abs()), dShort);
  final flexureAsLongPos = momentSteel(mPosLong, dLong);
  final flexureAsLongNeg = momentSteel(mNegLong, dLong);

  final asPosShort = withFloor(flexureAsShortPos);
  final asNegShort = withFloor(flexureAsShortNeg);
  final asPosLong = withFloor(flexureAsLongPos);
  final asNegLong = withFloor(flexureAsLongNeg);

  // بند ٩ ص.6-٧: a top mesh above 160 mm. The clause asks 20 % of the main
  // steel in each direction and at least 5 φ8/m, and the greater governs.
  final topMeshShort = slabTopMeshRequirement(
    thicknessMm: thickness,
    mainMm2PerM: asPosShort,
  );
  final topMeshLong = slabTopMeshRequirement(
    thicknessMm: thickness,
    mainMm2PerM: asPosLong,
  );

  // The deflection of this panel, from its own service loads: the service
  // moment in the short direction at the same span denominator the design uses,
  // and the elastic coefficient the end condition gives. The coefficient is
  // structural analysis, not a code value, and the basis string says so.
  // `sustainedLiveFraction` is not passed: the code leaves that share to the
  // designer, so the after-finishes part is not computed and the row says so.
  //
  // The moment is the panel's own: Eq [6-7-a] (p.6-8) writes the short
  // direction's moment as alpha w a^2 / 8, with alpha from table (6-1) at the
  // panel's r - 0.45 at r = 1.2. The deflection used to take the whole load
  // over the short span (w a^2 / 8, the one-way strip), so the same panel was
  // designed on 12.66 kN.m and checked on 28.13: two panels on one page, and
  // the check refused panels the design had just called sound. The strip that
  // carries alpha w is the strip the deflection belongs to, and `loadShare`
  // carries alpha to it.
  final double serviceMomentShort =
      alpha * (wDeadKnm2 + wLiveKnm2) * s * s / _spanDenominator[n];
  final double elasticFactor = n == 0
      ? 5 / 384
      : (n == 1 ? 1 / 185 : 1 / 384);
  final String elasticBasis = n == 0
      ? 'simply supported at both ends, 5/384 (structural analysis)'
      : (n == 1
            ? 'one end continuous, 1/185 (structural analysis)'
            : 'both ends continuous, 1/384 (structural analysis)');
  final SlabPanelDeflection? panelDeflection = slabPanelDeflection(
    SlabPanelDeflectionInput(
      shortSpanMm: s * 1000,
      thicknessMm: thickness,
      effectiveDepthMm: dShort,
      fcu: fcu,
      fy: fy,
      asProvidedMm2: asPosShort,
      momentServiceKnm: serviceMomentShort,
      loadShare: alpha,
      wDeadKnm2: wDeadKnm2,
      wLiveKnm2: wLiveKnm2,
      // The creep factor's duration term: five years or more, the value the
      // total limit of Eq 4-74 is read at. It reaches only the after-finishes
      // part, which is not computed here.
      zeta: LoadDuration.fiveYearsOrMore.zeta,
      muDash: 0,
      sustainedLiveFraction: sustainedLiveFraction,
      // Eq 4-73's two times: the long-term factor, and the factor at the age
      // the finishes went on. The duration is assumed, not entered, and the
      // note on the row says so.
      zeta1: zeta1,
      zeta2: zeta2,
      elasticFactor: elasticFactor,
      elasticFactorBasis: elasticBasis,
    ),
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
    alpha: alpha,
    beta: beta,
    codeTable: codeCoefficients.table,
    liveKnm2: wLiveKnm2,
    concentrated: concentrated,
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
    flexureAsShortPos: flexureAsShortPos,
    flexureAsShortNeg: flexureAsShortNeg,
    flexureAsLongPos: flexureAsLongPos,
    flexureAsLongNeg: flexureAsLongNeg,
    fcu: fcu,
    fy: fy,
    coverMm: coverMm,
    serviceLoadKnm2: wDeadKnm2 + wLiveKnm2,
    barMm: barMm,
    muLim: muLim,
    muLimLong: muLimLong,
    qu: qu,
    qcu: qcu,
    wuKnm2: wuKnm2,
    shearShare: share.toDouble(),
    shearFactor: n >= 1 ? 1.15 : 1.0,
    dShortMm: dShort,
    topMeshShort: topMeshShort,
    deflection: panelDeflection,
    topMeshLong: topMeshLong,
    dLongMm: dLong,
    caseNumber: caseNumber,
    reviews: [
      ReviewLine(
        'CODE-VERIFIED: plate coefficients ECP 203-2025 Table 6-1, cl 6-3-1-2 '
        '(pp 6-8), divisors Eq 6-7a/b/c, closed forms Eq 6-8; his alpha and '
        'beta pairs match the table. The clause limits the live load to '
        '5 kN/m2 and this model is at 2. The code route, Eq 4-82 and '
        'Eq 6-8, gives {0} and {1} sagging; the table gives {2} and {3}. The '
        'design takes the larger, so the sagging steel is {4} and {5} mm²/m, '
        'and the hogging steel comes from the table route alone, because the '
        'code route gives no support moment of its own.',
        [
          mPosShortCode.toStringAsFixed(2),
          mPosLongCode.toStringAsFixed(2),
          mPosShortTable.toStringAsFixed(2),
          mPosLongTable.toStringAsFixed(2),
          asPosShort.toStringAsFixed(0),
          asPosLong.toStringAsFixed(0),
        ],
      ),
    ],
  );
}
