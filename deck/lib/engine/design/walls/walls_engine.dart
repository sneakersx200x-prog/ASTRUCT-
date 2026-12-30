// Walls design engine — ECP 203/2025, the wall chapter (6-5) with the column
// clauses the wall chapter borrows from.
//
// Runs the 15 guide steps in code order and returns one value per step. A step
// that cannot be computed yet says so; it never returns a number it did not
// derive. `basis` says where the number came from:
//   code        - the clause itself, cited with its page
//   assumption  - the sheet's choice, which the code does not state
//   arithmetic  - a combination of code values (no separate clause)
//
// Pure Dart: no Flutter import, so it runs and is tested on its own.
import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';

import '../../input/covers/cover_table.dart'
    show CoverColumn, CoverRequirement, coverFromTable;
import '../../input/tools/crack_width.dart' show ExposureSection;
import './wall_bars.dart';
import './wall_clauses.dart';

enum StepBasis { code, assumption, arithmetic }

class StepValue {
  final String key;
  final bool computed;
  final String? value;
  final StepBasis? basis;
  final String? reason;
  const StepValue.computed(this.key, this.value, this.basis)
    : computed = true,
      reason = null;
  const StepValue.notComputed(this.key, this.reason)
    : computed = false,
      value = null,
      basis = null;
}

/// How the wall is held horizontally: by more than one horizontal support
/// (eq 6-54, distance Lf2) or by a single support wall (eq 6-55, distance Lf1).
enum Support { multiple, single }

/// The two thickness numbers a wall carries, and they are not one number.
///
/// **cl 6-5-2-1-2-ج (printed p.6-60)** is a gate on the simplified method: the
/// wall may use it only if its thickness is at least 0.04 of the lesser of the
/// effective height and the wall length, and never below 120 mm. That is a
/// condition on a method, not a floor on the dimension.
///
/// **cl 6-8-3-2 (printed p.6-90, PDF 283; figure 6-42 is on p.6-91)** is a floor on the
/// dimension: in the critical region the thickness may not be below one tenth
/// of the clear storey height. The workbook states the same rule and computes
/// it (Inputs!B496 hu/10, 280 mm for hu = 2800).
///
/// The two are nested, not side by side: cl 6-8-3-1(ب) says the provisions of 6-5
/// may be used only within the limits of 6-8, so a wall in the seismic system
/// has to satisfy both and the larger governs - while the gate keeps its own
/// meaning for a wall that is not seismic.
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
  double minThicknessMm = WallsEngine.minThickness,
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
        'بند 6-8-3-2 مش محسوب: محتاج الارتفاع الصافي للدور ⁦hu⁩، والارتفاع اللي '
        'معه هو ارتفاع الحائط الكلي. الاتنين مش نفس الرقم — الورقة بتحفظ '
        'hw = 15000 (كلي) و⁦hu⁩ = 2800 (صافي) لنفس الحائط — ولو أخدت الحد على '
        'الكلي، حائط 15 متر يطلب سمك 1٫5 متر. فالحد مش مطبوع لحد ما ⁦hu⁩ يتوفر، '
        'والبوابة ${ar(gate.toStringAsFixed(0))} مم هي شرط السمك الوحيد دلوقتي.';
  } else if (!stated) {
    note =
        'بند 6-8-3-2 مأخوذ كبديل: محدش قال إن الحائط جزء من النظام الزلزالي ولا '
        'لأ، فالحد الزلزالي ${ar(floor.toStringAsFixed(0))} مم (0٫1 × الارتفاع '
        'الصافي ${ar(clearStoreyHeightMm!.toStringAsFixed(0))}) بيتطبق بدل '
        'البوابة الأصغر. لو الحائط اتقال إنه مش زلزالي، بيرجع لبوابة 6-5-2-1-2-ج '
        '(${ar(gate.toStringAsFixed(0))} مم).';
  } else {
    note =
        'بند 6-8-3-2 واجب: الحائط جزء من النظام الزلزالي، فسمك المنطقة الحرجة '
        'ما يقلش عن 0٫1 × الارتفاع الصافي للدور = ${ar(floor.toStringAsFixed(0))} '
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
    required this.verticalTotalRequiredMm2,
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
  /// The TOTAL vertical steel the wall needs: the larger of the seismic floor
  /// and the 6-5 minimum, both of which are totals on Ac. The name says
  /// "total" because the number is not comparable with the distributed steel:
  /// reading a "required" of 2400 beside a distributed 1800 is a comparison of
  /// two different quantities, and it reads as a shortfall that is not there.
  final double verticalTotalRequiredMm2;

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
  final verticalSeismic = WallsEngine.seismicVerticalMinPct / 100.0 * acMm2;
  // The 6-5 minimum (6-5-2-2-1-1, p.6-61) is on the TOTAL vertical steel,
  // distributed plus concentrated, so it belongs to the total row and not to
  // this one: measuring the distributed steel alone against it was a unit
  // error, not severity.
  //
  // Both are totals on the same area, so the wall's requirement is the larger
  // of the two. Taking the seismic 0.25 alone printed 6-5's 2400 in the row and
  // then judged the wall against 1500: the number showed and did not govern,
  // which is worse than the number being absent.
  final verticalRequired = math.max(verticalSeismic, vertical65Mm2);
  final horizontalSeismic = WallsEngine.seismicHorizontalMinPct / 100.0 * acMm2;
  final horizontal65 = horizontal65Pct / 100.0 * acMm2;
  final horizontalRequired = math.max(horizontal65, horizontalSeismic);
  final tieTrigger = WallsEngine.seismicTieTriggerPct / 100.0 * acMm2;
  final tieFromBar =
      verticalBarMm != null &&
      WallsEngine.seismicTieBarFraction * verticalBarMm >
          WallsEngine.seismicTieMinMm;
  return WallSeismicMinimums(
    acMm2: acMm2,
    verticalSeismicMm2: verticalSeismic,
    vertical65Mm2: vertical65Mm2,
    verticalTotalRequiredMm2: verticalRequired,
    verticalFromSeismic: verticalSeismic > vertical65Mm2,
    verticalProvidedMm2: verticalProvidedMm2,
    // The row this flag belongs to is 6-8-3-3-1 (أ), so it judges the wall
    // against that floor and not against the larger total. [verticalTotalRequiredMm2]
    // is the wall's requirement, and the total row carries it.
    verticalOk: verticalProvidedMm2 >= verticalSeismic,
    verticalBarMm: verticalBarMm,
    verticalSpacingMm: verticalSpacingMm,
    verticalBarOk: verticalBarMm == null
        ? null
        : verticalBarMm >= WallsEngine.seismicMinBarMm,
    verticalSpacingOk: verticalSpacingMm == null
        ? null
        : verticalSpacingMm <= WallsEngine.seismicMaxSpacingMm,
    horizontal65Pct: horizontal65Pct,
    horizontal65Mm2: horizontal65,
    horizontalSeismicMm2: horizontalSeismic,
    horizontalRequiredMm2: horizontalRequired,
    horizontalFromSeismic: horizontalSeismic > horizontal65,
    horizontalBarMm: horizontalBarMm,
    horizontalSpacingMm: horizontalSpacingMm,
    horizontalBarOk: horizontalBarMm == null
        ? null
        : horizontalBarMm >= WallsEngine.seismicMinBarMm,
    horizontalSpacingOk: horizontalSpacingMm == null
        ? null
        : horizontalSpacingMm <= WallsEngine.seismicMaxSpacingMm,
    tieApplies: verticalProvidedMm2 > tieTrigger,
    tieTriggerMm2: tieTrigger,
    tieMinMm: tieFromBar
        ? WallsEngine.seismicTieBarFraction * verticalBarMm
        : WallsEngine.seismicTieMinMm,
    tieFromBar: tieFromBar,
    tiePointsPerM2: WallsEngine.seismicTiePointsPerM2,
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
/// The bending row carries a second requirement its own number does not: the
/// printed condition «بشرط ألا يقل المجموع عن ٠٫٤٠٪» (table 6-14, p.6-62). The
/// row's 0.25 per cent is the tension face, the condition is the total of both
/// faces, so they are two quantities on one row and both are held. Taking the
/// 0.25 as a total let a wall sit under the printed total, which is steel the
/// code asks for and the engine did not.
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
    required this.asMinTotal040Mm2,
    required this.asMinFloor,
    required this.asMinTotalMm2,
    required this.floorGoverns,
    required this.totalFloorGoverns,
    required this.axialFactor,
    required this.noLoad,
  });

  final double ac;
  final double caseRatio;
  final String caseName;
  final double aCreq;
  final double asMinCase;

  /// The total floor printed on the bending row of table 6-14, 0.40 per cent of
  /// Ac, and zero on the other two rows because their own ratio is already a
  /// total of both faces.
  final double asMinTotal040Mm2;

  final double asMinFloor;
  final double asMinTotalMm2;
  final bool floorGoverns;

  /// Whether the row's printed total floor, not the row's own ratio, is what
  /// sets the minimum. A screen can say which of the three asks for the steel.
  final bool totalFloorGoverns;
  final double axialFactor;

  /// Pu and M are both zero: the wall has not been loaded, so it has not been
  /// designed. It is not in tension - nothing is in tension - and it must not
  /// borrow a Table 6-14 row or a verdict from one.
  final bool noLoad;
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
  final noLoad = n == 0.0 && m == 0.0;
  final highStrength = fy >= 350.0;
  final zGross = t * lw * lw / 6.0; // mm3
  final sigmaAxial = n * 1000.0 / ac; // N/mm2, positive compression
  final sigmaBend = m.abs() * 1e6 / zGross;
  final sigmaOne = sigmaAxial - sigmaBend;
  final sigmaTwo = sigmaAxial + sigmaBend;
  final fullTension = sigmaOne <= 0 && sigmaTwo <= 0;
  final fullCompression = sigmaOne > 0 && sigmaTwo > 0;
  final bentOnOneFace = !fullTension && !fullCompression;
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
    // The interpolation is printed, not invented: 6-5-2-2-1 (ص.6-61) says
    // «تؤخذ النسبة من العلاقة الخطية للنسب السابقة في حالة 30 < f_cu < 40»,
    // between the 0.15 of f_cu <= 30 and the 0.18 of f_cu >= 40.
    caseRatio = 0.15 + 0.03 * (fcu - 30.0) / 10.0;
  }
  final caseName = noLoad
      ? 'no load on this wall, nothing is designed'
      : fullTension
      ? 'the whole section in tension'
      : fullCompression
      ? 'the whole section in compression'
      : 'the section bent on one face';
  final slendernessRatio = k * hw / (32.0 * t);
  final axialFactor = 1.0 - slendernessRatio * slendernessRatio;
  final aCreq = n > 0
      ? n * 1000.0 / (0.8 * 0.35 * fcu * axialFactor)
      : 0.0; // mm2, eq 6-56 inverted for the area
  // A_creq is the ENGINE'S choice, not a printed formula: 6-5-2-2-1 names «مساحة
  // القطاع الخرساني المطلوبة في التصميم A_creq» and does not say how it is
  // arrived at. Inverting 6-56 is one reading; taking the area the interaction
  // design needs is another, and the 0.50 % floor moves with it.
  final asMinCase = noLoad ? 0.0 : caseRatio / 100.0 * ac;
  // Rows 1 and 2 of table 6-14 are already «إجمالي الوجهين», so their ratio is
  // the total. Row 3's ratio is the tension face, and the 0.40 per cent on the
  // same row is the total, so both are held and the larger one sets the minimum.
  //
  // The 0.40 is printed inside the case cell of that row — «القطاع معرض لعزوم
  // انحناء (التسليح جهة الشد) بشرط ألا يقل المجموع عن ٠٫٤٠٪» — and the case
  // cell covers the whole row, all three steel columns. So the condition is
  // tied to the case, not to the grade: had it belonged to high-strength steel
  // it would sit in that column, beside the 0.15 and the 0.18, the way
  // 6-5-2-2-1 writes it. Table 6-14 p.6-62. A reader who finds this row
  // asking for more steel than the 0.25 he expected should not have to
  // re-derive it.
  final asMinTotal040Mm2 = (!noLoad && bentOnOneFace) ? 0.0040 * ac : 0.0;
  final asMinFloor = 0.5 / 100.0 * aCreq;
  final caseTotal = math.max(asMinCase, asMinTotal040Mm2);
  return SixFiveSteel(
    ac: ac,
    caseRatio: caseRatio,
    caseName: caseName,
    aCreq: aCreq,
    asMinCase: asMinCase,
    asMinTotal040Mm2: asMinTotal040Mm2,
    asMinFloor: asMinFloor,
    asMinTotalMm2: noLoad ? 0.0 : math.max(caseTotal, asMinFloor),
    floorGoverns: !noLoad && asMinFloor >= caseTotal,
    totalFloorGoverns: asMinTotal040Mm2 > asMinCase,
    axialFactor: axialFactor,
    noLoad: noLoad,
  );
}

