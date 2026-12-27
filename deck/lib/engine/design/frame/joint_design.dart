/// One beam-column joint, designed: the shear, the confinement, the anchorage
/// and the ties, in one value, with the check that governs it named.
///
/// An engineer reading a joint drawing asks one question before the numbers:
/// what is this joint governed by - the concrete's confinement, the beam's
/// anchorage, or the straightness of the bar? A drawing that prints the numbers
/// and not the answer makes him redo the calculation to find out. The answer is
/// computed here, once, from the checks themselves: each check reports its own
/// utilisation, and the largest one governs.
///
/// Every check is the clause's own function in joint_shear.dart; this file adds
/// nothing to them but the comparison between them.
library;

import './joint_shear.dart';

/// What governs the joint.
enum JointGoverns {
  /// The beam does not confine three quarters of the joint face, so kj drops.
  confinement,

  /// The joint shear is over the concrete's capacity and the ties carry it.
  shear,

  /// The beam's bar does not develop in the depth available: a hook is needed.
  anchorage,

  /// The hook's own vertical leg is longer than the member allows.
  straightness,
}

extension JointGovernsText on JointGoverns {
  String get label => switch (this) {
    JointGoverns.confinement => 'confinement',
    JointGoverns.shear => 'joint shear',
    JointGoverns.anchorage => 'anchorage',
    JointGoverns.straightness => 'straightness',
  };
}

/// The joint, designed and judged.
class JointDesign {
  const JointDesign({
    required this.beamWidthMm,
    required this.beamDepthMm,
    required this.columnWidthMm,
    required this.columnDepthMm,
    required this.fcuMPa,
    required this.fyMPa,
    required this.phiBeamMm,
    required this.phiTieMm,
    required this.qjuKN,
    required this.kj,
    required this.ajMm2,
    required this.capacityKN,
    required this.shearUtilisation,
    required this.shearPass,
    required this.confinementOk,
    required this.confinementRatio,
    required this.ldhMm,
    required this.ldhAvailableMm,
    required this.ldhUtilisation,
    required this.tieSpacingMm,
    required this.tieFirstMm,
    required this.tieRequiredMm2,
    required this.tiePhiMm,
    required this.tieLegs,
    required this.tieAreaMm2,
    required this.tieBlocked,
    required this.governs,
    required this.governsBecause,
    required this.beamDeeperThanColumn,
    required this.warningKey,
    required this.warningArgs,
    required this.governsClauseKey,
    required this.governsClauseArgs,
    required this.governsUtilisation,
  });

  final double beamWidthMm, beamDepthMm, columnWidthMm, columnDepthMm;
  final double fcuMPa, fyMPa;
  final double phiBeamMm, phiTieMm;

  /// The joint shear demand and what carries it.
  final double qjuKN, kj, ajMm2, capacityKN, shearUtilisation;
  final bool shearPass;

  /// The beam's own confinement of the joint face.
  final bool confinementOk;
  final double confinementRatio;

  /// The anchorage the code asks for, and the depth the member gives it.
  final double ldhMm, ldhAvailableMm, ldhUtilisation;

  /// The ties in the joint zone.
  final double tieSpacingMm, tieFirstMm, tieRequiredMm2;
  final double tiePhiMm;
  final int tieLegs;
  final double tieAreaMm2;
  final String? tieBlocked;

  /// A geometry the drawing has to warn about: a beam deeper than the column it
  /// frames into is a joint whose beam hangs below the slab line, and a drawing
  /// that hides that is a drawing of a different joint.
  final bool beamDeeperThanColumn;
  final String? warningKey;
  final List<String> warningArgs;

  final JointGoverns governs;

  /// The sentence a drawing prints under the numbers, in English: what
  /// governs, and the figure that decided it.
  final String governsBecause;

  /// The same figure as a sentence key and its values, so a sheet in another
  /// language is built from a translation of the whole sentence and not from
  /// English with Arabic wrapped round it. [governsClauseKey] carries `{0}`,
  /// `{1}`; the values are the numbers, Latin, with the unit the code uses.
  final String governsClauseKey;
  final List<String> governsClauseArgs;

