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

/// What the design needs.
/// The shear and the moment at the section 4-2-2-7-1-ب asks the deep beam to be
/// checked at, from the design's own values at the support face.
///
/// The clause checks at 0.15 l_n under a uniform load (and never past d/2); the
/// beam engine designs at the face. For a uniform load w over the length x to
/// that section, the free body cut from the support gives
///
///   V(x) = V_face - w x
///   M(x) = M_face - V_face x + w x^2 / 2
///
/// This is arithmetic on the design's numbers, so it lives here and not on a
/// page: a screen that made the step would be a second statement of the clause.
({double quN, double muNmm}) deepBeamCriticalActions({
  required double shearAtFaceKN,
  required double momentAtFaceKNm,
  required double wKNm,
  required double clearSpanMm,
  required double effectiveDepthMm,
}) {
  final double fromClause = 0.15 * clearSpanMm;
  final double cap = effectiveDepthMm / 2;
  final double xMm = fromClause < cap ? fromClause : cap;
  final double xM = xMm / 1000;
  final double vKN = shearAtFaceKN - wKNm * xM;
  final double mKNm = momentAtFaceKNm - shearAtFaceKN * xM + wKNm * xM * xM / 2;
  return (quN: vKN * 1000, muNmm: mKNm * 1e6);
}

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

  final checks = <Check>[
    Check(
      nameKey: 'The beam is deep',
      qualitative: true,
      value: spanToDepth,
      limit: limit,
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
          'q_u = Q_u/(b g) with g = ${g.toStringAsFixed(0)} mm, Eq [4-56-أ]; '
          'the ceiling is Eq (4-27) times delta_d = ${deltaD.toStringAsFixed(3)}, '
          'Eq [4-56-ب]',
      noteAr:
          'q_u = Q_u/(b g) with g = ${g.toStringAsFixed(0)} mm, Eq [4-56-أ]; the '
          'ceiling is Eq (4-27) times delta_d = ${deltaD.toStringAsFixed(3)}, '
          'Eq [4-56-ب]',
    ),
    Check(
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
          '0.30 sqrt(f_cu/gamma_c), Eq [4-56-د]',
      noteAr:
          'Eq (4-29) times delta_dc = ${deltaDc.toStringAsFixed(3)}, capped at '
          '0.30 sqrt(f_cu/gamma_c), Eq [4-56-د]',
    ),
    Check(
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
          ? 'q_su = q_u - q_cu(cracked), Eq [4-56-هـ], with q_cu(cracked) capped '
                'at 0.23 sqrt(f_cu/gamma_c); split delta_h ${deltaH.toStringAsFixed(3)} '
                'and delta_v ${deltaV.toStringAsFixed(3)}'
          : 'the concrete alone carries it, so the steel is the minimum of '
                '4-2-2-7-1-ك',
      noteAr: qsu > 0
          ? 'q_su = q_u - q_cu(cracked), Eq [4-56-هـ], capped at 0.23 '
                'sqrt(f_cu/gamma_c); split delta_h ${deltaH.toStringAsFixed(3)} '
                'and delta_v ${deltaV.toStringAsFixed(3)}'
          : 'the concrete alone carries it, so the steel is the minimum',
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
    checks: checks,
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