/// The six rows of cl 6-8-3-3, one per requirement, each carrying its clause
/// and page. Kept beside the numbers so a screen cannot print a requirement
/// without the clause that asks it.
List<StepValue> seismicMinimumSteps(
  WallSeismicMinimums m, {
  required double rhoPct,
  required bool? seismicWall,
  WallBars? chosenBars,
}) {
  final out = <StepValue>[];
  // Whether the clause is required at all is a question about the wall, not
  // about the steel: cl 6-8-1 and 6-8-3-1 (ب) scope 6-8 to the seismic system.
  // A wall stated as not seismic still gets the numbers, and the row says they
  // are what the clause would ask.
  final scope = seismicWall == false
      ? ' · والحائط متقال إنه مش جزء من النظام المقاوم للزلازل (6-8-1)، فالبند مش واجب عليه والأرقام دي اللي كان هيطلبها'
      : '';

  // 6-8-3-3-1 (أ) — vertical distributed steel, and the governing comparison
  // against 6-5 in the same sentence, because the wall has to meet both.
  // This row measures the seismic floor alone; the 6-5 total is the total
  // row's, and the sentence below says where it sits. Its verdict is against
  // what it measures, so a wall that meets 0.25 % is not called failing here
  // for a clause this row does not carry.
  final vOk = m.verticalProvidedMm2 >= m.verticalSeismicMm2;
  final vShort = m.verticalSeismicMm2 - m.verticalProvidedMm2;
  out.add(
    StepValue.computed(
      'seismic_vertical',
      '6-8-3-3-1 (أ) ⁦p.6-91⁩: الرأسي الموزع الكلي على الوشين ≥ 0٫25٪ من المقطع '
          '${fmt(m.acMm2, 0)} مم² = ${fmt(m.verticalSeismicMm2, 0)} مم²'
          ' · ده الصف بحد الموزع لوحده؛ حد 6-5 (${fmt(m.vertical65Mm2, 0)} مم²) '
          'على التسليح الرأسي الكلي — موزع + مركز — ومكانه صف الإجمالي'
          ' = ${fmt(m.verticalTotalRequiredMm2, 0)} مم²'
          ' · والمدخل ${fmt(rhoPct, 2)}٪ يعني ${fmt(m.verticalProvidedMm2, 0)} مم² — '
          '${vOk ? "مقبول" : "مرفوض: ناقص ${fmt(vShort, 0)} مم²"}'
          '$scope',
      StepBasis.code,
    ),
  );

  // 6-8-3-3-1 (ب) — the bar and the spacing. The engine now chooses them from
  // the area, so a blank pair is no longer a gap in the design: the row prints
  // the arrangement the engine detailed, and the entered pair, when there is
  // one, is still what gets compared - a detail somebody typed is the wall's
  // detail and not the engine's to overwrite.
  final vb = m.verticalBarMm, vs = m.verticalSpacingMm;
  if (vb == null || vs == null) {
    final chosen = chosenBars?.vertical;
    if (chosen != null) {
      out.add(
        StepValue.computed(
          'seismic_vertical_bar',
          trf(
            '{8}: the arrangement in the vertical detail row, compared here - '
            'the bar {1} mm >= {2} mm and the spacing {3} mm <= {4} mm ({5}) - '
            '{6}{7}',
            [
              chosen.call,
              fmt(chosen.diameterMm, 0),
              fmt(chosen.minBarMm, 0),
              fmt(chosen.spacingMm, 0),
              fmt(chosen.maxSpacingMm, 0),
              chosen.maxSpacingClause,
              chosen.satisfiesDesign ? tr('accepted') : tr('refused'),
              seismicWall == false
                  ? trf(
                      ' · the wall is not seismic, so the ceiling that applies '
                      'is {1}, and {2} would have asked for {0} mm',
                      [
                        fmt(WallsEngine.seismicMaxSpacingMm, 0),
                        WallsEngine.verticalCeilingClause,
                        WallsEngine.verticalBarClause,
                      ],
                    )
                  : '',
              WallsEngine.verticalBarClause,
            ],
          ),
          StepBasis.code,
        ),
      );
    } else {
      out.add(
        const StepValue.notComputed(
          'seismic_vertical_bar',
          'محتاج: قطر الأسياخ الرأسية وتباعدها (مم) — 6-8-3-3-1 (ب) ⁦p.6-91⁩: القطر ≥ 10 مم '
              'والتباعد ≤ 200 مم. ونسبة التسليح لوحدها مش بتحدد لا قطر ولا تباعد.',
        ),
      );
    }
  } else {
    final ok = m.verticalBarOk! && m.verticalSpacingOk!;
    out.add(
      StepValue.computed(
        'seismic_vertical_bar',
        '6-8-3-3-1 (ب) \u2066p.6\u2069-91: القطر ${fmt(vb, 0)} مم ${m.verticalBarOk! ? "≥" : "أقل من"} 10 مم'
            ' · التباعد ${fmt(vs, 0)} مم ${m.verticalSpacingOk! ? "≤" : "أكبر من"} 200 مم'
            ' — ${ok ? "مقبول" : "مرفوض"}',
        StepBasis.code,
      ),
    );
  }

  // 6-8-3-3-2 (أ) — horizontal distributed steel. The sheet carries no column
  // for the horizontal steel provided, so this row is the requirement and says
  // which clause produced it; it is not a check against an entered area.
  out.add(
    StepValue.computed(
      'seismic_horizontal',
      '6-8-3-3-2 (أ) \u2066p.6\u2069-91: الأفقي الموزع الكلي ≥ 0٫25٪ من المقطع = ${fmt(m.horizontalSeismicMm2, 0)} مم²'
          ' · و6-5-2-2 طالب ${fmt(m.horizontal65Pct, 2)}٪ = ${fmt(m.horizontal65Mm2, 0)} مم²'
          ' · الحاكم: ${m.horizontalFromSeismic ? "الحد الزلزالي 6-8-3-3-2" : "بند 6-5-2-2"}'
          ' = ${fmt(m.horizontalRequiredMm2, 0)} مم²'
          ' · والشيت مفيهوش خانة للتسليح الأفقي المدخل، فالسطر بيقول المطلوب ومش بيقارنه بمدخل'
          '$scope',
      StepBasis.code,
    ),
  );

  // 6-8-3-3-2 (ب).
  final hb = m.horizontalBarMm, hs = m.horizontalSpacingMm;
  if (hb == null || hs == null) {
    final chosen = chosenBars?.horizontal;
    if (chosen != null) {
      out.add(
        StepValue.computed(
          'seismic_horizontal_bar',
          trf(
            '{7}: the arrangement in the horizontal detail row, compared here '
            '- the bar {1} mm >= {2} mm and the spacing {3} mm <= {4} mm ({5}) '
            '- {6}',
            [
              chosen.call,
              fmt(chosen.diameterMm, 0),
              fmt(chosen.minBarMm, 0),
              fmt(chosen.spacingMm, 0),
              fmt(chosen.maxSpacingMm, 0),
              chosen.maxSpacingClause,
              chosen.satisfiesDesign ? tr('accepted') : tr('refused'),
              WallsEngine.horizontalBarClause,
            ],
          ),
          StepBasis.code,
        ),
      );
    } else {
      out.add(
        const StepValue.notComputed(
          'seismic_horizontal_bar',
          'محتاج: قطر الأسياخ الأفقية وتباعدها (مم) — 6-8-3-3-2 (ب) ⁦p.6-91⁩: القطر ≥ 10 مم '
              'والتباعد ≤ 200 مم.',
        ),
      );
    }
  } else {
    final ok = m.horizontalBarOk! && m.horizontalSpacingOk!;
    out.add(
      StepValue.computed(
        'seismic_horizontal_bar',
        '6-8-3-3-2 (ب) \u2066p.6\u2069-91: القطر ${fmt(hb, 0)} مم ${m.horizontalBarOk! ? "≥" : "أقل من"} 10 مم'
            ' · التباعد ${fmt(hs, 0)} مم ${m.horizontalSpacingOk! ? "≤" : "أكبر من"} 200 مم'
            ' — ${ok ? "مقبول" : "مرفوض"}',
        StepBasis.code,
      ),
    );
  }

  // 6-8-3-3-2 (ج) — the ties, and the 1 % line that turns them on.
  if (!m.tieApplies) {
    out.add(
      StepValue.computed(
        'seismic_ties',
        '6-8-3-3-2 (ج) ⁦p.6-91⁩: كانتات الحباية مش واجبة — شرطها إن الرأسي الموزع يزيد عن 1٪ من المقطع، '
            'والمدخل ${fmt(rhoPct, 2)}٪ يعني ${fmt(m.verticalProvidedMm2, 0)} مم² مقابل 1٪ = '
            '${fmt(m.tieTriggerMm2, 0)} مم²'
            ' · ولو زاد: كانتون مغلق ≥ 8 مم أو 0٫25 من قطر السيخ الرأسي أيهما أكبر، مخترق لسمك الحائط، '
            'بواقع ${ar("${m.tiePointsPerM2}")} نقاط على الأقل في المتر المسطح'
            '$scope',
        StepBasis.code,
      ),
    );
  } else {
    final which = m.tieFromBar
        ? '0٫25 × قطر السيخ ${fmt(m.verticalBarMm!, 0)} = ${fmt(m.tieMinMm, 0)} مم، أكبر من 8 مم'
        : (m.verticalBarMm == null
              ? 'الحد 8 مم؛ و0٫25 × قطر السيخ مش معروف لأن القطر مش مدخل'
              : 'الحد 8 مم، و0٫25 × قطر السيخ ${fmt(WallsEngine.seismicTieBarFraction * m.verticalBarMm!, 1)} مم أقل منه');
    out.add(
      StepValue.computed(
        'seismic_ties',
        '6-8-3-3-2 (ج) \u2066p.6\u2069-91: واجبة — الرأسي الموزع ${fmt(rhoPct, 2)}٪ أكبر من 1٪ '
            '(${fmt(m.verticalProvidedMm2, 0)} > ${fmt(m.tieTriggerMm2, 0)} مم²)'
            ' · كانتون مغلق ≥ ${fmt(m.tieMinMm, 0)} مم (\u2066$which\u2069)'
            ' · مخترق لسمك الحائط بواقع ${ar("${m.tiePointsPerM2}")} نقاط على الأقل في المتر المسطح'
            '$scope',
        StepBasis.code,
      ),
    );
  }

  // 6-8-3-3-3 — the concentrated steel at the ends, the corners and the
  // intersections, and its ties. The clause prints no ratio and no diameter for
  // it: it points at figure (6-43). The engine does not place bars, and the
  // guide's input has no plan to read corners and intersections from, so this
  // row states the requirement and says what is not computed. Writing 12 mm
  // here would be a number with no page behind it.
  out.add(
    const StepValue.notComputed(
      'seismic_concentrated',
      'REVIEW: 6-8-3-3-3 (أ) ص.٦-٩١ بيطلب تركيز تسليح رأسي عند كل نهاية وعند الأركان وأماكن تقاطعات الحوائط حسب شكل (6-43). '
          'و(ب) القطر لا يقل عن ١٢ مم، و(ج) النسبة ٠٫٢٪ من مساحة القطاع الكلي جوه المنطقة الحرجة و٠٫١٪ برّاها — الرقمين مقروءين على نفس الصفحة والعدد بيتحسب منهما؛ ومحرك الحوائط بياخد التقاطعات من المخطط، والخطوات دي مفيهاش مخطط فبتسمّي الشرط ومش بتحسب أسياخ.',
    ),
  );

  // Item d of the same clause, on its own row.
  //
  // The concentrated bars are tied, and the tie's spacing is not on the part of
  // 6-8-2-3-2 that we hold. That is a finding about the print and not a silence
  // in the code - a concentrated bar with no tie buckles - so the row names the
  // page and the span that was read, and does not choose a spacing. A row that
  // says "not stated" without saying where it looked is the row this replaces.
  out.add(
    StepValue.notComputed(
      'seismic_concentrated_ties',
      trf(
        'cl 6-8-3-3-3 (d), p.6-91: the concentrated vertical bars are tied with '
        'stirrups that meet cl 6-8-2-3-2. Of that clause this app holds p.6-87 '
        '- read at 300 dpi, its own footer seen, printed page 6-87, PDF 280 - '
        'and the part read prints (a) the least side 300 mm and 0.40, (b) 20 '
        'd_b, (c) the sum of the columns\' moments at least 1.2 times the '
        'beams\'. It prints no tie spacing. So the spacing is NOT STATED IN THE '
        'PART OF THE PAGE WE HAVE, and a concentrated bar with no tie buckles: '
        'the rest of p.6-87 is where it would be, and this row will not choose '
        'a number the page does not carry.',
        const <String>[],
      ),
    ),
  );

  return out;
}

