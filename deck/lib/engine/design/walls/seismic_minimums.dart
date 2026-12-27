// The wall's shared clause numbers, in one place.
//
// These four are what the design engine reads: the thickness rule of 6-5-2-1-2
// and 6-8-3-2, the seismic minimums of 6-8-3-3, and 6-5's own steel floor from
// Table 6-14. They were carried inside a second, unused wall engine -
// `WallsEngine` - which also held a duplicate `WallInput`, a duplicate
// `WallThickness` caller and a full design nobody ran. The numbers are here on
// their own so the engine that runs is the only engine, and a constant that two
// files disagree about is impossible.
//
// Every constant below carries the page it was read on. Nothing here computes a
// design; these are the clause's numbers and the comparisons against them.

import 'dart:math' as math;

/// The wall's minimum thickness, 6-5-1 on printed p.6-58.
const double kWallMinThicknessMm = 120.0;

/// Table 6-13-a p.6-59: the short-wall slenderness limits.
const double kShortBraced = 15.0;
const double kShortUnbraced = 10.0;

/// Table 6-13-b p.6-59: the slender limits, 40 above 1 % steel and 45 at or
/// below it, and 30 unbraced.
const double kSlenderBracedHighSteel = 40.0;
const double kSlenderBracedLowSteel = 45.0;
const double kSlenderUnbraced = 30.0;

const double kGammaC = 1.5;
const double kGammaS = 1.15;

/// The sheet's clear cover for walls: cov_w = 25 mm, from AH10 = 41 =
/// cov_w + d_cs + d_c/2 with d_cs = 8 and d_c = 16.
const double kClearCover = 25.0;

// The seismic minimums of a shear wall, cl 6-8-3-3 printed p.6-91. One constant
// per printed number, so the sentence that prints a number and the comparison
// that uses it cannot drift apart.
const double kSeismicVerticalMinPct = 0.25; // 6-8-3-3-1 (أ)
const double kSeismicHorizontalMinPct = 0.25; // 6-8-3-3-2 (أ)
const double kSeismicMinBarMm = 10.0; // 6-8-3-3-1 (ب) و 6-8-3-3-2 (ب)
const double kSeismicMaxSpacingMm = 200.0; // 6-8-3-3-1 (ب) و 6-8-3-3-2 (ب)
const double kSeismicTieMinMm = 8.0; // 6-8-3-3-2 (ج)
const double kSeismicTieBarFraction = 0.25; // 6-8-3-3-2 (ج)
const int kSeismicTiePointsPerM2 = 4; // 6-8-3-3-2 (ج)
const double kSeismicTieTriggerPct = 1.0; // 6-8-3-3-2 (ج)

class WallThickness {
  const WallThickness({
    required this.gateMm,
    required this.floorMm,
    required this.seismic,
    required this.stated,
    required this.governing,
    required this.governingClause,
    required this.note,
  });

  /// 6-5-2-1-2-ج: the number the simplified method needs.
  final double gateMm;

  /// 6-8-3-2: the seismic floor on the critical-region thickness, or null when
  /// the wall was stated as not seismic and the floor does not apply.
  final double? floorMm;

  final bool seismic;

  /// False when nobody said whether the wall is part of the seismic system, so
  /// the floor was taken as a stand-in and the row has to say so.
  final bool stated;

  /// The thickness the wall has to reach, and which clause produced it.
  final double governing;
  final String governingClause;

  final String note;

  bool ok(double tMm) => tMm >= governing;
}

