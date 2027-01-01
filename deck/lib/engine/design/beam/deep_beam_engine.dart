// A deep beam: the shear of 4-2-2-7-1, ص.4-40..4-42.
//
// The clause changes the shear the ordinary beam equations give, and it says so
// with two coefficients:
//   delta_d  = (7/8) + 0.5/(l_n/d)          the ceiling on q_u   [4-56-ب]
//   delta_dc = 3.5 - 2.5 (M_u/(Q_u d))      the factor on q_cu   [4-56-ج]
// with 1 < delta_dc <= 2.5, and in a deep beam the uncracked concrete never
// above 0.30 sqrt(f_cu/gamma_c) [4-56-د].
//
// Two of the numbers this file multiplies are the ORDINARY beam's: the ceiling
// of Eq (4-27) and the concrete capacity of Eq (4-29). Those two pages have not
// been read, so they come in as arguments - the engine does not write an
// equation it has not read, and a caller that has not got them has not got the
// check.
//
// What this file is not: the strut-and-tie route of 4-2-2-7-2. That route is
// strut_and_tie/strut_and_tie_engine (6-11, pp.6-103..6-110), called by whoever
// chooses it; 6-3-2-3 on ص.6-41 only permits it and cites the minimums.
import 'package:astruct/l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// The l/d limits of 4-2-2-7-1-أ, ص.4-40: a beam is deep at 1.25 simply
/// supported and 2.5 continuous.
const double kDeepBeamRatioSimplySupported = 1.25;
const double kDeepBeamRatioContinuous = 2.5;

/// The minimum steel of 4-2-2-7-1-ك, ص.4-42: 0.0030 for mild steel, 0.0025 for
/// high strength, with s_v and s_h not over 200 mm.
const double kDeepBeamMinRatioMild = 0.0030;
const double kDeepBeamMinRatioHigh = 0.0025;
const double kDeepBeamMaxSpacingMm = 200;

/// Which of the two grades the ratio above is taken for. The clause names a
/// grade, not a threshold: 240 is the lowest grade in the code (B240) and 350
/// the first of the high-strength family (B350DWR), with no grade between them
/// (ص.2-15). The app splits at the same two numbers in
/// `engine/input/tools/development_length.dart`, so there is one idea of the
/// boundary and not two.
const double kDeepBeamMildSteelFyMax = 240;
const double kDeepBeamHighStrengthFyMin = 350;

/// A spacing is written down to the step below what the steel allows, never up:
/// a spacing rounded up is steel the clause does not permit.
const double kDeepBeamSpacingStepMm = 25;

/// Under this a set of bars and the gap beside it do not fit, and the row says
/// so instead of printing a number nobody can place.
const double kDeepBeamMinBuildableSpacingMm = 50;

/// delta_d = (7/8) + 0.5/(l_n/d), Eq [4-56-ب], ص.4-40.
double deepBeamDeltaD(double spanToDepth) =>
    spanToDepth <= 0 ? double.nan : 7 / 8 + 0.5 / spanToDepth;

/// delta_dc = 3.5 - 2.5 (M_u/(Q_u d)), Eq [4-56-ج], held to 1 < delta_dc <= 2.5.
double deepBeamDeltaDc({
  required double muNmm,
  required double quN,
  required double dMm,
}) {
  final denom = quN * dMm;
  if (denom <= 0) return double.nan;
  final raw = 3.5 - 2.5 * (muNmm / denom);
  if (raw > 2.5) return 2.5;
  if (raw <= 1) return 1;
  return raw;
}

/// The split of the shear steel between the two directions, Eqs [4-56-ط] and
/// [4-56-ي], ص.4-41. They add to 1: a shallow deep beam leans on the vertical
/// steel, a very deep one on the horizontal.
double deepBeamDeltaH(double spanToDepth) => (9 - spanToDepth) / 10;
double deepBeamDeltaV(double spanToDepth) => (1 + spanToDepth) / 10;