/// The guide's step list for a wall: what each clause asks and what the numbers
/// in front of you answer.
///
/// Read from the critical-region definition in the seismic chapter, printed
/// p.6-78 with figure 6-5, in the OCR index at PDF page 271: the length is not
/// less than the greater of one sixth of the wall's total height and the wall's
/// length, **and may not exceed twice the wall's length**.
///
/// The engine applied the first half and not the cap, so a long wall got a
/// critical region longer than the clause allows: 30000 long and 1000 thick
/// gave 5000 where the cap is 2000. The direction is conservative - a longer
/// critical region is more confinement steel, not less - but a rule the engine
/// states in its own row and does not apply is a defect of the same class as a
/// wrong citation, and the cap is applied here.
class CriticalRegion {
  const CriticalRegion({
    required this.lengthMm,
    required this.governedBy,
    required this.capped,
  });

  final double lengthMm;

  /// Which of the three numbers produced [lengthMm], named for the row: a
  /// number that comes out the same in two cases for two different reasons is a
  /// number the reader cannot check.
  final String governedBy;

  /// True when the cap was the limit that governed.
  final bool capped;
}

CriticalRegion criticalRegionLength({
  required double totalHeightMm,
  required double wallLengthMm,
}) {
  final sixth = totalHeightMm / 6.0;
  final cap = 2.0 * wallLengthMm;
  final withoutCap = sixth > wallLengthMm ? sixth : wallLengthMm;
  if (withoutCap > cap) {
    return CriticalRegion(
      lengthMm: cap,
      governedBy: 'سقف 2 × L_w',
      capped: true,
    );
  }
  return CriticalRegion(
    lengthMm: withoutCap,
    governedBy: sixth > wallLengthMm ? 'سدس الارتفاع h_w/6' : 'طول الحائط L_w',
    capped: false,
  );
}

/// The two minimum eccentricities cl 6-4-3 asks for, one per direction.
///
/// 6-4-3 is **borrowed from the columns chapter**: the walls chapter's own
/// clause, 6-5-3-3 p.6-63, is scoped by the sentence above 6-5-3-1 to walls
/// considered unreinforced, so a reinforced shear wall does not fall under it,
/// and the walls chapter gives no eccentricity floor for a reinforced wall.
///
/// The floor is 0.05 of the section dimension **in that direction**, never less
/// than 20 mm - so the thickness direction and the span direction carry
/// different numbers, and the engine had only the first.
(double, double) wallMinEccentricity({
  required double thicknessMm,
  required double wallLengthMm,
}) {
  final thickness = math.max(0.05 * thicknessMm, 20.0);
  final span = math.max(0.05 * wallLengthMm, 20.0);
  return (thickness, span);
}

class WallInput {
  final double t; // thickness, mm
  /// The wall's OWN height, mm - the clear height of the wall, which for a
  /// wall that takes the whole storey is also the storey's clear height and
  /// for a wall that takes part of it is not. It is the length the slenderness
  /// and the critical region are measured on. The storey's clear height is
  /// [huMm], and only that one may feed cl 6-8-3-2: a 3.0 m wall in a 3.6 m
  /// storey is checked against 360 mm, not against 300.
  final double hw;
  final double lw; // wall length, mm
  final double lf; // clear distance between horizontal supports, mm
  final bool braced; // laterally braced at the sides
  final Support support;
  final double n; // axial, kN
  final double m; // moment, kN.m
  final double rho; // vertical steel ratio, %
  final double fcu; // N/mm2
  final double fy; // N/mm2

  // The three inputs the walls sheet never had. All optional: absent means the
  // step says what it needs, never a default.
  final double? qU; // design shear, kN — from the analysis, no sheet column

  /// The clear storey height hu, mm. Null when it was not held, and then the
  /// seismic thickness floor is not computed - the wall's total height is not a
  /// stand-in for it, because a 15 m wall would then demand a 1.5 m thickness.
  final double? huMm;

  /// cl 6-8-3-1(ب), printed p.6-90: whether this wall is part of the
  /// seismic-resisting system. The clause says the provisions of 6-5 may be
  /// used only within the limits of 6-8.
  /// Null is nobody having said, and it is not false: false is someone having
  /// said the wall is not seismic. The two must not be told apart by the
  /// arithmetic, so null takes the seismic floor and the row says it did.
  final bool? seismicWall;
  /// The project's exposure section, جدول (٤-١١) p.4-68, whose cover
  /// جدول (٤-١٣) p.4-72 gives in the walls-and-solid-slabs column. It was an
  /// int 1..4 - a third four-valued axis beside the section and the chapter-2
  /// class - and the equal counts let a wrong one pass. Null is a project that
  /// has not chosen a section, and then no chapter-4 cover is claimed.
  final ExposureSection? exposureSection;
  final int? fireMin; // minutes, Table 2-29 p.2-41

  // The four numbers the seismic minimums of 6-8-3-3 need and a steel
  // percentage does not give: the bar diameter and the spacing of the
  // distributed steel, in each direction. Null means nobody has said, and the
  // row for that requirement says so instead of reading 10 mm or 200 mm into
  // the blank.
  final double? verticalBarMm; // 6-8-3-3-1 (ب)
  final double? verticalSpacingMm; // 6-8-3-3-1 (ب)
  final double? horizontalBarMm; // 6-8-3-3-2 (ب)
  final double? horizontalSpacingMm; // 6-8-3-3-2 (ب)

  // The tie beam of cl 6-8-3-7, printed p.6-93 with items on p.6-94. The beam
  // is a separate element from the wall and carries its own numbers: the clear
  // span, the total depth, and the diagonal steel the clause details. All
  // optional, because a blank one has to make the row ask for it - a default
  // span or depth would answer a question about a beam nobody described.
  final double? couplingClearSpanMm;
  final double? couplingTotalDepthMm;
  final int? couplingDiagonalBarsPerSet;
  final double? couplingDiagonalSetAreaMm2;
  final double? couplingDiagonalAngleDeg;
  final double? couplingBeamWidthMm;
  final double? couplingEffectiveDepthMm;

  /// The cover the wall is designed with, mm. Null when the project holds
  /// none.
  final double? coverMm;
  const WallInput({
    /// The cover the wall is designed with, mm, from the project's own number
    /// raised to جدول (٤-١٣). Null when the project holds none, and then the
    /// cover row says so instead of comparing against a constant.
    this.coverMm,
    required this.t,
    required this.hw,
    required this.lw,
    required this.lf,
    required this.braced,
    required this.support,
    required this.n,
    required this.m,
    required this.rho,
    required this.fcu,
    required this.fy,
    this.qU,
    this.exposureSection,
    this.fireMin,
    this.seismicWall,

    /// The clear storey height hu, mm - not the wall's total height. cl 6-8-3-2
    /// takes the thickness floor on the clear storey height in the critical
    /// region, while the critical-region *length* takes the wall's total height.
    /// They are two numbers and one field cannot carry both: the workbook keeps
    /// hw = 15000 (total) and hu = 2800 (clear) apart for the same wall.
    this.huMm,
    this.verticalBarMm,
    this.verticalSpacingMm,
    this.horizontalBarMm,
    this.horizontalSpacingMm,
    this.couplingClearSpanMm,
    this.couplingTotalDepthMm,
    this.couplingDiagonalBarsPerSet,
    this.couplingDiagonalSetAreaMm2,
    this.couplingDiagonalAngleDeg,
    this.couplingBeamWidthMm,
    this.couplingEffectiveDepthMm,
  });
}

String ar(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => '0123456789'[int.parse(m[0]!)]);

String fmt(double v, [int d = 1]) =>
    ar(v.toStringAsFixed(d)).replaceAll('.', '٫');

class WallsEngine {
  static const minThickness =
      120.0; // 6-5-1 general (a single clause, no sub-clauses, p.6-58), p.6-58
  static const shortBraced = 15.0; // Table 6-13-a, p.6-59
  static const shortUnbraced = 10.0; // Table 6-13-a, p.6-59
  static const slenderBracedHighSteel = 40.0; // Table 6-13-b, p.6-59, rho > 1%
  static const slenderBracedLowSteel = 45.0; // Table 6-13-b, p.6-59, rho <= 1%
  static const slenderUnbraced = 30.0; // Table 6-13-b, p.6-59