WallThickness wallThickness({
  required double tMm,
  required double? clearStoreyHeightMm,
  required double effectiveHeightMm,
  required double lengthMm,
  required bool? seismic,
  double minThicknessMm = kWallMinThicknessMm,
}) {
  final gate = math.max(
    minThicknessMm,
    0.04 * math.min(effectiveHeightMm, lengthMm),
  );
  final floor = clearStoreyHeightMm == null ? null : 0.1 * clearStoreyHeightMm;
  final applies = seismic != false;
  final floorApplies = applies && floor != null;
  final governing = floorApplies && floor > gate ? floor : gate;
  final governingClause = floorApplies && floor > gate
      ? '6-8-3-2 (hu/10)'
      : '6-5-2-1-2-ج';
  final stated = seismic != null;
  final String note;
  if (seismic == false) {
    note =
        'بند 6-8-3-2 مش واجب: الحائط متقال إنه مش جزء من النظام الإنشائي المقاوم '
        'للزلازل (6-8-3-1(ب))، فشرط السمك الوحيد هو بوابة الطريقة المبسطة '
        '6-5-2-1-2-ج: ${ar(gate.toStringAsFixed(0))} مم.';
  } else if (floor == null) {
    note =
        'بند 6-8-3-2 مش محسوب: محتاج الارتفاع الصافي للدور hu، والارتفاع اللي '
        'معه هو ارتفاع الحائط الكلي. الاتنين مش نفس الرقم — الورقة بتحفظ '
        'hw = ١٥٠٠٠ (كلي) وhu = ٢٨٠٠ (صافي) لنفس الحائط — ولو أخدت الحد على '
        'الكلي، حائط ١٥ متر يطلب سمك ١٫٥ متر. فالحد مش مطبوع لحد ما hu يتوفر، '
        'والبوابة ${ar(gate.toStringAsFixed(0))} مم هي شرط السمك الوحيد دلوقتي.';
  } else if (!stated) {
    note =
        'بند 6-8-3-2 مأخوذ كبديل: محدش قال إن الحائط جزء من النظام الزلزالي ولا '
        'لأ، فالحد الزلزالي ${ar(floor.toStringAsFixed(0))} مم (٠٫١ × الارتفاع '
        'الصافي ${ar(clearStoreyHeightMm!.toStringAsFixed(0))}) بيتطبّق بدل '
        'البوابة الأصغر. لو الحائط اتقال إنه مش زلزالي، بيرجع لبوابة 6-5-2-1-2-ج '
        '(${ar(gate.toStringAsFixed(0))} مم).';
  } else {
    note =
        'بند 6-8-3-2 واجب: الحائط جزء من النظام الزلزالي، فسمك المنطقة الحرجة '
        'ما يقلش عن ٠٫١ × الارتفاع الصافي للدور = ${ar(floor.toStringAsFixed(0))} '
        'مم، والطريقة المبسطة مسموحة من ${ar(gate.toStringAsFixed(0))} مم بس '
        '(6-5-2-1-2-ج).';
  }
  return WallThickness(
    gateMm: gate,
    floorMm: floorApplies ? floor : null,
    seismic: applies,
    stated: stated,
    governing: governing,
    governingClause: governingClause,
    note: note,
  );
}

