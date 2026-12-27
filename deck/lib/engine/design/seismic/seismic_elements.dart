// The two seismic clauses the wall engine did not implement, and the guide
// already described: 6-8-3-6 and 6-8-3-7 on printed p.6-93 (with Eq [6-66] on
// p.6-94).
//
// Both are answered as an [Outcome]: the design, or the refusal with its
// numbers. Neither invents a branch it cannot justify - 6-8-3-7's middle range
// is refused with the ratio and the two limits rather than being assigned to one
// side.
//
// PROVISIONAL. Both were written from the clause text the guide carries
// verbatim, not from the page: the guide has already been wrong once today - it
// said «once and a half» for the shear amplification where the page says «once
// and a quarter» - so these two are provisional until the page is read at
// 900 dpi for 6-8-3-6, 6-8-3-7 and Eq [6-66]. Nothing here should be treated as
// verified until then: the branch ratios 4 and 2, the four bars a group, and the
// 0.7 sqrt(f_cu/gamma_c) ceiling all come from the guide's transcription.
import 'dart:math' as math;

import '../../input/tools/outcome.dart';

/// Which of 6-8-3-7's two branches a coupling beam falls on.
enum CouplingBranch {
  /// Clear span / total depth >= 4: the beam meets 6-8-3-1 (أ).
  beamOf6831,

  /// Clear span / total depth <= 2: two intersecting groups of diagonal
  /// reinforcement, symmetric about midspan, as figure 6-44 draws them (ب).
  diagonalGroups,
}

/// One coupling beam between coupled shear walls, cl 6-8-3-7, p.6-93.
class CouplingBeamDesign {
  const CouplingBeamDesign({
    required this.ratio,
    required this.branch,
    required this.qCapMPa,
    required this.qDemandMPa,
    required this.diagonalAreaPerGroupMm2,
    required this.barsPerGroup,
    required this.barDiameterMm,
    required this.diagonalAngleDeg,
    required this.notes,
  });

  /// Clear span / total depth.
  final double ratio;
  final CouplingBranch branch;

  /// The clause's ceiling on the shear the diagonals may be credited with:
  /// 0.7 sqrt(f_cu/gamma_c), Eq [6-66] on p.6-94.
  final double qCapMPa;

  /// The shear the beam is asked for, N/mm2, over b x d.
  final double qDemandMPa;

  /// A_sd per group, from q_u = (2 A_sd / (b d)) (f_y/gamma_s) sin(alpha).
  final double diagonalAreaPerGroupMm2;

  /// 6-8-3-7 (د): not fewer than four bars in each group.
  final int barsPerGroup;
  final double barDiameterMm;
  final double diagonalAngleDeg;

  /// What the branch still asks of the rest of the design, in the clause's own
  /// order, so a screen can print it rather than imply the beam is finished.
  final List<String> notes;
}