  static const gamC = 1.5; // γc — the sheet's gam_c
  static const gamS = 1.15; // γs
  // The sheet's clear cover for walls, cov_w: AH10 = 41 = cov_w + d_cs + d_c/2
  // with d_cs = 8 and d_c = 16, so cov_w = 25 mm. It is a transcription of the
  // sheet's own cell, not the project's cover: the cover rows compare the wall
  // it is designed with (WallInput.coverMm), and this constant is what the
  // sheet prints.
  static const sheetCoverMm = 25.0;

  // The seismic minimums of a shear wall, cl 6-8-3-3 printed p.6-91. One
  // constant per printed number, so the sentence that prints a number and the
  // comparison that uses it cannot drift apart.
  static const seismicVerticalMinPct = 0.25; // 6-8-3-3-1 (أ)
  static const seismicHorizontalMinPct = 0.25; // 6-8-3-3-2 (أ)
  static const seismicMinBarMm = 10.0; // 6-8-3-3-1 (ب) و 6-8-3-3-2 (ب)
  static const seismicMaxSpacingMm = 200.0; // 6-8-3-3-1 (ب) و 6-8-3-3-2 (ب)
  static const seismicTieMinMm = 8.0; // 6-8-3-3-2 (ج)
  static const seismicTieBarFraction = 0.25; // 6-8-3-3-2 (ج)
  static const seismicTiePointsPerM2 = 4; // 6-8-3-3-2 (ج)
  static const seismicTieTriggerPct = 1.0; // 6-8-3-3-2 (ج)

  /// The clause numbers the bar rows print, kept apart from the sentences those
  /// rows are built from: a sentence is translated and a clause number is not.
  static const verticalBarClause = '6-8-3-3-1-ب ⁦p.6-91⁩';
  static const horizontalBarClause = '6-8-3-3-2-ب ⁦p.6-91⁩';
  static const verticalCeilingClause = '6-5-2-2-1 p.6-61';

  /// k from eq 6-54-a/b/c (more than one horizontal support) or 6-55-a/b/c
  /// (a single support wall), pages 6-59 and 6-60.
  /// The amplification a ductile wall's design shear takes.
  ///
  /// One and a quarter, printed: cl 6-8-3-5-b on **printed 6-93, PDF 286** says
  /// the design shear forces of a ductile shear wall are determined on the
  /// basis that the tensile stress in the reinforcement equals 1.25 times the
  /// yield stress. The workbook's note carries the same 1.25 (Inputs!I500), so
  /// the page and the sheet agree.
  ///
  /// **The multiple is on the demand, not an amplification of a capacity**, and
  /// the clause does not say "multiply the elastic shear by 1.25": it defines a
  /// capacity-based design shear computed from the section. The flat multiplier
  /// is an approximation of that, it is the one the sheet uses, and the
  /// capacity-based computation from 1.25 f_y in the steel is the exact method -
  /// a refinement this engine has not built.
  ///
  /// The 1.25 elsewhere in chapter 6-8 is three other operations and must not be
  /// imported here: lambda = 1.25 for beam-column joints of adequate ductility
  /// (6-8-2-3, printed 6-85/6-86), M_pr = 1.25 times the section's maximum
  /// moment (figure 6-40, printed 6-96), and f_su/f_y = 1.25 as a ductility
  /// ratio on printed 6-80, which has nothing to do with shear at all.
  static const ductileAmplification = 1.25;

  /// The printed factor, named beside the one the engine takes so the two are
  /// one line apart. They are equal today; the constant stays so a future
  /// change to the engine's number cannot quietly pass for the printed one.
  static const ductileAmplificationPrinted = 1.25;

  static String get amplificationConflict =>
      ' · معامل تضخيم القص للحائط المطيل = '
      '${ar(ductileAmplification.toStringAsFixed(2)).replaceAll('.', '.')} — '
      'مطابق للمطبوع على ⁦p.6-102⁩ (إجهاد الشد في التسليح = 1٫25 × إجهاد '
      'الخضوع) وللورقة \u2066(شيت المدخلات I500)\u2069. الكود مش بيقول «اضرب القص '
      'المرن في 1٫25»: بيقول القص التصميمي بيتحدد على أساس إن شد التسليح '
      '1٫25 ⁦f_y⁩، وده قص قائم على السعة بيتحسب من المقطع. المعامل الثابت تقريب '
      'لده، وهو نفس اللي الورقة بتعمله؛ الحساب من 1٫25 ⁦f_y⁩ في التسليح هو '
      'الطريقة التامة ولسه مش مبني.';

  static double kFactor(WallInput i) {
    final r = i.hw / i.lf;
    if (i.support == Support.multiple) {
      if (r < 0.5) return 1.0;
      if (r <= 1.0) return 1.5 - r;
      return 1.0 / (1.0 + r * r);
    }
    if (r < 1.0) return 1.0;
    if (r <= 2.0) return 1.0 - 0.423 * (r - 1.0);
    return 1.0 / (1.0 + 0.5 * r * r);
  }

  /// Eq 6-65, printed p.6-92 (the heading reads 6-8-4-3 on paper): the shear
  /// a wall resists is the lesser of the concrete-plus-steel term and the cap
  /// 0.55 √(fcu/γc). The cap carries no αc - a wall with a large αc is limited
  /// by the cap, not by its own first term, and a version that multiplied the
  /// cap by αc would let every squat wall through at a resistance above the
  /// clause's ceiling, on the unsafe side.
  ///
  /// αc = 0.18 up to hw/lw = 1.5, 0.133 from 2.0, linear between (p.6-93).
  static ({
    double alphaC,
    double steelTerm,
    double firstTerm,
    double cap,
    double qMax,
    bool capped,
  })
  shear65(WallInput i, double aspect) => shear65Capacity(
    fcu: i.fcu,
    fy: i.fy,
    rhoPct: i.rho,
    aspect: aspect,
  );

  /// Eq 6-65 on plain numbers, so the design engine asks the same function the
  /// guide asks instead of writing a second version of the clause. Two copies
  /// of one equation are two truths about one wall.
  static ({
    double alphaC,
    double steelTerm,
    double firstTerm,
    double cap,
    double qMax,
    bool capped,
  })
  shear65Capacity({
    required double fcu,
    required double fy,
    required double rhoPct,
    required double aspect,
  }) {
    final alphaC = aspect <= 1.5
        ? 0.18
        : (aspect >= 2.0 ? 0.133 : 0.18 - 0.047 * (aspect - 1.5) / 0.5);
    final sq = math.sqrt(fcu / gamC);
    final steelTerm = rhoPct / 100.0 * fy / gamS; // μst · fy/γs
    final firstTerm = 0.9 * alphaC * sq + steelTerm;
    final cap = 0.55 * sq; // the cap is the plain concrete number, no αc
    final capped = firstTerm > cap;
    return (
      alphaC: alphaC,
      steelTerm: steelTerm,
      firstTerm: firstTerm,
      cap: cap,
      qMax: capped ? cap : firstTerm,
      capped: capped,
    );
  }