/// The critical-region length of a ductile wall, with the cap the clause puts
/// on it.
/// The seismic minimum reinforcement of a shear wall: cl 6-8-3-3 «تسليح حوائط
/// القص» on printed p.6-91 (PDF 284, offset +193), with its three sub-clauses.
///
/// The numbers, as the page prints them:
///   6-8-3-3-1 (أ)  vertical distributed steel, both faces, ≥ 0.25 % of the
///                  section — «أدنى نسبة للتسليح الرأسي الكلى الموزع بالوجهين»
///   6-8-3-3-1 (ب)  vertical bar ≥ 10 mm, vertical spacing ≤ 200 mm
///   6-8-3-3-2 (أ)  horizontal distributed steel, total, ≥ 0.25 %
///   6-8-3-3-2 (ب)  horizontal bar ≥ 10 mm, horizontal spacing ≤ 200 mm
///   6-8-3-3-2 (ج)  when the vertical distributed steel is over 1 % of the
///                  section: closed ties not smaller than 8 mm or 0.25 of the
///                  vertical bar, whichever is larger, crossing the wall's
///                  thickness, at least 4 points per square metre
///   6-8-3-3-3 (أ)  concentrated vertical steel at every wall end, at corners
///                  and where walls intersect, per figure (6-43)
///   6-8-3-3-3 (د)  the concentrated bars' ties per 6-8-2-3-2
///
/// **This is a floor, and it is not a replacement for 6-5.** 6-8-3-1 (ب) on
/// printed 6-90 lets a seismic wall use the provisions of 6-5 only within the
/// limits of 6-8, so the wall is designed by 6-5 *and* carries these minimums,
/// and where the two ask for different amounts of steel the larger governs.
/// Dropping 6-5 because 6-8-3-3 exists would be the same error in the other
/// direction: a quarter of a per cent is far below what 6-5 usually asks, so in
/// most walls 6-5 governs and this changes nothing. The walls it does change
/// are the ones whose Table 6-14 row is below 0.25 % — with high-strength steel
/// that row is 0.15 % to 0.18 % — and those are exactly the walls a 6-5-only
/// check passes while the seismic clause refuses them.
///
/// Two of the numbers cannot be read off the section: a bar diameter and a
/// spacing are not fixed by a steel percentage. Those come in as optional
/// inputs and, when nobody has given them, the row says what it needs instead
/// of assuming 10 mm or 200 mm.
class WallSeismicMinimums {
  const WallSeismicMinimums({
    required this.acMm2,
    required this.verticalSeismicMm2,
    required this.vertical65Mm2,
    required this.verticalRequiredMm2,
    required this.verticalFromSeismic,
    required this.verticalProvidedMm2,
    required this.verticalOk,
    required this.verticalBarMm,
    required this.verticalSpacingMm,
    required this.verticalBarOk,
    required this.verticalSpacingOk,
    required this.horizontal65Pct,
    required this.horizontal65Mm2,
    required this.horizontalSeismicMm2,
    required this.horizontalRequiredMm2,
    required this.horizontalFromSeismic,
    required this.horizontalBarMm,
    required this.horizontalSpacingMm,
    required this.horizontalBarOk,
    required this.horizontalSpacingOk,
    required this.tieApplies,
    required this.tieTriggerMm2,
    required this.tieMinMm,
    required this.tieFromBar,
    required this.tiePointsPerM2,
  });

  /// The gross wall section the percentages are taken on, t × Lw, mm².
  final double acMm2;

  /// 6-8-3-3-1 (أ): the seismic floor itself, 0.25 % of [acMm2].
  final double verticalSeismicMm2;

  /// What 6-5 asks for the same steel, from the same clause the engine already
  /// computes (Table 6-14 p.6-62, or the 0.5 % floor on A_creq of 6-5-2-2).
  final double vertical65Mm2;

  /// The larger of the two, which is the number the wall has to meet.
  final double verticalRequiredMm2;

  /// True when the seismic floor is the one that governs, false when 6-5 is.
  final bool verticalFromSeismic;

  /// The steel the row's ρ gives, both faces together.
  final double verticalProvidedMm2;
  final bool verticalOk;

  /// 6-8-3-3-1 (ب): null until someone gives the bar, because a percentage does
  /// not fix a diameter or a spacing.
  final double? verticalBarMm;
  final double? verticalSpacingMm;
  final bool? verticalBarOk;
  final bool? verticalSpacingOk;

  /// 6-8-3-3-2 (أ): the horizontal requirement of 6-5-2-2 (0.30 % mild steel,
  /// 0.25 % high-strength) against the 0.25 % seismic floor.
  final double horizontal65Pct;
  final double horizontal65Mm2;
  final double horizontalSeismicMm2;
  final double horizontalRequiredMm2;
  final bool horizontalFromSeismic;

  /// 6-8-3-3-2 (ب).
  final double? horizontalBarMm;
  final double? horizontalSpacingMm;
  final bool? horizontalBarOk;
  final bool? horizontalSpacingOk;