/// The grade 4-2-2-7-1-ك writes the minimum ratio for.
enum DeepBeamSteelGrade {
  /// 0.0030: the ratio written for the mild grade, B240.
  mild,

  /// 0.0025: the ratio written for the high-strength family, B350 and up.
  highStrength,
}

/// Which of the two numbers set the spacing that is written down: the steel the
/// clause asks for, or the 200 mm ceiling it puts on the spacing itself.
enum DeepBeamSpacingGovernor { steel, maxSpacing }

/// One direction of the web steel: what the clause asks per millimetre of beam,
/// and the spacing a stated bar gives when it is held to that.
///
/// Both numbers are areas over a length: [requiredPerMm] and the two terms it is
/// the larger of are in mm2/mm, which is the unit [DeepBeamDesign]
/// `avPerSmm2PerMm` and `ahPerSmm2PerMm` are in.
class DeepBeamWebSteel {
  const DeepBeamWebSteel({
    required this.requiredPerMm,
    required this.fromRatioPerMm,
    required this.fromShearPerMm,
    required this.barDiameterMm,
    required this.legs,
    required this.spacingFromSteelMm,
    required this.spacingMm,
    required this.governor,
  });

  /// The steel this direction needs: the larger of the clause's minimum ratio
  /// and the share of q_su the split gives it, mm2/mm.
  final double requiredPerMm;

  /// The minimum ratio of 4-2-2-7-1-ك times b, mm2/mm.
  final double fromRatioPerMm;

  /// The shear share of Eqs [4-56-ح]/[4-56-ز], mm2/mm.
  final double fromShearPerMm;

  /// The bar the spacing was worked out for. Null when none was stated: the
  /// required steel stands, and no spacing is claimed.
  final double? barDiameterMm;

  /// Legs of a vertical set, bars of a horizontal set.
  final int legs;

  /// The spacing the steel alone gives, before the 200 mm ceiling: a number
  /// that can be over 200, and is what says whether the ceiling bound.
  final double? spacingFromSteelMm;

  /// The spacing written down: [spacingFromSteelMm] held to 200 mm and written
  /// to the step below. Null when no bar was stated.
  final double? spacingMm;

  /// Which number set [spacingMm]. Null when no spacing was worked out.
  final DeepBeamSpacingGovernor? governor;

  /// True when the shear, not the clause's floor, is what this direction needs.
  bool get shearGoverns => fromShearPerMm > fromRatioPerMm;
}

/// What the design needs.
class DeepBeamInput {
  const DeepBeamInput({
    required this.quN,
    required this.muNmm,
    required this.widthMm,
    required this.effectiveDepthMm,
    required this.clearSpanMm,
    required this.fcuNPerMm2,
    required this.gammaC,
    required this.qcuOrdinaryNPerMm2,
    required this.quMaxOrdinaryNPerMm2,
    required this.fyNPerMm2,
    this.gammaS = 1.15,
    this.verticalBarDiameterMm,
    this.verticalLegs = 2,
    this.horizontalBarDiameterMm,
    this.horizontalLegs = 2,
    this.continuous = false,
    this.pointLoadDistanceMm,
  });

  final double quN, muNmm;
  final double widthMm, effectiveDepthMm, clearSpanMm;
  final double fcuNPerMm2;

  /// gamma_c as the clause prints the symbol; supplied, never assumed.
  final double gammaC;

  /// The concrete's shear capacity of Eq (4-29) and the ceiling of Eq (4-27),
  /// both the ordinary beam's and both on pages not read here.
  final double qcuOrdinaryNPerMm2, quMaxOrdinaryNPerMm2;

  /// The web steel's yield strength, N/mm2. It picks which of the two minimum
  /// ratios of 4-2-2-7-1-ك applies, and it is the f_y the shear steel is sized
  /// on in [4-56-ح] and [4-56-ز].
  final double fyNPerMm2;

  /// gamma_s as the clause prints the symbol. 1.15 is the code's factor for
  /// ordinary steel, the same default the torsion and joint engines carry.
  final double gammaS;