  static List<StepValue> run(WallInput i) {
    final out = <StepValue>[];
    // 6-5-3 is the chapter's other wall class: a wall with no vertical steel,
    // designed as plain concrete. This engine runs the reinforced class only,
    // the routes 6-5-2-1-1 and 6-5-2-1-2, so a zero steel ratio gets the class named
    // instead of being fed
    // into a reinforced-wall formula that then prints a number the class does
    // not have. The clause's own limits and its own minimum steel are its own;
    // they are not repeated here, because this engine has not read them.
    if (i.rho <= 0) {
      return [
        StepValue.notComputed(
          'vertical_steel',
          'REVIEW: الحائط من غير تسليح رأسي، فهو من فئة الحوائط غير المسلحة (خرسانة عادية) 6-5-3، '
              'والمحرك ده بيصمم الحائط المسلح بالبندين 6-5-2-1-1 و6-5-2-1-2 بس. '
              'الحدود والتسليح الأدنى وتخفيض القدرة بيرجعوا للبند 6-5-3 نفسه، '
              'ومفيش رقم هنا محسوب بالمسار المسلح، فالمراجعة هندسية.',
        ),
      ];
    }
    // Which row of Table 6-14 applies is the stress state of the section, and
    // with no axial and no moment at all there is no state to read. Saying so
    // is the only honest answer; the three rows differ by more than a factor
    // of three, so a default here is a wrong answer, not a cautious one.
    if (i.t <= 0 || i.lw <= 0 || (i.n == 0 && i.m == 0)) {
      return [
        StepValue.notComputed(
          'vertical_steel',
          'REVIEW: حالة القطاع (شد كلي، ضغط كلي، أو انحناء على وش واحد) مش معروفة. '
              'محتاج N و M مش صفر عشان إجهاد الوشين يتحسب، واللي بيحدد صف جدول 6-14. '
              'ب \u2066N\u2069 = ${fmt(i.n, 0)} \u2066kN\u2069 و\u2066M\u2069 = ${fmt(i.m, 0)} \u2066kN.m\u2069 مفيش حالة تتقرأ، ومفيش نسبة تسليح تتحسب.',
        ),
      ];
    }
    final k = kFactor(i);
    final he = k * i.hw; // effective height
    final lambda = he / i.t; // slenderness on the effective height

    // ١ — thickness, 6-5-1 general (a single clause, no sub-clauses, p.6-58) p.6-58
    out.add(
      StepValue.computed(
        't',
        '\u2066t\u2069 = ${fmt(i.t, 0)} مم — ${i.t >= minThickness ? "أكبر من أو يساوي" : "أقل من"} الحد الأدنى ${fmt(minThickness, 0)} مم \u2066(6-5-1 \u2066p.6\u2069-58)\u2069',
        StepBasis.code,
      ),
    );

    // ٢ — seismic wall type. 6-8-1-1 printed p.6-78 defines a shear wall by its
    // section, not by its height: the element whose length is five times its
    // thickness or more, and the ductile shear wall is the reinforced one. The
    // hw/lw >= 2 split below is this engine's own classification - no page was
    // found that prints it - and the row says so instead of putting a clause
    // number on it.
    final aspect = i.lw > 0 ? i.hw / i.lw : double.infinity;
    final ductile = aspect >= 2.0;
    out.add(
      StepValue.computed(
        'type',
        '${ductile ? "حائط ذو مطاولة" : "حائط قصير (low-rise)"} — \u2066hw/lw\u2069 = ${fmt(aspect, 2)} ${ductile ? "≥ 2" : "أقل من 2"} (تصنيف المحرك: مفيش بند بيطبع النسبة دي؛ 6-8-1-1 \u2066p.6\u2069-78 بيعرف الحائط بنسبة \u2066lw/t\u2069 ≥ 5) · «قصير» هنا نسبة \u2066hw/lw\u2069، ومش «حائط قصير» بتاع الشيت \u2066(\u2066R10\u2069)\u2069 اللي معناها λ أقل من 15 · المرتبط محتاج بيانات فتحات وكمرات رابطة',
        StepBasis.assumption,
      ),
    );

    // 3 — slenderness on the effective height, Tables 6-13-a/b p.6-59
    final limitShort = i.braced ? shortBraced : shortUnbraced;
    // Table 6-13-b p.6-59: braced with rho > 1% takes 40, braced with
    // rho <= 1% takes 45, unbraced takes 30.
    final limitSlender = i.braced
        ? (i.rho > 1.0 ? slenderBracedHighSteel : slenderBracedLowSteel)
        : slenderUnbraced;
    final isShort = lambda < limitShort;
    out.add(
      StepValue.computed(
        'slender',
        'λ\u2066t\u2069 = \u2066(k·H)\u2069 / \u2066t\u2069 = ${fmt(lambda)} — ${isShort ? "حائط قصير، أقل من الحد ${fmt(limitShort, 0)}" : "حائط نحيف: λ\u2066t\u2069 ≥ حد الحوائط القصيرة ${fmt(limitShort, 0)}، وحد الحوائط النحيفة ${fmt(limitSlender, 0)}"} \u2066(جدول 6-13-أ و6-13-ب \u2066p.6\u2069-59)\u2069',
        StepBasis.code,
      ),
    );

    // 4 — k, eq 6-54 / 6-55, p.6-59 و6-60
    out.add(
      StepValue.computed(
        'k',
        '\u2066k\u2069 = ${fmt(k, 2)} — من ${i.support == Support.multiple ? "6-54 (أكثر من دعامة)" : "6-55 (دعامة واحدة)"}، \u2066H\u2069 / \u2066Lf\u2069 = ${fmt(i.hw / i.lf, 2)}',
        StepBasis.code,
      ),
    );

    // The wall's own steel rules, 6-5-2-6 p.6-61 p.6-61 and Table 6-14 p.6-62.
    // They are needed by the method gate (٥) as well as by steps ٩ and ١٠.
    // The wall's own steel rules, 6-5-2-2-1-2 printed p.6-61 and Table 6-14
    // p.6-62. They are needed by the method gate (5) as well as by steps 9 and
    // 10, and they are computed once, in sixFiveSteel, because the design
    // engine asks the same question and the seismic row compares against it.
    final ac = i.t * i.lw; // gross wall section, mm2
    final highStrength = i.fy >= 350.0;
    final s65 = sixFiveSteel(
      t: i.t,
      lw: i.lw,
      n: i.n,
      m: i.m,
      fcu: i.fcu,
      fy: i.fy,
      k: k,
      hw: i.hw,
    );
    final caseRatio = s65.caseRatio;
    final caseName = s65.caseName;
    final aCreq = s65.aCreq;
    final asMinCase = s65.asMinCase;
    final asMinTotal040Mm2 = s65.asMinTotal040Mm2;
    final asMinFloor = s65.asMinFloor;
    final asMinTotalMm2 = s65.asMinTotalMm2;
    final floorGoverns = s65.floorGoverns;
    final axialFactor = s65.axialFactor;
    final asProvided = i.rho / 100.0 * ac;
    // 6-5-2-2-2 p.6-62: the horizontal ratio, 0.30 % for mild steel and 0.25 %
    // from fy 350. Needed by the bars below as well as by step 10, so it is
    // read once.
    final hRatio = highStrength ? 0.25 : 0.30;

    // The seismic minimums of 6-8-3-3 with the governing comparison against
    // 6-5, computed once here: steps 9 and 10 size the bars on them and 15ب
    // prints them. Two computations of one minimum would be two truths about
    // one wall.
    final mins = wallSeismicMinimums(
      acMm2: ac,
      verticalProvidedMm2: asProvided,
      vertical65Mm2: asMinTotalMm2,
      horizontal65Pct: hRatio,
      verticalBarMm: i.verticalBarMm,
      verticalSpacingMm: i.verticalSpacingMm,
      horizontalBarMm: i.horizontalBarMm,
      horizontalSpacingMm: i.horizontalSpacingMm,
    );

    // The bars the wall is detailed with, in each direction on its own area.
    //
    // The area a direction is sized on is the larger of what the clauses require
    // and what the entered ratio carries: the ratio is what every other row of
    // this wall reads - the shear's μst, the fire table's row, the 1 % line that
    // turns the ties on - so a bar under it would leave the wall's own rows
    // disagreeing with its own detail. Where the ratio is under the clause
    // minimum the minimum is what the bars carry, which is the point: the
    // minimum is applied to the choice instead of being printed beside it.
    // The bars are the DISTRIBUTED steel, and the 6-5 minimum is on the total —
    // distributed plus the concentrated bars at the ends — so the bars are sized
    // on the seismic floor and the entered ratio, and the 6-5 total is checked on
    // the sum in the steel_min row. Sizing the distributed bars on the total
    // would count the concentrated steel twice, which is the unit error the rows
    // were separated to avoid.
    final verticalRequiredMm2 = math.max(mins.verticalSeismicMm2, asProvided);
    final bars = wallBarsFor(
      verticalRequiredTotalMm2PerM: wallAreaPerMetre(
        totalMm2: verticalRequiredMm2,
        lengthMm: i.lw,
      ),
      horizontalRequiredTotalMm2PerM: wallAreaPerMetre(
        totalMm2: mins.horizontalRequiredMm2,
        lengthMm: i.lw,
      ),
      seismicWall: i.seismicWall,
      verticalAreaBasis:
          'the larger of the governing minimum ${fmt(verticalRequiredMm2, 0)} mm2 '
          'and rho ${fmt(i.rho, 2)} % = ${fmt(asProvided, 0)} mm2',
      horizontalAreaBasis:
          'the larger of ${fmt(hRatio, 2)} % and 0.25 % of the section = '
          '${fmt(mins.horizontalRequiredMm2, 0)} mm2',
      verticalBarMm: i.verticalBarMm,
    );

    // 5 — simplified method gate, 6-5-2-1-2 p.6-60. Its verdict is carried
    // into 7 and 8: the code forbids the method for this wall, so those steps
    // must not present numbers from it.
    final e = i.n > 0 ? i.m / i.n * 1000.0 : double.infinity; // mm
    final inCore = e <= i.t / 6.0;
    // The gate is cl 6-5-2-1-2-ج and it stays a gate: the simplified method is
    // allowed from this thickness. The seismic floor is its own row below,
    // because it is a floor on the dimension and not a condition on a method.
    final thickness = wallThickness(
      tMm: i.t,
      clearStoreyHeightMm: i.huMm,
      effectiveHeightMm: he,
      lengthMm: i.lw,
      seismic: i.seismicWall,
    );
    final tNeeded = thickness.gateMm;
    final thickOk = i.t >= thickness.gateMm;
    final steelOk = asProvided >= asMinTotalMm2;
    final simplifiedOk = inCore && thickOk && steelOk;
    out.add(
      StepValue.computed(
        'method',
        'أ) المحصلة ${inCore ? "داخل" : "بره"} القلب (e = ${fmt(e)} مم، القلب ${fmt(i.t / 6.0)} مم) · ب) التسليح ${fmt(i.rho, 2)}٪ يعني ${fmt(asProvided, 0)} مم² مقابل As_min = ${fmt(asMinTotalMm2, 0)} مم² (${floorGoverns ? "الأرضية 0٫5٪ على ⁦A_creq⁩" : "نسبة الحالة على المقطع"}) · ج) t = ${fmt(i.t, 0)} ≥ ${fmt(math.max(minThickness, tNeeded), 0)} مم — الحكم: ${simplifiedOk ? "الطريقة المبسطة مسموحة (6-5-2-1-2)، والسعة من 6-56" : "الطريقة المبسطة مش مسموحة: شرط ${!inCore
                  ? "أ (المحصلة بره القلب)"
                  : !thickOk
                  ? "ج (السمك)"
                  : "ب (التسليح)"} فشل — فالحائط بيتصمم كقطاع عمود بالمسار العام 6-5-2-1-1 (p.6-58) طبقا للبنود 6-4-4 إلى 6-4-6، وسعة 6-56 مش منطبقة"}',
        StepBasis.code,
      ),
    );

    // 5ب — the seismic floor on the thickness, cl 6-8-3-2 printed p.6-90
    // (PDF 283) with figure 6-42 on p.6-91: in the critical region the thickness may not be below one
    // tenth of the clear storey height. It is a floor on the dimension, and the
    // gate above is a condition on the method, so they are two rows and each
    // names its clause. cl 6-8-1 nests them: the provisions of 6-5 may be used
    // only within the limits of 6-8.
    out.add(
      StepValue.computed(
        'thickness_6812',
        '\u2066${thickness.governingClause}\u2069: \u2066t\u2069 = ${fmt(i.t, 0)} مم مقابل '
            '${fmt(thickness.governing, 0)} مم — '
            '${thickness.ok(i.t) ? "مقبول" : "مرفوض: أقل من الحد"}'
            '${thickness.floorMm == null ? "" : " · 6-8-3-2: 0.1 × الارتفاع الصافي ${fmt(i.hw, 0)} = ${fmt(thickness.floorMm!, 0)} مم"}'
            ' · 6-5-2-1-2-ج (بوابة الطريقة المبسطة): ${fmt(thickness.gateMm, 0)} مم'
            ' · ${thickness.note}',
        StepBasis.code,
      ),
    );

    // 6 — minimum eccentricity. **6-4-3, borrowed from the columns chapter.**
    // The walls chapter's own clause, 6-5-3-3 p.6-63, is scoped by the sentence
    // above 6-5-3-1 to walls considered unreinforced ("تختص المتطلبات الواردة
    // في البند 6-5-3 بالحوائط التي تعتبر غير مسلحة"), so a reinforced shear
    // wall does not fall under it, and the walls chapter gives no eccentricity
    // floor for a reinforced wall. 6-4-3 puts the floor at 0.05 of the section
    // dimension **in that direction**, not less than 20 mm - so it is a floor
    // per direction, and the engine had only the thickness one.
    final (emin, eminSpan) = wallMinEccentricity(
      thicknessMm: i.t,
      wallLengthMm: i.lw,
    );
    out.add(
      StepValue.computed(
        'emin',
        '\u2066e_min\u2069 في اتجاه السمك = ${fmt(emin)} مم (5٪ × ${fmt(i.t, 0)}) · '
            '\u2066e_min\u2069 في اتجاه البحر = ${fmt(eminSpan)} مم (5٪ × ${fmt(i.lw, 0)}) — '
            'والاتنين بحد أدنى 20 مم · البند 6-4-3 مستعار من باب الأعمدة لأن بند '
            'الحوائط 6-5-3-3 مقيد بالحوائط غير المسلحة، وباب الحوائط مابيدي حد '
            'للامركزية لحائط مسلح · الحد لكل اتجاه على حدة، واتجاه البحر كان ناقص '
            'من المحرك',
        StepBasis.code,
      ),
    );

    // ٨ values first: eq 6-37a p.6-46, written for columns; applying it to a
    // wall is the sheet's assumption.
    final delta = lambda * lambda * i.t / 2000.0;
    final madd = i.n * delta / 1000.0;

