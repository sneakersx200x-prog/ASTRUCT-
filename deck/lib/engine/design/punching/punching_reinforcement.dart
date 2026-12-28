// Punching shear reinforcement: the design half of 4-2-2-3-1 (هـ), printed
// p.4-28, with the caps of p.4-29 and the two extension rules that disagree.
//
// The capacity half is not repeated here. `punching_engine.dart` already
// computes bo, alpha, lambda_s and the three q_cup terms of Eqs [4-46], and
// this file takes its numbers rather than recomputing them: two copies of one
// equation is the defect that outlives whoever wrote the second one.
//
// What is added, clause by clause, all from the print:
//
//   Eq [4-47-أ] p.4-28: q_up(cracked) = 0.12 lambda_s sqrt(f_cu/gamma_c) + q_sup
//                       and that sum must not exceed q_upmax.
//   Eq [4-47-ب] p.4-28: q_sup = A_st f_y / (s bo gamma_s), with s in the
//                       denominator - A_st is the steel at one spacing, not a
//                       total over the whole zone.
//   Eq [4-47-ج] p.4-29: q_up-max <= 0.45 sqrt(f_cu/gamma_c).
//   p.4-28:            the stirrup yield is taken as no more than 350 N/mm2.
//   p.4-26 item (د):   stirrups are used only where the slab is 250 mm or more.
//   p.4-29 item 6:     at least two rows; the reinforcement reaches at least a
//                      sixth of the larger span measured from the column axes,
//                      and not more than a quarter of the smaller span.
//   Fig (4-14-أ/ب) pp.4-30..4-31: the extension is at most 2d from the column
//                      face, the spacing is s <= d/2, and on an interior column
//                      the stirrups run in both directions.
//
// The figure and item 6 measure from different origins - the face and the axes
// - so they are not the same rule twice. The design takes the stricter of the
// two, and refuses by name when the two collide, rather than picking one and
// printing a length that satisfies neither.

import 'dart:math' as math;

import '../../results/punch_state.dart';
import 'punching_engine.dart';

/// The extension is at most this many effective depths from the column face
/// (Fig 4-14-أ/ب, pp.4-30..4-31).
const double kPunchRftFaceFactor = 2.0;

/// A sixth of the larger span, from the column axes (4-2-2-3 item 6, p.4-29).
const double kPunchRftAxesShare = 1 / 6;

/// A quarter of the smaller span, the upper bound on the same length.
const double kPunchRftLimitShare = 1 / 4;

/// The stirrup yield the print allows, p.4-28.
const double kPunchRftFyCapMpa = 350.0;

/// The thickness below which stirrups are not used, p.4-26 item (د).
const double kPunchRftMinSlabMm = 250.0;

/// The depth above which lambda_s falls below one, and the limit relaxes with
/// it. Eq [4-46] holds lambda_s = (1000/d)^0.25 <= 1, so 1000 mm is where the
/// two branches meet.
const double kPunchRftLambdaDepthMm = 1000.0;

/// Refusals, each naming the clause and page that makes it a refusal.
const String punchRftSlabThin =
    'البلاطة أسمك من ٢٥٠ مم شرط لاستخدام الكانات | the slab is thinner than '
    '250 mm, which 4-2-2-3-1 item (د), p.4-26, puts on stirrups';

const String punchRftOverMax =
    'q_up تعدّى q_upmax | q_up exceeds q_upmax of Eq [4-47-ج], p.4-29';

const String punchRftSpacing =
    's أكبر من d/2 | the spacing exceeds d/2 of Fig (4-14), p.4-30';

const String punchRftRows =
    'أقل من صفّين | fewer than two rows of stirrups, 4-2-2-3 item 6, p.4-29';

const String punchRftExtensionConflict =
    'قاعدتا الامتداد متصادمتان | the two extension rules collide: 2d from the '
    'face is longer than a quarter of the smaller span (Fig 4-14 p.4-30 against '
    '4-2-2-3 item 6 p.4-29)';