  /// The bar each direction is detailed with. Null is not a default bar: with
  /// no diameter the required steel is still worked out and no spacing is
  /// claimed, because a spacing needs a bar to be a spacing of.
  final double? verticalBarDiameterMm, horizontalBarDiameterMm;

  /// The legs of a vertical set and the bars of a horizontal set, which turn a
  /// bar diameter into the area one spacing carries.
  final int verticalLegs, horizontalLegs;

  final bool continuous;

  /// The distance of a concentrated load from the support face, when there is
  /// one: the critical section is then 0.50 a rather than 0.15 l_n.
  final double? pointLoadDistanceMm;
}

/// What the design comes to.
class DeepBeamDesign {
  const DeepBeamDesign({
    required this.isDeep,
    required this.criticalSectionMm,
    required this.quNPerMm2,
    required this.deltaD,
    required this.deltaDc,
    required this.qcuCappedNPerMm2,
    required this.qsuNPerMm2,
    required this.deltaH,
    required this.deltaV,
    required this.minRatio,
    required this.grade,
    required this.vertical,
    required this.horizontal,
    required this.checks,
  });

  final bool isDeep;

  /// The critical section, from the support face and never past d/2.
  final double criticalSectionMm;

  final double quNPerMm2, deltaD, deltaDc;
  final double qcuCappedNPerMm2;

  /// The shear the steel has to carry, after the cracked concrete.
  final double qsuNPerMm2;

  final double deltaH, deltaV;

  /// The minimum ratio of 4-2-2-7-1-ك this design was held to, 0.0030 or
  /// 0.0025, and the grade it is written for. [grade] is null when f_y is not
  /// a grade the clause writes a ratio for.
  final double minRatio;
  final DeepBeamSteelGrade? grade;

  /// The two directions of web steel, 4-2-2-7-1-ك.
  final DeepBeamWebSteel vertical, horizontal;

  /// The vertical web steel the clause asks for, mm2/mm: A_v/s_v.
  double get avPerSmm2PerMm => vertical.requiredPerMm;

  /// The horizontal web steel the clause asks for, mm2/mm: A_h/s_h.
  double get ahPerSmm2PerMm => horizontal.requiredPerMm;

  final List<Check> checks;

  bool get pass => checks.every((c) => c.verdict != CheckVerdict.fail);
}