    // 7 — design moment. The general route (6-5-2-1-1-أ p.6-58) designs the wall
    // as a column section by 6-4-4..6-4-6. Its moments are 6-38 and 6-39
    // (p.6-46), and 6-4-5-2 scopes them to slender members; a wall that is not
    // slender carries M2 and P·e_min alone. With one moment given M1 = M2.
    final slender = !isShort;
    final m2 = i.m;
    final m1 = i.m;
    // The in-plane moment takes the floor of its own direction: P · e_min,span.
    // The thickness floor belongs to the out-of-plane direction, which this
    // engine does not design.
    final mdCases = [
      m2,
      m1 + madd,
      m2 + madd / 2,
      i.n * eminSpan / 1000.0,
    ].reduce((a, b) => a > b ? a : b);
    final mdShort = math.max(m2, i.n * eminSpan / 1000.0);
    final md = slender ? mdCases : mdShort;
    out.add(
      StepValue.computed(
        'md',
        slender
            ? '\u2066Md\u2069 = ${fmt(md, 1)} \u2066kN.m\u2069 — أكبر أربع حالات في 6-38 \u2066(\u2066M2\u2069، \u2066M1\u2069+\u2066Madd\u2069، \u2066M2\u2069+\u2066Madd/2\u2069، \u2066P\u2069·\u2066e_min\u2069 في اتجاه البحر ${fmt(eminSpan)} مم)\u2069 و\u2066M1\u2069 من 6-39 \u2066(\u2066p.6\u2069-46)\u2069 — الحائط نحيف'
            : '\u2066Md\u2069 = ${fmt(md, 1)} \u2066kN.m\u2069 — أكبر من \u2066M2\u2069 و\u2066P\u2069·\u2066e_min\u2069 في اتجاه البحر (${fmt(eminSpan)} مم) بس: الحائط مش نحيف \u2066(λ\u2066t\u2069 = ${fmt(lambda)} أقل من ${fmt(limitShort, 0)})\u2069 فمفيش \u2066Madd\u2069، و6-4-5-2 مكتوب للأعمدة والحوائط النحيفة \u2066(\u2066p.6\u2069-45)\u2069'
                  ' · المسار: ${simplifiedOk ? "الطريقة المبسطة 6-5-2-1-2" : "المسار العام 6-5-2-1-1 كقطاع عمود (6-4-4 إلى 6-4-6)"}',
        StepBasis.code,
      ),
    );

    // 8 — second-order moment: 6-4-5-2 p.6-45/46, slender members only.
    if (slender) {
      out.add(
        StepValue.computed(
          'second_order',
          'δ = ${fmt(delta)} مم من 6-37-أ و\u2066Madd\u2069 = ${fmt(madd, 1)} \u2066kN.m\u2069 من 6-36 — الحائط نحيف في مبنى مقيد جانبيا \u2066(6-4-5-2 \u2066p.6\u2069-45 و6-46)\u2069',
          StepBasis.code,
        ),
      );
    } else {
      out.add(
        StepValue.computed(
          'second_order',
          'مفيش عزم ثاني: الحائط مش نحيف — λ\u2066t\u2069 = ${fmt(lambda)} أقل من ${fmt(limitShort, 0)}، و6-4-5-2 مكتوب للأعمدة والحوائط النحيفة \u2066(\u2066p.6\u2069-45)\u2069 فـ \u2066Madd\u2069 = صفر',
          StepBasis.code,
        ),
      );
    }

    // 9 — vertical steel, 6-5-2-6 p.6-61 p.6-61 and Table 6-14 p.6-62.
    final asMinPerM = asMinTotalMm2 / i.lw * 1000.0;
    out.add(
      StepValue.computed(
        'vertical_steel',
        '\u2066As\u2069 ≥ ${fmt(asMinTotalMm2, 0)} مم² (${fmt(asMinPerM, 0)} مم² لكل متر)، والحاكم من التلاتة اللي تحت.'
            // One line per requirement, each with its own value and the area it
            // was multiplied by. Merged into one line, a reader cannot tell
            // which of the three failed.
            '\n• نسبة الحالة — \u2066$caseName\u2069 (جدول 6-14، ص.⁦6-62⁩): ${fmt(caseRatio, 2)}٪ × \u2066Ac\u2069 = ${fmt(ac, 0)} مم² = ${fmt(asMinCase, 0)} مم²'
            '${asMinTotal040Mm2 > 0 ? "\n• شرط المجموع على نفس الصف (جدول 6-14، ص.⁦6-62⁩): 0٫40٪ × Ac = ${fmt(ac, 0)} مم² = ${fmt(asMinTotal040Mm2, 0)} مم²" : ""}'
            '\n• الأرضية العامة (6-5-2-2-1، ص.⁦6-61⁩): 0٫50٪ × \u2066A_creq\u2069 = ${fmt(aCreq, 0)} مم² = ${fmt(asMinFloor, 0)} مم²'
            '\n• الحاكم: ${floorGoverns ? "الأرضية العامة" : asMinTotal040Mm2 > asMinCase ? "شرط المجموع" : "نسبة الحالة"} = ${fmt(asMinTotalMm2, 0)} مم²، والمدخل ${fmt(i.rho, 2)}٪ يعني ${fmt(asProvided, 0)} مم²',
        StepBasis.code,
      ),
    );

    // 10 — horizontal steel, 6-5-2-2-2 p.6-62.
    final asH = hRatio / 100.0 * ac;
    final asHPerM = hRatio / 100.0 * i.t * 1000.0;
    out.add(
      StepValue.computed(
        'horizontal_steel',
        '\u2066As\u2069 أفقي ≥ ${fmt(hRatio, 2)}٪ من المقطع = ${fmt(asH, 0)} مم² (${fmt(asHPerM, 0)} مم²/م) · قطر ≥ 10 مم · تباعد ≤ 200 مم \u2066(6-8-3-3-2-ب \u2066p.6\u2069-91)\u2069',
        StepBasis.code,
      ),
    );


    // 9ب — the bars that carry those two areas, one row per direction.
    //
    // The areas are what the clauses ask; the bars are what a fixer sets out,
    // and an area is not a detail: 0.30 % of a 200 mm wall is six 12 mm bars a
    // metre or nine 10 mm ones. The choice is made in wall_bars.dart, on the
    // printed spacing ceilings, and the row prints it beside the area it came
    // from rather than instead of it.
    out.add(
      StepValue.computed(
        'vertical_bars',
        bars.vertical.placed
            ? trf(
                'Vertical detail: {0} each face - {1} mm2/m a face ({2} mm2/m '
                'both faces), the bar >= {3} mm and the spacing <= {4} mm ({5})',
                [
                  bars.vertical.call,
                  fmt(bars.vertical.providedPerFaceMm2PerM, 0),
                  fmt(bars.vertical.providedTotalMm2PerM, 0),
                  fmt(bars.vertical.minBarMm, 0),
                  fmt(bars.vertical.maxSpacingMm, 0),
                  bars.vertical.maxSpacingClause,
                ],
              )
            : trf(
                'No vertical detail: the largest bar of the schedule at {0} mm '
                'gives {1} mm2/m a face, short by {2} mm2/m - the wall needs a '
                'thicker section or a smaller area',
                [
                  fmt(wallMinSpacingMm, 0),
                  fmt(bars.vertical.maxProvidedPerFaceMm2PerM, 0),
                  fmt(bars.vertical.shortfallPerFaceMm2PerM, 0),
                ],
              ),
        StepBasis.arithmetic,
      ),
    );
    out.add(
      StepValue.computed(
        'horizontal_bars',
        bars.horizontal.placed
            ? trf(
                'Horizontal detail: {0} each face - {1} mm2/m a face ({2} mm2/m '
                'both faces), the bar >= {3} mm and the spacing <= {4} mm ({5})',
                [
                  bars.horizontal.call,
                  fmt(bars.horizontal.providedPerFaceMm2PerM, 0),
                  fmt(bars.horizontal.providedTotalMm2PerM, 0),
                  fmt(bars.horizontal.minBarMm, 0),
                  fmt(bars.horizontal.maxSpacingMm, 0),
                  bars.horizontal.maxSpacingClause,
                ],
              )
            : trf(
                'No horizontal detail: the largest bar of the schedule gives '
                '{0} mm2/m a face, short by {1} mm2/m',
                [
                  fmt(bars.horizontal.maxProvidedPerFaceMm2PerM, 0),
                  fmt(bars.horizontal.shortfallPerFaceMm2PerM, 0),
                ],
              ),
        StepBasis.arithmetic,
      ),
    );

    // 10ب — central vertical steel, 6-8-3-3-3 printed p.6-91: at each end of
    // the wall, in the corners and where walls meet, bar not below 12 mm and the
    // steel not below 0.1 per cent of the gross section outside the critical
    // region and 0.2 per cent inside it. It was a sentence in this engine and
    // not a number; a sentence is not a design.
    final centralOutsideMm2 = 0.001 * ac;
    final centralInsideMm2 = 0.002 * ac;
    out.add(
      StepValue.computed(
        'central_steel',
        'الحديد الرأسي المركز عند كل نهاية: قطر ≥ 12 مم · خارج المنطقة الحرجة '
            '≥ 0٫1٪ من المقطع ${fmt(ac, 0)} مم² = ${fmt(centralOutsideMm2, 0)} مم² '
            'لكل نهاية · جوه المنطقة الحرجة ≥ 0٫2٪ = ${fmt(centralInsideMm2, 0)} مم² '
            'لكل نهاية · البند 6-8-3-3-3 ⁦p.6-91⁩ (أ/ب/ج)',
        StepBasis.code,
      ),
    );

    // 10ج — 6-8-3-3-2-ج printed p.6-91, and the clause asks for **ties, not
    // more horizontal steel**: when the vertical distributed steel is above 1
    // per cent of the section, a closed hoop of not less than 8 mm or a quarter
    // of the vertical bar, whichever is larger, ties the vertical and the
    // horizontal steel together across the wall, at four points per square
    // metre at least.
    final tiesRequired = asProvided > 0.01 * ac;
    out.add(
      tiesRequired
          ? StepValue.computed(
              'wall_ties',
              'كانات ربط مطلوبة: التسليح الرأسي الموزع ${fmt(asProvided, 0)} مم² '
                  'أكبر من 1٪ من المقطع (${fmt(0.01 * ac, 0)} مم²) · القطر ≥ الأكبر من '
                  '8 مم وربع قطر السيخ الرأسي · أربع نقاط على الأقل في المتر المسطح '
                  'على جانبي الحائط · 6-8-3-3-2-ج ⁦p.6-91⁩ · '
                  '⚠ قطر السيخ الرأسي مش مدخل في المحرك، فالقطر الحاكم مش محسوب',
              StepBasis.code,
            )
          : StepValue.computed(
              'wall_ties',
              'كانات الربط مش مطلوبة: التسليح الرأسي الموزع ${fmt(asProvided, 0)} مم² '
                  'مش أكبر من 1٪ من المقطع (${fmt(0.01 * ac, 0)} مم²) — الشرط '
                  '6-8-3-3-2-ج ⁦p.6-91⁩',
              StepBasis.code,
            ),
    );