const String punchRftNotRequired =
    'التسليح غير مطلوب | q_up is inside 0.12 lambda_s sqrt(f_cu/gamma_c), so '
    'Eq [4-47-أ] needs no stirrups';

/// The notice the app owes on a deep element, where the limit relaxes with
/// depth and a reader would otherwise assume lambda_s is one.
const String punchRftDeepNotice =
    'العنصر أعمق من متر: الحد بيتخفف بالعمق، lambda_s أقل من ١ | deeper than '
    '1000 mm: lambda_s is below one in Eq [4-46], so a capacity computed with '
    'lambda_s = 1 is above the limit';

class PunchReinforcementInput {
  const PunchReinforcementInput({
    required this.punch,
    required this.config,
    required this.slabThicknessMm,
    required this.fyMpa,
    required this.gammaS,
    required this.barDiameterMm,
    required this.legsPerRow,
    required this.spacingMm,
    required this.longSpanMm,
    required this.shortSpanMm,
  });

  /// The check's own input: column type, dimensions, d and the factored force.
  final PunchInput punch;

  /// f_cu and gamma_c, from the same place the check reads them.
  final PunchConfig config;

  final double slabThicknessMm;

  /// The stirrup steel's yield, before the print's 350 cap.
  final double fyMpa;

  /// gamma_s, 1.15 in Eq [4-47-ب].
  final double gammaS;

  final double barDiameterMm;

  /// The legs one row contributes on the critical perimeter.
  final int legsPerRow;

  /// s in Eq [4-47-ب].
  final double spacingMm;

  /// The two spans the extension rules measure against.
  final double longSpanMm;
  final double shortSpanMm;

  PunchReinforcementDesign? design() => designPunchingReinforcement(this);
}

class PunchReinforcementDesign {
  const PunchReinforcementDesign({
    required this.input,
    required this.check,
    required this.fyUsedMpa,
    required this.fyCapped,
    required this.qCrackedConcrete,
    required this.qSupRequired,
    required this.qUpMax,
    required this.asRequiredMm2,
    required this.barAreaMm2,
    required this.legsRequired,
    required this.legsProvided,
    required this.qSupProvided,
    required this.spacingLimitMm,
    required this.extensionFromFaceMm,
    required this.extensionFromAxesMm,
    required this.extensionMm,
    required this.extensionLimitMm,
    required this.rowsRequired,
    required this.refusals,
    required this.state,
    required this.verdict,
  });

  final PunchReinforcementInput input;

  /// The capacity half, from the one engine that computes it.
  final PunchDesign check;

  final double fyUsedMpa;
  final bool fyCapped;

  /// 0.12 lambda_s sqrt(f_cu/gamma_c), Eq [4-47-أ].
  final double qCrackedConcrete;

  /// What the steel has to carry: q_up less the cracked concrete's share.
  final double qSupRequired;

  /// Eq [4-47-ج].
  final double qUpMax;

  /// A_st of Eq [4-47-ب] for one row at the spacing given.
  final double asRequiredMm2;
  final double barAreaMm2;
  final int legsRequired;
  final int legsProvided;

  /// q_sup the provided legs give, Eq [4-47-ب] forwards.
  final double qSupProvided;

  /// d/2, Fig (4-14).
  final double spacingLimitMm;

  /// The two extensions and the one the design uses.
  final double extensionFromFaceMm;
  final double extensionFromAxesMm;
  final double extensionMm;

  /// A quarter of the smaller span, 4-2-2-3 item 6.
  final double extensionLimitMm;

  /// The rows the extension needs at this spacing, never fewer than two.
  final int rowsRequired;

  /// Every reason the design does not pass, by name.
  final List<String> refusals;

  final PunchState state;
  final String verdict;

  bool get needsReinforcement => qSupRequired > 0;
  bool get passes => state == PunchState.pass;
}