DeepBeamDesign designDeepBeam(DeepBeamInput i) {
  final spanToDepth = i.clearSpanMm / i.effectiveDepthMm;
  final limit = i.continuous
      ? kDeepBeamRatioContinuous
      : kDeepBeamRatioSimplySupported;
  final isDeep = spanToDepth <= limit;

  // The critical section, 4-2-2-7-1-ب: 0.15 l_n under a uniform load, 0.50 a
  // under a concentrated one, and never past d/2.
  final fromClause = i.pointLoadDistanceMm != null
      ? 0.50 * i.pointLoadDistanceMm!
      : 0.15 * i.clearSpanMm;
  final cap = i.effectiveDepthMm / 2;
  final critical = fromClause < cap ? fromClause : cap;

  // Eq [4-56-أ]: q_u = Q_u/(b g), g the smaller of d and l_n.
  final g = i.effectiveDepthMm < i.clearSpanMm
      ? i.effectiveDepthMm
      : i.clearSpanMm;
  final qu = i.widthMm * g > 0 ? i.quN / (i.widthMm * g) : double.nan;

  final deltaD = deepBeamDeltaD(spanToDepth);
  final deltaDc = deepBeamDeltaDc(
    muNmm: i.muNmm,
    quN: i.quN,
    dMm: i.effectiveDepthMm,
  );

  // Eq [4-56-د]: the uncracked concrete never above 0.30 sqrt(f_cu/gamma_c).
  final uncrackedCap = 0.30 * _sqrt(i.fcuNPerMm2 / i.gammaC);
  final qcu = i.qcuOrdinaryNPerMm2 * deltaDc;
  final qcuCapped = qcu < uncrackedCap ? qcu : uncrackedCap;

  // Eq [4-56-هـ] with the cracked limit of 0.23 sqrt(f_cu/gamma_c).
  final crackedCap = 0.23 * _sqrt(i.fcuNPerMm2 / i.gammaC);
  final qcuCracked = qcuCapped < crackedCap ? qcuCapped : crackedCap;
  // Reported as it comes out, never clamped: a q_su at or under zero says the
  // concrete alone carries the shear, and a negative one is a real reading
  // about the section, not an arithmetic leftover to be tidied away.
  final qsu = qu - qcuCracked;

  final deltaH = deepBeamDeltaH(spanToDepth);
  final deltaV = deepBeamDeltaV(spanToDepth);

  final quMax = i.quMaxOrdinaryNPerMm2 * deltaD;

  // ---- The web steel, 4-2-2-7-1-ك ---------------------------------------
  //
  // The clause names a grade, so the grade is where the ratio comes from, and
  // f_y that is neither of the two gets the milder (larger) ratio and a REVIEW
  // rather than a silent pick.
  final fy = i.fyNPerMm2;
  final isHighGrade = fy >= kDeepBeamHighStrengthFyMin;
  final isMildGrade = fy > 0 && fy <= kDeepBeamMildSteelFyMax;
  final betweenGrades =
      fy > kDeepBeamMildSteelFyMax && fy < kDeepBeamHighStrengthFyMin;
  final belowLowestGrade = fy > 0 && fy < kDeepBeamMildSteelFyMax;
  final grade = isHighGrade
      ? DeepBeamSteelGrade.highStrength
      : (isMildGrade ? DeepBeamSteelGrade.mild : null);
  final minRatio = isHighGrade ? kDeepBeamMinRatioHigh : kDeepBeamMinRatioMild;

  // The steel the shear asks for, [4-56-ح] and [4-56-ز]:
  //   q_suv = (A_v/s_v) f_y/(b gamma_s)  ->  A_v/s_v = q_su delta_v b gamma_s/f_y
  final fyd = i.gammaS > 0 ? fy / i.gammaS : double.nan;
  final shearNeedsSteel = qsu > 0 && fyd.isFinite && fyd > 0;
  final avFromShear =
      shearNeedsSteel ? qsu * deltaV * i.widthMm / fyd : 0.0;
  final ahFromShear =
      shearNeedsSteel ? qsu * deltaH * i.widthMm / fyd : 0.0;

  final vertical = _webSteel(
    fromRatio: minRatio * i.widthMm,
    fromShear: avFromShear,
    barDiameterMm: i.verticalBarDiameterMm,
    legs: i.verticalLegs,
  );
  final horizontal = _webSteel(
    fromRatio: minRatio * i.widthMm,
    fromShear: ahFromShear,
    barDiameterMm: i.horizontalBarDiameterMm,
    legs: i.horizontalLegs,
  );

  final gradeNote = isHighGrade
      ? 'f_y = ${fy.toStringAsFixed(0)} N/mm2 is at or over 350, the first '
            'grade of the high-strength family (B350DWR), so the ratio is 0.0025'
      : (betweenGrades
            ? 'f_y = ${fy.toStringAsFixed(0)} N/mm2 lies between 240 (B240) and '
                  '350 (B350DWR), and the clause writes a ratio for the two '
                  'grades and none between them: the mild ratio 0.0030 is '
                  'taken, the larger of the two, and the row stays REVIEW until '
                  'the steel is one of the two grades'
            : (belowLowestGrade
                  ? 'f_y = ${fy.toStringAsFixed(0)} N/mm2 is under 240, the '
                        'lowest grade in the code (B240): the mild ratio 0.0030 '
                        'is taken and the row stays REVIEW'
                  : 'f_y = ${fy.toStringAsFixed(0)} N/mm2 is at or under 240, the '
                        'lowest grade in the code (B240), so the ratio is 0.0030'));
  final gradeVerdict = fy <= 0
      ? CheckVerdict.notComputed
      : (isHighGrade || isMildGrade ? CheckVerdict.pass : CheckVerdict.review);

  String steelNote(
    DeepBeamWebSteel w,
    String symbol,
    String split,
    String ratioName,
  ) {
    final fromRatio = w.fromRatioPerMm;
    final fromShear = w.fromShearPerMm;
    final which = w.shearGoverns ? 'the shear governs' : 'the ratio governs';
    // The floor is written on the ratio and not on b d: 4-2-2-7-1-ك holds
    // A/(b s), which is steel per millimetre of beam over the width, so the
    // number it gives here is an area per length and never an area per depth.
    final ratioTerm =
        '\u2066the\u2069 \u2066floor\u2069 \u2066of\u2069 4-2-2-7-1-ك \u2066holds\u2069 \u2066$ratioName\u2069 \u2066at\u2069 ${minRatio.toStringAsFixed(4)}, '
        'so the steel alone needs ${minRatio.toStringAsFixed(4)} x '
        '${i.widthMm.toStringAsFixed(0)} = ${fromRatio.toStringAsFixed(3)} '
        'mm2/mm';
    final shearTerm = shearNeedsSteel
        ? 'the shear needs q_su $split b gamma_s/f_y = '
              '${qsu.toStringAsFixed(4)} x $split x '
              '${i.widthMm.toStringAsFixed(0)} x '
              '${i.gammaS.toStringAsFixed(2)}/${fy.toStringAsFixed(0)} = '
              '${fromShear.toStringAsFixed(3)} mm2/mm from [$symbol]'
        : 'the concrete alone carries the shear, so q_su is not over zero and '
              '[$symbol] adds nothing';
    return 'A/(b s) is the ratio and not A/(b d): $ratioTerm; $shearTerm; the '
        'larger is ${w.requiredPerMm.toStringAsFixed(3)} mm2/mm, and $which';
  }

  String spacingNote(DeepBeamWebSteel w, String direction) {
    if (w.spacingMm == null) {
      return 'no bar stated for the $direction web steel, so no spacing is '
          'designed: the required A/s above is what the detailer works from';
    }
    final bar = w.barDiameterMm!.toStringAsFixed(0);
    final area = w.legs * 3.141592653589793 * w.barDiameterMm! * w.barDiameterMm! / 4;
    final governor = w.governor == DeepBeamSpacingGovernor.maxSpacing
        ? 'the 200 mm ceiling of 4-2-2-7-1-ك governs: the steel alone would '
              'allow ${w.spacingFromSteelMm!.toStringAsFixed(0)} mm'
        : 'the steel governs: ${w.spacingFromSteelMm!.toStringAsFixed(0)} mm is '
              'inside the 200 mm ceiling, which does not bind';
    return '${w.legs} x $bar mm give ${area.toStringAsFixed(1)} mm2 a set, so '
        's = ${area.toStringAsFixed(1)}/${w.requiredPerMm.toStringAsFixed(3)} = '
        '${w.spacingFromSteelMm!.toStringAsFixed(0)} mm; $governor; written '
        'down to ${w.spacingMm!.toStringAsFixed(0)} mm';
  }

  Check spacingCheck(
    String id,
    DeepBeamWebSteel w,
    String name,
    String direction,
    String symbol,
  ) {
    final s = w.spacingMm;
    final verdict = s == null
        ? CheckVerdict.notComputed
        : (s < kDeepBeamMinBuildableSpacingMm
              ? CheckVerdict.review
              : CheckVerdict.pass);
    return Check(
      id: id,
      nameKey: name,
      value: s,
      limit: kDeepBeamMaxSpacingMm,
      unit: 'mm',
      atMost: true,
      verdict: verdict,
      source: const SourceRef.code('4-2-2-7-1-ك', page: '4-42'),
      fillInEn: s == null
          ? 'the bar diameter of the $direction web steel'
          : '',
      fillInAr: s == null
          ? 'the bar diameter of the $direction web steel'
          : '',
      noteEn: s != null && s < kDeepBeamMinBuildableSpacingMm
          ? '${spacingNote(w, direction)}. Under '
                '${kDeepBeamMinBuildableSpacingMm.toStringAsFixed(0)} mm the '
                'bars and the gap beside them do not fit: a larger bar or more '
                'than one row of legs, and the row stays REVIEW'
          : spacingNote(w, direction),
      noteAr: s != null && s < kDeepBeamMinBuildableSpacingMm
          ? '${spacingNote(w, direction)}. Under '
                '${kDeepBeamMinBuildableSpacingMm.toStringAsFixed(0)} mm the '
                'bars and the gap beside them do not fit'
          : spacingNote(w, direction),
    );
  }

  final checks = <Check>[
    Check(
      id: 'deep.isDeep',
      nameKey: 'The beam is deep',
      qualitative: true,
      value: spanToDepth,
      limit: limit,
      provided: spanToDepth,
      requirement: limit,
      verdict: isDeep ? CheckVerdict.pass : CheckVerdict.notApplicable,
      source: const SourceRef.code('4-2-2-7-1-أ', page: '4-40'),
      noteEn: isDeep
          ? 'l/d = ${spanToDepth.toStringAsFixed(2)} is at or under $limit'
          : 'l/d = ${spanToDepth.toStringAsFixed(2)} is over $limit: this is an '
                'ordinary beam and the clause does not apply',
      noteAr: isDeep
          ? 'l/d = ${spanToDepth.toStringAsFixed(2)} is at or under $limit'
          : 'l/d = ${spanToDepth.toStringAsFixed(2)} is over $limit: an ordinary beam',
    ),
    Check(
      id: 'deep.shearStress',
      nameKey: 'Shear stress against the raised ceiling',
      value: qu,
      limit: quMax,
      unit: 'N/mm2',
      atMost: true,
      verdict: qu.isNaN
          ? CheckVerdict.notComputed
          : (qu <= quMax ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('4-2-2-7-1-ج', page: '4-40'),
      noteEn:
          '\u2066q_u\u2069 = \u2066Q_u\u2069/\u2066(\u2066b\u2069 \u2066g\u2069)\u2069 \u2066with\u2069 \u2066g\u2069 = ${g.toStringAsFixed(0)} \u2066mm\u2069, \u2066Eq\u2069 [4-56-أ]; '
          'the ceiling is Eq (4-27) times delta_d = ${deltaD.toStringAsFixed(3)}, '
          'Eq [4-56-ب]',
      noteAr:
          '\u2066q_u\u2069 = \u2066Q_u\u2069/\u2066(\u2066b\u2069 \u2066g\u2069)\u2069 \u2066with\u2069 \u2066g\u2069 = ${g.toStringAsFixed(0)} \u2066mm\u2069, \u2066Eq\u2069 [4-56-أ]; \u2066the\u2069 '
          'ceiling is Eq (4-27) times delta_d = ${deltaD.toStringAsFixed(3)}, '
          'Eq [4-56-ب]',
    ),
    Check(
      id: 'deep.concreteShear',
      nameKey: 'Concrete shear capacity in a deep beam',
      value: qcuCapped,
      limit: uncrackedCap,
      unit: 'N/mm2',
      atMost: true,
      verdict: qcuCapped.isNaN
          ? CheckVerdict.notComputed
          : (qcuCapped <= uncrackedCap ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('4-2-2-7-1-هـ', page: '4-40'),
      noteEn:
          'Eq (4-29) times delta_dc = ${deltaDc.toStringAsFixed(3)}, capped at '
          '0.30 sqrt\u2066(f_cu/gamma_c)\u2069, Eq [4-56-د]',
      noteAr:
          'Eq (4-29) times delta_dc = ${deltaDc.toStringAsFixed(3)}, capped at '
          '0.30 sqrt\u2066(f_cu/gamma_c)\u2069, Eq [4-56-د]',
    ),
    Check(
      id: 'deep.steelShear',
      nameKey: 'Shear the steel has to carry',
      value: qsu,
      limit: null,
      unit: 'N/mm2',
      qualitative: true,
      // The row states the shear the steel has to carry; nothing on this row
      // compares it, so it is a REVIEW and not a pass.
      verdict: qsu > 0 ? CheckVerdict.review : CheckVerdict.notApplicable,
      source: const SourceRef.code('4-2-2-7-1-و', page: '4-40'),
      noteEn: qsu > 0
          ? 'q_su = q_u - q_cu\u2066(cracked)\u2069, Eq [4-56-هـ], with q_cu\u2066(cracked)\u2069 capped '
                'at 0.23 sqrt(f_cu/gamma_c); split delta_h ${deltaH.toStringAsFixed(3)} '
                'and delta_v ${deltaV.toStringAsFixed(3)}'
          : 'the concrete alone carries it, so the steel is the minimum of '
                '4-2-2-7-1-ك',
      noteAr: qsu > 0
          ? 'q_su = q_u - q_cu\u2066(cracked)\u2069, Eq [4-56-هـ], capped at 0.23 '
                'sqrt(f_cu/gamma_c); split delta_h ${deltaH.toStringAsFixed(3)} '
                'and delta_v ${deltaV.toStringAsFixed(3)}'
          : 'the concrete alone carries it, so the steel is the minimum',
    ),
    // ---- The web steel the clause asks for, 4-2-2-7-1-ك, ص.4-42 ----------
    //
    // Three facts and no fourth: which grade the ratio was taken for and why,
    // what each direction needs, and the spacing that comes of a stated bar.
    // None of these rows holds a provided area - this engine is given none - so
    // none of them is a pass over steel that was placed.
    Check(
      id: 'deep.minWebGrade',
      nameKey: 'The grade the minimum web steel is taken for',
      qualitative: true,
      value: fy > 0 ? fy : null,
      limit: null,
      unit: 'N/mm2',
      valueText: grade == DeepBeamSteelGrade.highStrength
          ? 'high strength'
          : 'mild',
      verdict: gradeVerdict,
      source: const SourceRef.code('4-2-2-7-1-ك', page: '4-42'),
      fillInEn: fy <= 0 ? 'the web steel yield strength f_y' : '',
      fillInAr: fy <= 0 ? 'the web steel yield strength f_y' : '',
      noteEn:
          '$gradeNote. The two numbers are the grades of page 2-15, the ones '
          '4-2-2-7-1-ك is written for and not a threshold the clause prints, and '
          'the app splits at the same two in development_length.dart',
      noteAr:
          '$gradeNote. The two numbers are the grades of page 2-15, the ones '
          '4-2-2-7-1-ك is written for',
    ),
    Check(
      id: 'deep.verticalWebSteel',
      nameKey: 'Vertical web steel A_v/s_v',
      value: vertical.requiredPerMm,
      limit: null,
      unit: 'mm2/mm',
      qualitative: true,
      // The clause gives the area this direction needs; this design holds no
      // provided area to hold it against, so the row states the number and
      // stays in REVIEW. A green row over a number nothing compared is a check
      // that never happened.
      verdict: vertical.requiredPerMm.isFinite && vertical.requiredPerMm > 0
          ? CheckVerdict.review
          : CheckVerdict.notComputed,
      source: const SourceRef.code('4-2-2-7-1-ك', page: '4-42'),
      fillInEn: vertical.requiredPerMm > 0 ? '' : 'f_y and gamma_s',
      fillInAr: vertical.requiredPerMm > 0 ? '' : 'f_y and gamma_s',
      noteEn: steelNote(vertical, '4-56-ح', 'delta_v', 'A_v/(b s_v)'),
      noteAr: steelNote(vertical, '4-56-ح', 'delta_v', 'A_v/(b s_v)'),
    ),
    Check(
      id: 'deep.horizontalWebSteel',
      nameKey: 'Horizontal web steel A_h/s_h',
      value: horizontal.requiredPerMm,
      limit: null,
      unit: 'mm2/mm',
      qualitative: true,
      verdict: horizontal.requiredPerMm.isFinite && horizontal.requiredPerMm > 0
          ? CheckVerdict.review
          : CheckVerdict.notComputed,
      source: const SourceRef.code('4-2-2-7-1-ك', page: '4-42'),
      fillInEn: horizontal.requiredPerMm > 0 ? '' : 'f_y and gamma_s',
      fillInAr: horizontal.requiredPerMm > 0 ? '' : 'f_y and gamma_s',
      noteEn: steelNote(horizontal, '4-56-ز', 'delta_h', 'A_h/(b s_h)'),
      noteAr: steelNote(horizontal, '4-56-ز', 'delta_h', 'A_h/(b s_h)'),
    ),
    spacingCheck(
      'deep.verticalSpacing',
      vertical,
      'Vertical web bar spacing s_v',
      'vertical',
      '4-56-ح',
    ),
    spacingCheck(
      'deep.horizontalSpacing',
      horizontal,
      'Horizontal web bar spacing s_h',
      'horizontal',
      '4-56-ز',
    ),
  ];

  return DeepBeamDesign(
    isDeep: isDeep,
    criticalSectionMm: critical,
    quNPerMm2: qu,
    deltaD: deltaD,
    deltaDc: deltaDc,
    qcuCappedNPerMm2: qcuCapped,
    qsuNPerMm2: qsu,
    deltaH: deltaH,
    deltaV: deltaV,
    minRatio: minRatio,
    grade: grade,
    vertical: vertical,
    horizontal: horizontal,
    checks: checks,
  );
}

/// One direction of web steel: the larger of the clause's minimum ratio and the
/// shear share of [4-56-ح]/[4-56-ز], then the spacing a stated bar gives.
DeepBeamWebSteel _webSteel({
  required double fromRatio,
  required double fromShear,
  required double? barDiameterMm,
  required int legs,
}) {
  final requiredPerMm = fromShear > fromRatio ? fromShear : fromRatio;
  final bar = barDiameterMm;
  final area = bar != null && bar > 0 && legs > 0
      ? legs * 3.141592653589793 * bar * bar / 4
      : null;
  final spacingFromSteel = area != null && requiredPerMm > 0
      ? area / requiredPerMm
      : null;

  double? spacing;
  DeepBeamSpacingGovernor? governor;
  if (spacingFromSteel != null) {
    // The ceiling first, because it is the clause's and not the detailer's:
    // a spacing the steel would allow at 447 mm is written as 200 and the row
    // says the ceiling is what set it.
    final capped = spacingFromSteel <= kDeepBeamMaxSpacingMm
        ? spacingFromSteel
        : kDeepBeamMaxSpacingMm;
    governor = spacingFromSteel <= kDeepBeamMaxSpacingMm
        ? DeepBeamSpacingGovernor.steel
        : DeepBeamSpacingGovernor.maxSpacing;
    final stepped =
        (capped / kDeepBeamSpacingStepMm).floorToDouble() * kDeepBeamSpacingStepMm;
    // Below one step there is nothing to round down to, and a spacing of zero
    // is not a spacing: the number the steel gives is written as it is and the
    // row says it cannot be built.
    spacing = stepped >= kDeepBeamSpacingStepMm ? stepped : capped;
  }

  return DeepBeamWebSteel(
    requiredPerMm: requiredPerMm,
    fromRatioPerMm: fromRatio,
    fromShearPerMm: fromShear,
    barDiameterMm: bar,
    legs: legs,
    spacingFromSteelMm: spacingFromSteel,
    spacingMm: spacing,
    governor: governor,
  );
}

double _sqrt(double v) {
  if (v <= 0) return 0;
  var x = v;
  for (var i = 0; i < 40; i++) {
    x = 0.5 * (x + v / x);
  }
  return x;
}