    // 11 — axial capacity, eq 6-56 p.6-61.
    final pu = 0.8 * 0.35 * i.fcu * ac * axialFactor / 1000.0;
    out.add(
      StepValue.computed(
        'axial',
        '\u2066Pu\u2069 = ${fmt(pu, 0)} \u2066kN\u2069 مقابل \u2066N\u2069 = ${fmt(i.n, 0)} \u2066kN\u2069 — ${i.n <= pu ? "مقبول" : "مرفوض"} · من 6-56 بمعامل نحافة ${fmt(axialFactor, 2)}',
        StepBasis.code,
      ),
    );

    // 12 — shear of a shear wall, 6-8-3-5 pp.6-92/6-93. The number is the printed
    // heading read in its true order: this book prints a chapter-6 clause with its
    // groups reversed on the page, so 6-8-4-3 on paper is 6-8-3-5 in the clause
    // tree, and the number 6-8-4-1 is a transposition of 6-8-3-4. The walls sheet has no
    // shear column at all, so the demand comes from the analysis (Q_u).
    final qU = i.qU;
    if (qU == null) {
      out.add(
        const StepValue.notComputed(
          'shear',
          'محتاج: Q_u — قوة القص التصميمية \u2066(kN)\u2069. مفيش خانة قص في الشيت، والقيمة من التحليل',
        ),
      );
    } else {
      final s65 = shear65(i, aspect);
      final alphaC = s65.alphaC;
      final steelTerm = s65.steelTerm;
      final qMax = s65.qMax;
      final capped = s65.capped;
      final area = i.t * i.lw; // gross wall section, mm2
      final qAct = qU * 1000.0 / area; // MPa
      // cl 6-8-3-5-b on printed 6-93 (PDF 286): a wall with the required
      // ductility takes «مرة وربع» - one and a quarter - on the shear computed
      // from the seismic loads, and ignores the concrete in its critical
      // region (ب و ج there). The multiple is on the demand; it is not an
      // amplification factor on a capacity. See [ductileAmplification].
      final demand = ductile ? ductileAmplification * qAct : qAct;
      // Dropping the concrete from the critical region's shear capacity is
      // permitted only while the axial load is below 0.05 f_cu A_c (cl 6-8-3-5,
      // printed p.6-93, PDF 286). The engine dropped it for every ductile wall
      // without checking, which is unconservative on a heavily loaded wall: the
      // wall with the most axial load was given the smallest capacity. The
      // concrete term now stays whenever the load is at or above the threshold.
      final concreteMayBeDropped = i.n * 1000.0 < 0.05 * i.fcu * area;
      final capacity = (ductile && concreteMayBeDropped) ? steelTerm : qMax;
      final ok = demand <= capacity;
      out.add(
        StepValue.computed(
          'shear',
          '\u2066q_u\u2069 = ${fmt(demand, 3)} م.ب${ductile ? " (× ${fmt(qAct, 3)} بمعامل ${fmt(ductileAmplification, 1)})" : ""} مقابل \u2066q_max\u2069 = ${fmt(capacity, 3)} م.ب — ${ok ? "مقبول" : "مرفوض"}'
              '$amplificationConflict'
              ' · α\u2066c\u2069 = ${fmt(alphaC, 3)} عند \u2066hw/lw\u2069 = ${fmt(aspect, 2)}، و\u2066q_max\u2069 = 0.9 α\u2066c\u2069 √\u2066(\u2066fcu\u2069/γ\u2066c\u2069)\u2069 + μ\u2066st\u2069 \u2066fy\u2069/γ\u2066s\u2069${capped ? " (مسقوف عند 0.55 √(fcu/γc))" : ""}'
              ' · المساحة \u2066t\u2069 × \u2066Lw\u2069 = ${fmt(area, 0)} مم² — البند 6-8-3-5 بيدي \u2066q_max\u2069 بس ومش بيحدد عمق فعال، فالمساحة مقطع الحائط الكامل'
              '${ductile ? " · ذو مطاولة: القص التصميمي مضروب في ${fmt(ductileAmplification, 1)}${concreteMayBeDropped ? " والخرسانة مش محسوبة في المنطقة الحرجة: N = ${fmt(i.n, 0)} \u2066kN\u2069 أقل من 0.05 \u2066f_cu\u2069 \u2066A_c\u2069 = ${fmt(0.05 * i.fcu * area / 1000, 0)} \u2066kN\u2069 \u2066(6-8-3-5-ب، \u2066p.6\u2069-93)\u2069" : " والخرسانة محسوبة: \u2066N\u2069 = ${fmt(i.n, 0)} \u2066kN\u2069 ≥ 0.05 \u2066f_cu\u2069 \u2066A_c\u2069 = ${fmt(0.05 * i.fcu * area / 1000, 0)} \u2066kN\u2069، فالشرط اللي بيسمح بإهمالها مش متحقق \u2066(6-8-3-5-ب، \u2066p.6\u2069-93)\u2069"}" : " · قصير: مفيش معامل تضخيم ومفيش إهمال للخرسانة — القاعدتين للحوائط ذات المطاولة"}',
          StepBasis.code,
        ),
      );
    }

    // ١٣ — durability cover, Table 4-13 p.4-72, the walls and solid slabs
    // column. The sheet's 25 mm is a constant, never checked against a class.
    // The walls column of جدول (٤-١٣) ص.4-٧٢, read for the project's section
    // by the one table the whole app shares. The sheet's 25 mm is a constant
    // with no section behind it, and the row says which sections it would pass
    // rather than presenting it as a cover the table asked for.
    final section = i.exposureSection;
    const lowGrade = [20.0, 25.0, 30.0, 40.0]; // f_cu ≤ 25
    const highGrade = [20.0, 20.0, 25.0, 35.0]; // f_cu > 25
    final need = i.fcu <= 25.0 ? lowGrade : highGrade;
    final needList = need.map((v) => fmt(v, 0)).join('/');
    final gradeWord = i.fcu <= 25.0 ? '≤' : '>';
    final passes = [1, 2, 3, 4].where((c) => 25.0 >= need[c - 1]).length;
    if (section == null) {
      out.add(
        StepValue.notComputed(
          'cover',
          'محتاج: قسم التعرض (1، 2، 3، 4) من جدول 4-11 \u2066p.4\u2069-68 — جدول 4-13 \u2066p.4\u2069-72 بيقراه. الشيت بياخد 25 مم ثابت، وده بيعدي ${ar(passes.toString())} قسم بس من الأربعة: الحوائط والبلاطات المصمتة عند \u2066f_cu\u2069 \u2066$gradeWord\u2069 25 عايزة \u2066$needList\u2069 للأقسام 1-4',
        ),
      );
    } else {
      final CoverRequirement req = coverFromTable(
        section: section,
        column: CoverColumn.wallsAndSolidSlabs,
        fcu: i.fcu,
        largestBarMm: i.verticalBarMm ?? 0,
      );
      // The wall is checked against the cover it is designed with, not against
      // the sheet's own 25: that constant is a transcription of cell AH10
      // (cov_w = 41 - 8 - 8), and comparing every project to it passed a
      // section-4 wall that needs 35 and failed a section-1 wall that needs 20.
      final double? designed = i.coverMm;
      final bool ok = designed != null && designed >= req.requiredMm;
      final barLine = req.barGoverns
          ? ' · وأكبر سيخ ${fmt(req.barMm, 0)} مم هو اللي حكم، مش خانة الجدول'
          : '';
      out.add(
        StepValue.computed(
          'cover',
          'الغطاء المطلوب للقسم ${ar(section.number.toString())} = ${fmt(req.requiredMm, 0)} مم مقابل ${designed == null ? "غطا مش مدخل" : "${fmt(designed, 0)} مم"} — ${ok ? "مقبول" : "مرفوض"}'
              ' · جدول 4-13 للحوائط والبلاطات المصمتة \u2066(\u2066fcu\u2069 \u2066${i.fcu <= 25.0 ? "≤" : ">"}\u2069 25)\u2069'
              '$barLine'
              ' · والشيت ⁦cov_w⁩ = 25 مم، من ⁦AH10⁩ = 41 = ⁦cov_w⁩ + ⁦d_cs⁩ + ⁦d_c/2⁩'
              ' · و25 مم دي بتعدي ${ar(passes.toString())} قسم بس من الأربعة: الحوائط والبلاطات المصمتة عند \u2066f_cu\u2069 \u2066$gradeWord\u2069 25 عايزة \u2066$needList\u2069 للأقسام 1-4',
          StepBasis.code,
        ),
      );
    }

    // 14 — fire, 2-4-4-3-2-5 p.2-40 and Table 2-29 p.2-41.
    final fm = i.fireMin;
    const durations = [30, 60, 90, 120, 180, 240];
    const durAr = {
      30: '30 دقيقة',
      60: 'ساعة',
      90: 'ساعة ونصف',
      120: 'ساعتين',
      180: '3 ساعات',
      240: '4 ساعات',
    };
    if (fm == null) {
      out.add(
        const StepValue.notComputed(
          'fire',
          'محتاج: مدة مقاومة الحريق بالدقائق (30، 60، 90، 120، 180، 240) — جدول 2-29 ⁦p.2-41⁩',
        ),
      );
    } else if (!durations.contains(fm)) {
      out.add(
        const StepValue.notComputed(
          'fire',
          'المدة لازم واحدة من أعمدة جدول 2-29: 30، 60، 90، 120، 180، 240 دقيقة',
        ),
      );
    } else {
      final idx = durations.indexOf(fm);
      final mu = i.rho; // %
      final List<double?> thick = mu < 0.4
          ? <double?>[150, 150, 200, null, null, null]
          : (mu < 1.0
                ? <double?>[150, 150, 150, 200, 250, 250]
                : <double?>[150, 150, 150, 150, 250, 250]);
      const covers = [20.0, 20.0, 25.0, 25.0, 30.0, 30.0];
      final tReq = thick[idx];
      final cReq = covers[idx];
      if (tReq == null) {
        out.add(
          StepValue.notComputed(
            'fire',
            'جدول 2-29 مش بيسمح بحائط نسبة تسليحه أقل من 0٫4٪ عند \u2066${durAr[fm]}\u2069 — مفيش سمك في الجدول',
          ),
        );
      } else {
        final tOk = i.t >= tReq;
        final double? designedFire = i.coverMm;
        final bool cOk = designedFire != null && designedFire >= cReq;
        out.add(
          StepValue.computed(
            'fire',
            'المدة \u2066${durAr[fm]}\u2069: سمك الحائط ${fmt(tReq, 0)} مم مقابل ${fmt(i.t, 0)} \u2066${tOk ? "✓" : "✗"}\u2069'
                ' · والغطاء ${fmt(cReq, 0)} مم مقابل ${designedFire == null ? "غطا مش مدخل" : fmt(designedFire, 0)} \u2066${cOk ? "✓" : "✗"}\u2069 — ${tOk && cOk ? "مقبول" : "مرفوض"}'
                ' · سطر μ = ${fmt(mu, 2)}٪ في جدول 2-29 \u2066(\u2066p.2\u2069-41)\u2069',
            StepBasis.code,
          ),
        );
      }
    }
    // 15 — seismic, 6-8-1 p.6-80 p.6-80. The critical-region length is written
    // for ductile walls; whether this wall is one comes from step 2.
    // A grade comparison, NOT a check: no page has been read that imposes the
    // 25 MPa floor, so the engine must not refuse a design on it. It is printed
    // as information and named as such, rather than printed as a ✓/✗ that
    // never fails - a check nobody can fail is worse than no check.
    final gradeOk = i.fcu >= 25.0;
    final critical = criticalRegionLength(
      totalHeightMm: i.hw,
      wallLengthMm: i.lw,
    );
    final criticalLen = critical.lengthMm;
    out.add(
      StepValue.computed(
        'seismic',
        ductile
            ? 'المنطقة الحرجة = ${fmt(criticalLen, 0)} مم — أكبر من سدس الارتفاع الكلي (${fmt(i.hw / 6.0, 0)}) وطول الحائط (${fmt(i.lw, 0)})، والحاكم \u2066${critical.governedBy}\u2069${critical.capped ? " (السقف طبق: 2 × ${fmt(i.lw, 0)} = ${fmt(2.0 * i.lw, 0)} مم، وبدون السقف كان ${fmt(i.hw / 6.0 > i.lw ? i.hw / 6.0 : i.lw, 0)} مم)" : ""} · رتبة الخرسانة ${fmt(i.fcu, 0)} ${gradeOk ? "≥" : "أقل من"} 25 (معلومة: المحرك مابيمنعش التصميم على الرتبة، لأن البند اللي بيفرض الحد الأدنى لسه ما اتقرأش)'
            : 'حائط قصير (خطوة 2): الكود بيصنفه ⁦p.6-78⁩ ويقول بيقاوم الزلزال بمقاومة القص مش بتبديد الطاقة'
                  ' · تسليح 6-8-3-3 العام ينطبق: الستة سطور اللي بعده، كل شرط بسنده \u2066(p.6-91)\u2069'
                  ' · المنطقة الحرجة ومعامل تضخيم القص للحوائط ذات المطاولة بس \u2066(p.6-80 وp.6-93)\u2069'
                  ' · مفيش بند تفصيلي للحوائط القصيرة بعد ⁦p.6-80⁩'
                  ' · رتبة الخرسانة ${fmt(i.fcu, 0)} ${gradeOk ? "≥" : "أقل من"} 25',
        StepBasis.code,
      ),
    );