  /// 6-8-3-3-2 (ج): the ties are required when the vertical distributed steel
  /// is over 1 % of the section, and 1 % of [acMm2] is where that line falls.
  final bool tieApplies;
  final double tieTriggerMm2;

  /// The tie diameter: 8 mm, or 0.25 of the vertical bar when that is larger.
  final double tieMinMm;

  /// True when the 0.25 d_b term is the one above 8 mm, so the row can say
  /// which of the two it printed.
  final bool tieFromBar;
  final int tiePointsPerM2;
}

/// The seismic minimums of a wall, and the governing comparison against 6-5.
///
/// [vertical65Mm2] and [horizontal65Pct] are the 6-5 numbers the caller has
/// already computed; this function does not recompute them, because two
/// computations of the same minimum would be two truths about one wall.
WallSeismicMinimums wallSeismicMinimums({
  required double acMm2,
  required double verticalProvidedMm2,
  required double vertical65Mm2,
  required double horizontal65Pct,
  double? verticalBarMm,
  double? verticalSpacingMm,
  double? horizontalBarMm,
  double? horizontalSpacingMm,
}) {
  final verticalSeismic = kSeismicVerticalMinPct / 100.0 * acMm2;
  final verticalRequired = math.max(vertical65Mm2, verticalSeismic);
  final horizontalSeismic = kSeismicHorizontalMinPct / 100.0 * acMm2;
  final horizontal65 = horizontal65Pct / 100.0 * acMm2;
  final horizontalRequired = math.max(horizontal65, horizontalSeismic);
  final tieTrigger = kSeismicTieTriggerPct / 100.0 * acMm2;
  final tieFromBar =
      verticalBarMm != null &&
      kSeismicTieBarFraction * verticalBarMm >
          kSeismicTieMinMm;
  return WallSeismicMinimums(
    acMm2: acMm2,
    verticalSeismicMm2: verticalSeismic,
    vertical65Mm2: vertical65Mm2,
    verticalRequiredMm2: verticalRequired,
    verticalFromSeismic: verticalSeismic > vertical65Mm2,
    verticalProvidedMm2: verticalProvidedMm2,
    verticalOk: verticalProvidedMm2 >= verticalRequired,
    verticalBarMm: verticalBarMm,
    verticalSpacingMm: verticalSpacingMm,
    verticalBarOk: verticalBarMm == null
        ? null
        : verticalBarMm >= kSeismicMinBarMm,
    verticalSpacingOk: verticalSpacingMm == null
        ? null
        : verticalSpacingMm <= kSeismicMaxSpacingMm,
    horizontal65Pct: horizontal65Pct,
    horizontal65Mm2: horizontal65,
    horizontalSeismicMm2: horizontalSeismic,
    horizontalRequiredMm2: horizontalRequired,
    horizontalFromSeismic: horizontalSeismic > horizontal65,
    horizontalBarMm: horizontalBarMm,
    horizontalSpacingMm: horizontalSpacingMm,
    horizontalBarOk: horizontalBarMm == null
        ? null
        : horizontalBarMm >= kSeismicMinBarMm,
    horizontalSpacingOk: horizontalSpacingMm == null
        ? null
        : horizontalSpacingMm <= kSeismicMaxSpacingMm,
    tieApplies: verticalProvidedMm2 > tieTrigger,
    tieTriggerMm2: tieTrigger,
    tieMinMm: tieFromBar
        ? kSeismicTieBarFraction * verticalBarMm
        : kSeismicTieMinMm,
    tieFromBar: tieFromBar,
    tiePointsPerM2: kSeismicTiePointsPerM2,
  );
}