/// The coupling beam, or the refusal that says why the clause cannot decide it.
///
/// [clearSpanMm] is the clear span between the wall faces and [totalDepthMm] the
/// beam's total depth: the clause's ratio is of the two, not of centre-to-centre
/// span, and not of the effective depth.
Outcome<CouplingBeamDesign> designCouplingBeam({
  required double clearSpanMm,
  required double totalDepthMm,
  required double widthMm,
  required double fcu,
  required double fy,
  required double shearKN,
  double diagonalAngleDeg = 45,
  double gammaC = 1.5,
  double gammaS = 1.15,
}) {
  if (clearSpanMm <= 0 || totalDepthMm <= 0 || widthMm <= 0) {
    return const Refused<CouplingBeamDesign>(
      code: RefusalCode.missingInputs,
      numbers: {RefusalKeys.requested: 3},
      detail: 'a coupling beam needs its clear span, its total depth and its '
          'width: 6-8-3-7, p.6-93',
    );
  }
  final ratio = clearSpanMm / totalDepthMm;
  // 6-8-3-7 (أ) at 4 and above, (ب) at 2 and below. The clause gives the range
  // between them a choice - 6-8-3-1's requirements or the diagonal groups - and
  // a choice is not an answer the engine can make for the engineer, so the
  // middle is refused with the ratio and the two limits.
  if (ratio > 2 && ratio < 4) {
    return Refused<CouplingBeamDesign>(
      code: RefusalCode.outsideRange,
      numbers: {
        RefusalKeys.actual: ratio,
        RefusalKeys.limit: 2,
        'upperLimit': 4,
      },
      detail:
          'the ratio clear span / total depth is $ratio: 6-8-3-7 (أ) covers 4 '
          'and above and (ب) covers 2 and below, and between them the clause '
          'leaves the choice between 6-8-3-1 and the diagonal groups to the '
          'engineer',
    );
  }

  final depthMm = totalDepthMm;
  final qCap = 0.7 * math.sqrt(fcu / gammaC);
  if (ratio >= 4) {
    return Settled(
      CouplingBeamDesign(
        ratio: ratio,
        branch: CouplingBranch.beamOf6831,
        qCapMPa: qCap,
        qDemandMPa: shearKN * 1000 / (widthMm * depthMm),
        diagonalAreaPerGroupMm2: 0,
        barsPerGroup: 0,
        barDiameterMm: 0,
        diagonalAngleDeg: 0,
        notes: const [
          '6-8-3-7 (أ): the beam meets the requirements of 6-8-3-1; the beam '
              'design in this app carries that clause\'s checks',
        ],
      ),
    );
  }

  // The diagonal branch. 6-8-3-7 (ب) and figure 6-44: two intersecting groups,
  // symmetric about midspan. (د) puts at least four bars in each group and
  // extends them into the wall for the anchorage length, (هـ) computes the
  // shear from the diagonals, and (و) the flexural resistance with them.
  final qDemand = shearKN * 1000 / (widthMm * depthMm);
  final sinA = math.sin(diagonalAngleDeg * math.pi / 180);
  final aSd = qDemand <= 0 || sinA <= 0
      ? 0.0
      : qDemand * widthMm * depthMm * gammaS / (2 * fy * sinA);
  const barsPerGroup = 4;
  final barArea = barsPerGroup == 0 ? 0.0 : aSd / barsPerGroup;
  // The smallest bar of the schedule whose area covers it; 40 mm is the largest
  // this asks for, and a larger one is a section the engineer has to look at.
  const schedule = [10.0, 12.0, 16.0, 20.0, 25.0, 32.0, 40.0];
  var barDia = 0.0;
  for (final d in schedule) {
    if (math.pi * d * d / 4 >= barArea) {
      barDia = d;
      break;
    }
  }
  if (qDemand > qCap) {
    return Refused<CouplingBeamDesign>(
      code: RefusalCode.notEnoughCapacity,
      numbers: {
        RefusalKeys.required: qDemand,
        RefusalKeys.provided: qCap,
        RefusalKeys.shortfall: qDemand - qCap,
        RefusalKeys.limit: 0.7,
      },
      detail:
          'the shear asked of the coupling beam is above the ceiling Eq [6-66] '
          'puts on the diagonal groups, 0.7 sqrt(f_cu/gamma_c) = '
          '${qCap.toStringAsFixed(3)} N/mm2 - p.6-94',
    );
  }
  if (barDia == 0) {
    return Refused<CouplingBeamDesign>(
      code: RefusalCode.notEnoughCapacity,
      numbers: {
        RefusalKeys.required: aSd,
        RefusalKeys.provided: barsPerGroup * math.pi * 40 * 40 / 4,
        RefusalKeys.shortfall:
            aSd - barsPerGroup * math.pi * 40 * 40 / 4,
        RefusalKeys.limit: 40,
      },
      detail:
          'four bars a group of 40 mm each do not reach the diagonal area the '
          'shear asks for; the beam is not a coupling beam this engine can '
          'detail',
    );
  }
  return Settled(
    CouplingBeamDesign(
      ratio: ratio,
      branch: CouplingBranch.diagonalGroups,
      qCapMPa: qCap,
      qDemandMPa: qDemand,
      diagonalAreaPerGroupMm2: aSd,
      barsPerGroup: barsPerGroup,
      barDiameterMm: barDia,
      diagonalAngleDeg: diagonalAngleDeg,
      notes: [
        '6-8-3-7 (ب) and figure 6-44: two intersecting groups of diagonal '
            'reinforcement, symmetric about midspan',
        '6-8-3-7 (د): $barsPerGroup bars a group, not fewer; tied with the '
            'stirrups of 6-8-2-2-2 and extended into the wall for the anchorage '
            'length',
        '6-8-3-7 (هـ): the shear is Eq [6-66], p.6-94, and its ceiling is '
            '0.7 sqrt(f_cu/gamma_c) = ${qCap.toStringAsFixed(3)} N/mm2',
        '6-8-3-7 (و): the ultimate flexural resistance counts the diagonal '
            'steel',
        '6-8-3-7 (و): the longitudinal and transverse steel meet the minima of '
            '4-2-1-2 (ج) and 4-2-1-2 (ح)',
      ],
    ),
  );
}

/// One structural element that is not part of the seismic-resisting system,
/// cl 6-8-3-6 on printed p.6-93.
///
/// The clause asks three things of such an element, and none of them is a
/// number the engine can invent: a minimum ductility, a design for the moments
/// and shears that the seismic lateral displacement puts into it (or detailing
/// that lets plastic hinges form), and transverse ties to 6-8-2-2-2 or
/// 6-8-2-2-2-1 so those hinges can form.
class NonSeismicElementDesign {
  const NonSeismicElementDesign({
    required this.ductilityStated,
    required this.designedForDisplacement,
    required this.hingeTiesDetailed,
    required this.rows,
  });

  /// (أ) whether a minimum ductility is stated for the element.
  final bool ductilityStated;

  /// (ب) whether it is designed for the moments and shears the lateral
  /// displacement produces, or detailed for plastic hinges.
  final bool designedForDisplacement;

  /// (ج) whether the transverse ties of 6-8-2-2-2 / 6-8-2-2-2-1 are detailed.
  final bool hingeTiesDetailed;

  /// The three requirements, each with what it needs and whether it is met.
  final List<String> rows;

  bool get complete =>
      ductilityStated && designedForDisplacement && hingeTiesDetailed;
}

/// What 6-8-3-6 requires of an element outside the seismic system.
///
/// Nothing here is assumed: each of the three is either stated by the caller or
/// reported as not met, and the caller's answer is what the row carries.
NonSeismicElementDesign nonSeismicElement({
  required bool ductilityStated,
  required bool designedForDisplacement,
  required bool hingeTiesDetailed,
}) => NonSeismicElementDesign(
  ductilityStated: ductilityStated,
  designedForDisplacement: designedForDisplacement,
  hingeTiesDetailed: hingeTiesDetailed,
  rows: [
    '6-8-3-6 (أ) p.6-93: a minimum ductility is ${ductilityStated ? 'stated' : 'not stated'} '
        'for an element that is not part of the seismic-resisting system but is '
        'exposed to the same deformations',
    '6-8-3-6 (ب): the element is ${designedForDisplacement ? 'designed' : 'not designed'} '
        'for the moments and shears the seismic lateral displacement produces, '
        'or detailed so plastic hinges can form',
    '6-8-3-6 (ج): transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1 so a plastic hinge '
        'can form are ${hingeTiesDetailed ? 'detailed' : 'not detailed'}',
  ],
);