PunchReinforcementDesign? designPunchingReinforcement(
  PunchReinforcementInput i,
) {
  final check = designPunching(i.punch, i.config);
  // No grade, no check, no design: the same refusal the check itself makes.
  if (check == null) return null;

  final d = i.punch.dMm;
  final bo = check.boMm;
  final lambdaS = check.lambdaS;
  final root = math.sqrt(i.config.fcu! / i.config.gammaC);

  final qUp = check.qupConcentric;
  final qCracked = 0.12 * lambdaS * root;
  final qSupRequired = qUp - qCracked;
  final qUpMax = 0.45 * root;

  // p.4-28: the yield is taken as no more than 350 N/mm2, and a steel above it
  // is not refused - it is used at the cap, with the cap said out loud.
  final fyUsed = math.min(i.fyMpa, kPunchRftFyCapMpa);
  final fyCapped = i.fyMpa > kPunchRftFyCapMpa;

  final barArea = math.pi / 4 * i.barDiameterMm * i.barDiameterMm;

  // Eq [4-47-ب] rearranged for A_st at the spacing given. A_st is the steel of
  // one row: s is in the denominator of the equation, so it is in the numerator
  // of this one.
  final asRequired = qSupRequired <= 0 || fyUsed <= 0 || i.spacingMm <= 0
      ? 0.0
      : qSupRequired * i.spacingMm * bo * i.gammaS / fyUsed;
  final legsRequired = barArea <= 0
      ? 0
      : (asRequired / barArea).ceil();

  final legsProvided = math.max(i.legsPerRow, legsRequired);
  final qSupProvided = (i.spacingMm <= 0 || bo <= 0)
      ? 0.0
      : legsProvided * barArea * fyUsed / (i.spacingMm * bo * i.gammaS);

  final spacingLimit = d / 2;

  // The two extension rules, kept apart because their origins are different.
  final fromFace = kPunchRftFaceFactor * d;
  final fromAxes = kPunchRftAxesShare * i.longSpanMm;
  final extension = math.max(fromFace, fromAxes);
  final extensionLimit = kPunchRftLimitShare * i.shortSpanMm;

  final rowsByLength = i.spacingMm <= 0
      ? 2
      : (extension / i.spacingMm).ceil();
  final rowsRequired = math.max(2, rowsByLength);

  final refusals = <String>[];
  if (i.slabThicknessMm < kPunchRftMinSlabMm) refusals.add(punchRftSlabThin);
  if (qUp > qUpMax) refusals.add(punchRftOverMax);
  if (qSupRequired > 0) {
    // The layout rules only bind where there is reinforcement to place.
    if (i.spacingMm > spacingLimit) refusals.add(punchRftSpacing);
    if (rowsByLength < 2) refusals.add(punchRftRows);
    if (extension > extensionLimit) refusals.add(punchRftExtensionConflict);
    // Eq [4-47-أ] with the steel provided, against the same cap.
    if (qCracked + qSupProvided > qUpMax) refusals.add(punchRftOverMax);
  }

  final PunchState state;
  final String verdict;
  if (refusals.isNotEmpty) {
    state = PunchState.fail;
    verdict = refusals.first;
  } else if (!(qSupRequired > 0)) {
    state = PunchState.pass;
    verdict = punchRftNotRequired;
  } else {
    state = PunchState.pass;
    verdict =
        'q_up ${qUp.toStringAsFixed(3)} = ${qCracked.toStringAsFixed(3)} '
        'concrete + ${qSupProvided.toStringAsFixed(3)} steel, Eq [4-47-أ]';
  }

  return PunchReinforcementDesign(
    input: i,
    check: check,
    fyUsedMpa: fyUsed,
    fyCapped: fyCapped,
    qCrackedConcrete: qCracked,
    qSupRequired: qSupRequired,
    qUpMax: qUpMax,
    asRequiredMm2: asRequired,
    barAreaMm2: barArea,
    legsRequired: legsRequired,
    legsProvided: legsProvided,
    qSupProvided: qSupProvided,
    spacingLimitMm: spacingLimit,
    extensionFromFaceMm: fromFace,
    extensionFromAxesMm: fromAxes,
    extensionMm: extension,
    extensionLimitMm: extensionLimit,
    rowsRequired: rowsRequired,
    refusals: refusals,
    state: state,
    verdict: verdict,
  );
}