    // ١٥ب — الحد الأدنى الزلزالي للتسليح، 6-8-3-3 على ص.6-٩١: ستة سطور، سطر
    // لكل شرط، والسطر الأول بيحكم بينه وبين 6-5. البند ده مش بديل عن 6-5:
    // 6-8-3-1 (ب) على ص.6-٩٠ بيسمح باستخدام 6-5 جوه حدود 6-8، فالحيط
    // بيتصمم بـ6-5 وبيشيل الحد الزلزالي، والأكبر بيحكم. الأرقام بتاعة 6-5
    // اللي فوق زي ما هي — مفيش سطر هنا بيشيلها ولا بيضعفها.
    out.addAll(
      seismicMinimumSteps(
        mins,
        rhoPct: i.rho,
        seismicWall: i.seismicWall,
        chosenBars: bars,
      ),
    );

    // 6-8-3-6, printed p.6-93: an element that was not taken as part of the
    // seismic-resisting system is not exempt. The clause asks for a minimum
    // ductility, a design for the moments and shears the lateral displacement
    // produces, and transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1 so a plastic
    // hinge can form.
    //
    // **It prints no number for any of the three**, so the row is a state and
    // not a value: محقق / غير محقق / مش محدد, plus مش منطبق for a wall the
    // clause is not about. A number here would be read as a computed check, and
    // there is nothing to compute - which is the whole point of the state.
    //
    // The ties are 6-8-2-2-2 or 6-8-2-2-2-1 (the page prints (8-6-2-2-2), the
    // 2025 print's reversed digits). Neither clause has been read here, so even
    // the tie demand is named and not checked.
    final nonSeismic = NonSeismicElement.of(seismicWall: i.seismicWall);
    final demands = nonSeismic.demands.map((d) => '• $d').join(' · ');
    out.add(
      nonSeismic.state == ClauseState.undetermined
          ? StepValue.notComputed(
              'non_seismic_element',
              '6-8-3-6 \u2066p.6\u2069-93 — الحالة: \u2066${nonSeismic.state.ar}\u2069 (شرط، مش حساب). '
                  'محدش قال إذا كان الحائط جزء من النظام المقاوم للزلازل ولا لأ، '
                  'فمش معروف إذا كان البند ده بيتكلم عن الحائط أصلا. والبند بيطلب: \u2066$demands\u2069',
            )
          : StepValue.computed(
              'non_seismic_element',
              i.seismicWall == true
                  ? '6-8-3-6 \u2066p.6\u2069-93 — الحالة: \u2066${nonSeismic.state.ar}\u2069 (شرط، مش حساب). '
                        'الحائط متقال إنه جزء من النظام المقاوم للزلازل، والبند بيتكلم عن '
                        'العناصر اللي ما اتحسبتش كجزء من النظام — فمش على الحائط ده.'
                  : '6-8-3-6 \u2066p.6\u2069-93 — الحالة: \u2066${nonSeismic.state.ar}\u2069 (شرط، مش حساب). '
                        'الحائط متقال إنه مش جزء من النظام المقاوم للزلازل، والبند بيطلب عليه: '
                        '\u2066$demands\u2069 · والتلاتة دول مش حسابات، والمحرك ده مابيتحققش منهم، '
                        'فـ«غير محقق» معناها إن المحرك ما تحققش — مش إن الحائط غلط. '
                        'وكانات 6-8-2-2-2 و6-8-2-2-2-1 نفسهم لسه ما اتقروش، فحتى شرط الكانة '
                        'بيتسمى ومش بيتفحص.',
              StepBasis.code,
            ),
    );

    // 6-8-3-7, printed p.6-93 with items ج and د on p.6-94: the tie beam
    // between coupled shear walls. Clear span over total depth 4 or more
    // follows **6-8-3-1** - the page prints 6-8-3-1, and the row that stood
    // here said 6-8-2-3-1; at 2 or less the beam takes two crossing sets of
    // symmetric diagonal steel about mid-span, figure 6-44; between the two the
    // beam may take either route, item ج.
    //
    // The beam is not the wall, and this engine designs walls: the row answers
    // the clause's question (which route the ratio puts the beam on) and, on
    // the diagonal route, checks the two numbers the clause does print - the
    // four bars in each set, and q_u of equation 6-66 - while naming the two
    // demands that are detailing and not arithmetic (the ties of 6-8-2-2-3 and
    // the tension development length into the wall).
    final coupling = CouplingBeam.of(
      clearSpanMm: i.couplingClearSpanMm,
      totalDepthMm: i.couplingTotalDepthMm,
      diagonalBarsPerSet: i.couplingDiagonalBarsPerSet,
      diagonalSetAreaMm2: i.couplingDiagonalSetAreaMm2,
      angleDeg: i.couplingDiagonalAngleDeg,
      beamWidthMm: i.couplingBeamWidthMm,
      effectiveDepthMm: i.couplingEffectiveDepthMm,
      fy: i.fy,
      fcu: i.fcu,
      gammaC: gamC,
    );
    if (coupling.route == CouplingRoute.undetermined) {
      out.add(
        StepValue.notComputed(
          'coupling_beams',
          'محتاج: ${coupling.missing.join(' · ')} — 6-8-3-7 ⁦p.6-93⁩ بيقسم الكمرات '
              'الرابطة بنسبة البحر الخالص للسمك: 4 فأكثر → 6-8-3-1، و2 فأقل → مجموعتين '
              'قطريتين متقاطعتين (شكل 6-44)، واللي بينهم يجوز له الاتنين (بند ج، ص.⁦6-94⁩). '
              'والحائط بيتصمم لوحده، فبيانات الكمرة الرابطة مش داخلة معاه.',
        ),
      );
    } else {
      final ratio = fmt(coupling.ratio!, 2);
      final String branch = switch (coupling.route) {
        CouplingRoute.beams =>
          'نسبة البحر الخالص للسمك = \u2066$ratio\u2069 ≥ 4 → الكمرة الرابطة تفي باشتراطات '
              'البند 6-8-3-1 (بند الكمرات). والمحرك ده بيصمم الحائط، فالكمرة نفسها '
              'مش مصممة هنا — الفرع هو اللي محسوب.',
        CouplingRoute.either =>
          'نسبة البحر الخالص للسمك = \u2066$ratio\u2069 بين 2 و4 → يجوز إنها تفي بـ6-8-3-1 '
              'أو تتسلح بالمجموعتين القطريتين (بند ج، ص.⁦6-94⁩). الاختيار هندسي، '
              'والسطر بيقول الفرعين ومش بيختار.',
        CouplingRoute.diagonal =>
          'نسبة البحر الخالص للسمك = \u2066$ratio\u2069 ≤ 2 → مجموعتين متقاطعتين من التسليح '
              'القطري المتماثل حول منتصف البحر (شكل 6-44).',
        CouplingRoute.undetermined => '',
      };
      final String diagonal;
      if (coupling.route == CouplingRoute.beams) {
        diagonal = '';
      } else {
        final bars = coupling.barsOk == null
            ? 'وكل مجموعة ≥ 4 أسياخ (د): محتاج عدد الأسياخ في المجموعة'
            : 'وكل مجموعة ≥ 4 أسياخ (د): ${fmt(coupling.barsPerSet!.toDouble(), 0)} '
                  'سيخ — ${coupling.barsOk! ? "مقبول" : "مرفوض"}';
        final q = coupling.qU == null
            ? 'وq_u (معادلة 6-66) محتاجة: ${coupling.missing.join(' · ')}'
            : 'و\u2066q_u\u2069 = \u2066(2A_sd / (b·d))\u2069 \u2066(f_y/γ_s)\u2069 \u2066sin\u2069α = ${fmt(coupling.qU!, 2)} ن/مم² '
                  'مقابل الحد 0.7√\u2066(\u2066f_cu\u2069/γ_\u2066c\u2069)\u2069 = ${fmt(coupling.qCap!, 2)} ن/مم² — '
                  '${coupling.qOk! ? "مقبول" : "مرفوض"}';
        diagonal =
            ' · \u2066$bars\u2069 · وكانات كل مجموعة طبقا للبند 6-8-2-2-3، والأسياخ تمتد جوه '
            'الحائط بطول التماسك في الشد (د) — الشرطين دول تفصيل ومش حساب، فبيتسموا '
            'ومش بيتفحصوا · \u2066$q\u2069';
      }
      out.add(
        StepValue.computed(
          'coupling_beams',
          '6-8-3-7 p.6-93: $branch$diagonal',
          StepBasis.code,
        ),
      );
    }

    // 6-5-3-6, printed p.6-64: the in-plane shear of a wall. The RC Design
    // Suite `Walls` sheet records that this clause is written for unreinforced
    // walls and that the reinforced walls in this project are designed as
    // columns instead. That is a recorded judgment, not a verified check: the
    // page has not been read against the 2025 print here, and the row says so
    // rather than carrying a verdict it did not earn.
    out.add(
      StepValue.notComputed(
        'in_plane_shear_6_5_3_6',
        'cl 6-5-3-6, p.6-64 recorded judgment, not a verified check: the RC '
            'Design Suite Walls sheet reads this clause as applying to '
            'unreinforced walls, with the reinforced walls in this project '
            'designed as columns. The page has not been read here against the '
            '2025 print.',
      ),
    );

    return out;
  }
}