/// What 6-5 asks for the wall's steel, in mm², with the case that decided it.
///
/// Table 6-14 has three cases, and which one applies is the state of the
/// section, not the sign of the moment. The stress at each face decides it: a
/// section in full tension, a section in full compression, or a section bent on
/// one face. Reading only the moment's sign put every wall on the third row,
/// and the first row asks for 0.80 per cent against its 0.25.
///
/// Two requirements on two different areas are kept apart, so a screen can say
/// which one governs: the table row is a percentage of the gross wall section
/// (Ac), and the 0.5 per cent floor of 6-5-2-2 is a percentage of A_creq, the
/// concrete area the axial capacity needs — which is what the walls sheet's own
/// As_min multiplies (0.005 × areq). Putting the floor on Ac instead would ask
/// for steel the sheet never asked for, and hiding the two behind one ratio
/// would print a percentage that belongs to neither area.
class SixFiveSteel {
  const SixFiveSteel({
    required this.ac,
    required this.caseRatio,
    required this.caseName,
    required this.aCreq,
    required this.asMinCase,
    required this.asMinFloor,
    required this.asMinTotalMm2,
    required this.floorGoverns,
    required this.axialFactor,
  });

  final double ac;
  final double caseRatio;
  final String caseName;
  final double aCreq;
  final double asMinCase;
  final double asMinFloor;
  final double asMinTotalMm2;
  final bool floorGoverns;
  final double axialFactor;
}

SixFiveSteel sixFiveSteel({
  required double t,
  required double lw,
  required double n,
  required double m,
  required double fcu,
  required double fy,
  required double k,
  required double hw,
}) {
  final ac = t * lw;
  final highStrength = fy >= 350.0;
  final zGross = t * lw * lw / 6.0; // mm3
  final sigmaAxial = n * 1000.0 / ac; // N/mm2, positive compression
  final sigmaBend = m.abs() * 1e6 / zGross;
  final sigmaOne = sigmaAxial - sigmaBend;
  final sigmaTwo = sigmaAxial + sigmaBend;
  final fullTension = sigmaOne <= 0 && sigmaTwo <= 0;
  final fullCompression = sigmaOne > 0 && sigmaTwo > 0;
  final double caseRatio;
  if (fullTension) {
    // 0.80 per cent for mild steel, 0.45 for high strength, both ways.
    caseRatio = highStrength ? 0.45 : 0.80;
  } else if (fullCompression) {
    caseRatio = 0.40;
  } else if (!highStrength) {
    caseRatio = 0.25;
  } else if (fcu <= 30.0) {
    caseRatio = 0.15;
  } else if (fcu >= 40.0) {
    caseRatio = 0.18;
  } else {
    caseRatio = 0.15 + 0.03 * (fcu - 30.0) / 10.0;
  }
  final caseName = fullTension
      ? 'the whole section in tension'
      : fullCompression
      ? 'the whole section in compression'
      : 'the section bent on one face';
  final slendernessRatio = k * hw / (32.0 * t);
  final axialFactor = 1.0 - slendernessRatio * slendernessRatio;
  final aCreq = n > 0
      ? n * 1000.0 / (0.8 * 0.35 * fcu * axialFactor)
      : 0.0; // mm2, eq 6-56 inverted for the area
  final asMinCase = caseRatio / 100.0 * ac;
  final asMinFloor = 0.5 / 100.0 * aCreq;
  return SixFiveSteel(
    ac: ac,
    caseRatio: caseRatio,
    caseName: caseName,
    aCreq: aCreq,
    asMinCase: asMinCase,
    asMinFloor: asMinFloor,
    asMinTotalMm2: math.max(asMinCase, asMinFloor),
    floorGoverns: asMinFloor >= asMinCase,
    axialFactor: axialFactor,
  );
}

/// The six rows of cl 6-8-3-3, one per requirement, each carrying its clause
/// and page. Kept beside the numbers so a screen cannot print a requirement
/// without the clause that asks it.
/// An Arabic-indic digit string, for the sentences these clauses print.
String ar(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

String fmt(double v, [int d = 1]) =>
    ar(v.toStringAsFixed(d)).replaceAll('.', '٫');