  /// How close the governing check is to its limit: over 1 is a failure.
  final double governsUtilisation;

  /// The ties the joint needs at all: a joint that passes on the concrete's own
  /// capacity is still tied, but nothing in it is being carried by the ties.
  bool get tiesCarry => shearUtilisation > 0.7;
}

/// Designs one joint and says what governs it.
///
/// [ldhAvailableMm] is the straight length the beam's bar has inside the column
/// before it must hook: the column depth less the cover and the tie, which the
/// caller measures off the member. It is an input and not a guess here, because
/// it comes from the geometry the drawing is of.
JointDesign designJoint({
  required double beamWidthMm,
  required double beamDepthMm,
  required double columnWidthMm,
  required double columnDepthMm,
  required double fcuMPa,
  required double fyMPa,
  required double phiBeamMm,
  required double phiTieMm,
  required double qjuKN,
  required double ldhAvailableMm,
  double gammaC = 1.5,
  double gammaS = 1.15,
  double fystMPa = 400,
  JointColumnPosition position = JointColumnPosition.continuous,
  JointConfinement confinement = JointConfinement.fourFaces,
  JointType type = JointType.type1,
}) {
  final kj = jointKj(position: position, confinement: confinement);
  final kjValue = type == JointType.type1 ? kj.type1 : kj.type2;

  final area = jointEffectiveArea(
    beamWidthMm: beamWidthMm,
    columnWidthMm: columnWidthMm,
    columnDepthMm: columnDepthMm,
    // A beam centred on the column: the distance from its axis to the column's
    // face is half the difference. The caller who knows otherwise passes it.
    beamAxisToColumnFaceMm: (columnWidthMm - beamWidthMm) / 2,
  );
  final aj = area.ajMm2;

  final shear = jointShearCheck(
    qjuKN: qjuKN,
    kj: kjValue,
    ajMm2: aj,
    fcuMPa: fcuMPa,
    gammaC: gammaC,
  );

  final conf = jointConfinementCheck(
    beamAreaMm2: beamWidthMm * beamDepthMm,
    jointFaceAreaMm2: columnWidthMm * columnDepthMm,
  );

  final hook = hookDevelopmentLength(
    fyMPa: fyMPa,
    fcuMPa: fcuMPa,
    phiMm: phiBeamMm,
    gammaC: gammaC,
    gammaS: gammaS,
  );

  final spacing = criticalStirrupSpacing(
    phiLongMm: phiBeamMm,
    phiTieMm: phiTieMm,
    bMinMm: [
      beamWidthMm,
      columnWidthMm,
      columnDepthMm,
    ].reduce((a, b) => a < b ? a : b),
  );

  final stirrup = jointStirrupArea(
    sMm: spacing.s5Mm,
    y1Mm: columnDepthMm,
    agMm2: columnWidthMm * columnDepthMm,
    akMm2: (columnWidthMm - 2 * 40) * (columnDepthMm - 2 * 40),
    fcuMPa: fcuMPa,
    fystMPa: fystMPa,
    gammaC: gammaC,
    gammaS: gammaS,
  );

  final proposal = stirrupProposal(requiredMm2: stirrup.requiredMm2);

  // The four checks, each as its own utilisation: over 1 is a failure, and the
  // largest is the one the joint is really being designed by.
  final ldhUtil = ldhAvailableMm <= 0 ? 2.0 : hook.ldhMm / ldhAvailableMm;
  final confUtil = conf.ok ? 0.0 : 1.0 / (conf.ratio <= 0 ? 1e-9 : conf.ratio);
  final verticalUtil = beamDepthMm <= 0
      ? 2.0
      : hook.verticalMm / (beamDepthMm - 2 * 40);

  // The sentence a drawing prints is a comparison, not a verdict: a joint whose
  // every check is under its limit is still governed by the check closest to
  // it, and saying "l_dh 249 mm against 520 mm available" without the ratio
  // reads as a failure.
  String becauseFor(String text, double util) =>
      '$text (${util.toStringAsFixed(2)} of the limit'
      '${util > 1 ? ', over it' : ''})';

  var governs = JointGoverns.shear;
  var worst = shear.utilisation;
  var clauseKey = 'q_uj {0} × the concrete capacity {1} kN';
  var clauseArgs = <String>[
    shear.utilisation.toStringAsFixed(2),
    shear.capacityKN.toStringAsFixed(0),
  ];
  var because = becauseFor(
    'q_uj ${shear.utilisation.toStringAsFixed(2)} × the concrete capacity '
    '${shear.capacityKN.toStringAsFixed(0)} kN',
    shear.utilisation,
  );
  if (confUtil > worst) {
    governs = JointGoverns.confinement;
    worst = confUtil;
    clauseKey = 'the beam is {0} % of the joint face, under the 75 % that '
        'confines it';
    clauseArgs = [(conf.ratio * 100).toStringAsFixed(0)];
    because = becauseFor(
      'the beam is ${(conf.ratio * 100).toStringAsFixed(0)} % of the joint '
      'face, under the 75 % that confines it',
      confUtil,
    );
  }
  if (ldhUtil > worst) {
    governs = JointGoverns.anchorage;
    worst = ldhUtil;
    clauseKey = 'l_dh {0} mm of {1} mm available';
    clauseArgs = [
      hook.ldhMm.toStringAsFixed(0),
      ldhAvailableMm.toStringAsFixed(0),
    ];
    because = becauseFor(
      'l_dh ${hook.ldhMm.toStringAsFixed(0)} mm of '
      '${ldhAvailableMm.toStringAsFixed(0)} mm available',
      ldhUtil,
    );
  }
  if (verticalUtil > worst) {
    governs = JointGoverns.straightness;
    worst = verticalUtil;
    clauseKey = 'the hook needs {0} mm of depth and the beam has {1} mm';
    clauseArgs = [
      hook.verticalMm.toStringAsFixed(0),
      (beamDepthMm - 80).toStringAsFixed(0),
    ];
    because = becauseFor(
      'the hook needs ${hook.verticalMm.toStringAsFixed(0)} mm of depth and '
      'the beam has ${(beamDepthMm - 80).toStringAsFixed(0)} mm',
      verticalUtil,
    );
  }

  final tie = proposal.simplest;
  return JointDesign(
    beamWidthMm: beamWidthMm,
    beamDepthMm: beamDepthMm,
    columnWidthMm: columnWidthMm,
    columnDepthMm: columnDepthMm,
    fcuMPa: fcuMPa,
    fyMPa: fyMPa,
    phiBeamMm: phiBeamMm,
    phiTieMm: phiTieMm,
    qjuKN: qjuKN,
    kj: kjValue,
    ajMm2: aj,
    capacityKN: shear.capacityKN,
    shearUtilisation: shear.utilisation,
    shearPass: shear.pass,
    confinementOk: conf.ok,
    confinementRatio: conf.ratio,
    ldhMm: hook.ldhMm,
    ldhAvailableMm: ldhAvailableMm,
    ldhUtilisation: ldhUtil,
    tieSpacingMm: spacing.s5Mm,
    tieFirstMm: spacing.firstMm,
    tieRequiredMm2: stirrup.requiredMm2,
    tiePhiMm: tie?.phiMm ?? 0,
    tieLegs: tie?.legs ?? 0,
    tieAreaMm2: tie?.areaMm2 ?? 0,
    tieBlocked: proposal.blocked,
    beamDeeperThanColumn: beamDepthMm > columnDepthMm,
    warningKey: beamDepthMm > columnDepthMm
        ? 'the beam is {0} mm deep and the column {1} mm: the beam hangs below '
              'the joint'
        : null,
    warningArgs: [
      beamDepthMm.toStringAsFixed(0),
      columnDepthMm.toStringAsFixed(0),
    ],
    governs: governs,
    governsBecause: because,
    governsClauseKey: clauseKey,
    governsClauseArgs: clauseArgs,
    governsUtilisation: worst,
  );
}
