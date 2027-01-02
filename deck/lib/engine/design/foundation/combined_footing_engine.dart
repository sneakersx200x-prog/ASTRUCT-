// The combined footing of two columns, and the strap beam when he asks for one.
//
// The chain is his Combined Footing sheet's: geometry and centroid (cl 6-7-1),
// the bearing pressure (6-7-2), the rigidity gate that decides whether a linear
// pressure may be used at all (6-7-2-3, Eq [6-60a] and [6-60b]), then the
// ultimate pressure and the section table. This file carries the first three
// blocks; the section table, shear, punching and flexure follow.
//
// Every input is his (cells C7 to C35 of that sheet) and every output is checked
// against the cell he prints beside it, so the engine is a port of his sheet and
// not a second method.

import '../../input/project/combined_footing_input.dart';
import 'combined_footing_rigidity.dart';
import '../../results/footing_seismic.dart';
import '../seismic/seismic_engine.dart';
import '../../input/project/combined_footing_project.dart';

export '../../input/project/combined_footing_input.dart';
import 'dart:math' as math;



class CombinedFootingDesign {
  /// Private on purpose: this object runs the whole design in its constructor,
  /// so a footing without the soil report's pressure or without its grades
  /// cannot be a design. Every caller goes through [tryFrom], which refuses.
  CombinedFootingDesign._(
    CombinedFootingInput input,
    this.seismic,
    this.deadTotalKN,
  )
    // The haunch the project holds is a minimum on the depth, and the engine
    // read it nowhere: `minThicknessMm` was a field with a default of 300 that
    // no expression touched, so the screen refused until the project set it and
    // then designed on whatever thickness the input happened to carry. The
    // adopted depth is the greater of the two, in one place, before anything
    // else runs - so every number below, and the drawing, is the depth the
    // footing actually has.
    : i = input.copyWith(
        thicknessMm: math.max(input.thicknessMm, input.minThicknessMm),
      ) {
    _run();
  }

  /// The design, or null when the input is missing a value the project holds.
  static CombinedFootingDesign? tryFrom(
    CombinedFootingInput input, {
    FootingSeismic? seismic,
    double? deadTotalKN,
  }) => input.missing.isEmpty
      ? CombinedFootingDesign._(input, seismic, deadTotalKN)
      : null;

  final CombinedFootingInput i;

  /// The vertical seismic action, when the project has one. Null is "the
  /// project never entered the seismic page", and the two columns' axials are
  /// then not computed and say which input is missing.
  final FootingSeismic? seismic;

  /// D_total: the dead over every column of the building, kN. The vertical
  /// action is shared by it, so a column that brings less carries less.
  final double? deadTotalKN;

  /// Each column's axial under 0.90 D - Ev, and their sum, which is what the
  /// combined footing itself stands on. The two are kept apart because they are
  /// not the same number: a footing under a corner column and an interior one
  /// carries two different shares, and the sum is only the total.
  late final double? seismicAxial1KN;
  late final double? seismicAxial2KN;
  late final double? seismicAxialKN;

  /// Why the two axials are not computed, in the run's own words, or the names
  /// of the inputs that are missing.
  late final String? seismicReason;

  // Geometry and centroid.
  late final double sumServiceKn;
  late final double resultantFromC1Mm;
  late final double requiredAreaM2;
  late final double requiredLengthMm;
  late final double lengthMm;
  late final double selfWeightKn;
  late final double totalServiceKn;
  late final double a1RequiredMm;
  late final double a1Mm;
  late final double a2Mm;
  late final double centroidFromC1Mm;
  late final double eccentricityMm;
  late final double qAvgKnm2;
  late final double qMaxKnm2;
  late final double qMinKnm2;
  late final double utilisation;
  late final double effectiveDepthMm;

  // Rigidity gate, cl 6-7-2-3.
  late final double inertiaPerM;
  late final double relativeStiffnessKr;
  late final double betaPerM;
  late final double spanLimitMm;
  late final double adjacentSpacingMm;
  late final bool rigid;

  // Ultimate pressure.
  late final double totalUltimateKn;
  late final double quMaxKnm2;
  late final double quMinKnm2;

  /// The strip load the sheet's table carries: the factored column loads over
  /// the length, with the footing's own weight left out because the pressure is
  /// the net one. His C93 reads 502.994 kN/m, which is 1.4 x 3000 / 8.35.
  late final double stripLoadKnm;

  /// The section table: x, w, V and M at twenty stations along the base, with
  /// the two column loads applied where they stand. His block 8.
  late final List<({double xMm, double wKnm, double vKn, double mKnm})>
  sections;

  // Block 9, one-way shear.
  late final double s1Mm, s2Mm, s3Mm, s4Mm;
  late final double vS1Kn, vS2Kn, vS3Kn, vS4Kn;
  late final double vGovernKn;
  late final double quLongitudinalNmm2;
  late final double qcuNmm2;
  late final double shearRatioLongitudinal;
  late final double transverseProjectionMm;
  late final double transverseSectionMm;
  late final double quTransverseNmm2;
  late final double shearRatioTransverse;

  // Block 10, punching at each column.
  late final double punchingPerimeterMm;
  late final double punchingAreaM2;
  late final double netPressureAtColumnKnm2;
  late final double punchingLoadKn;
  late final double qupNmm2;
  late final double qcupANmm2, qcupBNmm2, qcupCNmm2, qcupUsedNmm2;
  late final double punchingRatio;

  // Block 11, flexure along the length.
  late final double maxSaggingKnm;
  late final double maxHoggingKnm;
  late final double flexureDepthMm;
  late final double stressBlockNmm2;
  late final double asBottomRequiredMm2;
  late final double asMinMm2;
  late final double stripMinMm2;
  late final double asAdoptedMm2;
  late final int barsLongitudinal;
  late final double barSpacingMm;

  // Block 11, the transverse direction.
  late final double transverseArmMm;
  late final double transverseMomentKnmPerM;
  late final double asTransversePerM;
  late final double asTransverseMinPerM;
  late final double asTransverseAdoptedPerM;

  /// The transverse arm the sheet appears to use, for the record: his C171
  /// 314.434 kNm/m is q_u times (B - c_y)^2 / 2, i.e. the FULL projection, and
  /// the app uses half of it, which is the physical cantilever from the column
  /// face. The two differ by a factor of four in moment, so the engine reports
  /// both rather than adopting his number.
  double get transverseMomentWithHisArm =>
      quMaxKnm2 * math.pow((i.widthMm - i.c1yMm) / 1000, 2) / 2;

  // Top steel: his sheet designs none for the hogging moment, so the app does
  // it with the same flexure routine from the top face and says it is the app's.
  late final double topDepthMm;
  late final double asTopRequiredMm2;
  late final int barsTop;
  late final double barSpacingTopMm;

  // Block 12, the strap beam.
  late final double strapMomentKnm;
  late final double strapClearSpanMm;
  late final double strapShearKn;
  late final double strapDepthMm;
  late final double asStrapMm2;
  late final double strapShearStressNmm2;
  late final double strapShearRatio;
  late final bool strapRequired;

  /// False when the moment is beyond what his strap section can carry as a
  /// singly reinforced beam: the engine then claims no steel rather than
  /// printing a zero, and the page says which number overran which.
  late final bool strapSectionAdequate;
  late final double strapMomentLimitKnm;

  /// The width the sheet's own B column carries, in m, for the pressure sums.
  double get widthM => i.widthMm / 1000;
  double get lengthM => lengthMm / 1000;

  /// The two columns' axials under 0.90 D - Ev, and their sum.
  ///
  /// The same combination the single footing takes, applied twice: each column
  /// carries Ev x (its own dead / D_total) off 0.90 x its own dead. Nothing here
  /// is averaged between the two columns, because a footing under two different
  /// columns stands on two different numbers and the sum is what it is designed
  /// for.
  void _runSeismic() {
    final double? ev = seismic?.evKN;
    final double? d1 = i.dead1Kn;
    final double? d2 = i.dead2Kn;
    final double? total = deadTotalKN;
    double? a1;
    double? a2;
    double? sum;
    String? reason;

    if (seismic == null) {
      reason = 'no seismic case: the project has no seismic input';
    } else if (ev == null) {
      reason = seismic?.reason ?? 'the seismic run produced no E_v';
    } else if (d1 == null || d2 == null) {
      reason = d1 == null
          ? (d2 == null
                ? 'not computed: the dead of both columns is not entered'
                : 'not computed: the dead of the first column is not entered')
          : 'not computed: the dead of the second column is not entered';
    } else if (total == null || total <= 0) {
      reason =
          'not computed: D_total, the dead over every column, is not entered or not above zero';
    } else {
      double? combination(double dead) => SeismicElements.combination(
        deadKN: dead,
        liveKN: 0,
        seismicKN: -ev * dead / total,
        use: seismic?.use,
      )?.stabilisingCombination;
      a1 = combination(d1);
      a2 = combination(d2);
      sum = a1 == null || a2 == null ? null : a1 + a2;
      if (sum == null) {
        reason = 'not computed: the building use the combination needs';
      }
    }

    seismicAxial1KN = a1;
    seismicAxial2KN = a2;
    seismicAxialKN = sum;
    seismicReason = reason;
  }

  void _run() {
    _runSeismic();
    sumServiceKn = i.p1Kn + i.p2Kn;
    // The resultant sits where the two loads put it, measured from column 1.
    resultantFromC1Mm = sumServiceKn == 0
        ? 0
        : (i.p1Kn * 0 + i.p2Kn * i.spacingMm) / sumServiceKn;

    final netAllowable = i.qAllKnm2! - i.concreteDensity * i.thicknessMm / 1000;
    requiredAreaM2 = netAllowable <= 0 ? 0 : sumServiceKn / netAllowable;
    requiredLengthMm = requiredAreaM2 / widthM * 1000;
    lengthMm = (requiredLengthMm / 50).ceilToDouble() * 50;

    selfWeightKn =
        widthM * lengthM * (i.thicknessMm / 1000) * i.concreteDensity;
    totalServiceKn = sumServiceKn + selfWeightKn;

    // To put the base centroid under the loads' resultant, column 1 has to stand
    // a1 from the left edge, with the base symmetric about that resultant.
    a1RequiredMm = lengthMm / 2 - resultantFromC1Mm;
    a1Mm = math.min(a1RequiredMm, i.a1MaxMm);
    a2Mm = lengthMm - a1Mm - i.spacingMm;
    centroidFromC1Mm = lengthMm / 2 - a1Mm;
    eccentricityMm = centroidFromC1Mm - resultantFromC1Mm;

    qAvgKnm2 = totalServiceKn / (widthM * lengthM);
    final e = eccentricityMm / 1000;
    final l = lengthM;
    qMaxKnm2 = qAvgKnm2 * (1 + 6 * e.abs() / l);
    qMinKnm2 = qAvgKnm2 * (1 - 6 * e.abs() / l);
    utilisation = qMaxKnm2 / i.qAllKnm2!;
    // The effective depth, measured to the centre of the bottom steel: one
    // number for the shear, the punching and the flexure.
    //
    // It used to be taken to the bar's outer face here and to its centre at
    // `flexureDepthMm` below, so one member was checked in shear and punching
    // at a depth shallower than the depth its steel was designed at - 709
    // against 717 on an 800 mm footing with a phi16, and 16 mm apart on a
    // phi32. Both are the same d, so this is where it is computed and
    // `flexureDepthMm` reads it.
    effectiveDepthMm = i.thicknessMm - i.coverMm - i.bottomBarMm / 2;

    // Rigidity: a strip one metre long, its own I per metre, against the soil.
    //
    // The rule is 6-7-3-2 and it lives in one file, combined_footing_rigidity.dart:
    // K_r = E_c I_b/(E_soil b^3) [6-60a] and beta = (K_r b/(4 E_c I))^(1/4)
    // [6-60b], both p.6-74. This engine calls it and keeps the numbers; it does
    // not restate the equations, because two copies of them are how a gate ends
    // up disagreeing with itself.
    final tM = i.thicknessMm / 1000;
    inertiaPerM = tM * tM * tM / 12;
    final bM = widthM;
    // Both moduli in N/m2, because the clause's equations are in N and m: E_c
    // 24100 kN/m2 becomes 24.1e6 N/m2 and E_soil 20000 kN/m2 becomes 20e6 N/m2.
    // Until 2027-01-02 only E_c was converted, so K_r came out 1000 times too
    // large (6.42667 where the clause's ratio is 0.00642667) and the spacing
    // limit 41.62 m where the clause gives 234.06 m. The design still said
    // "rigid", but on a ratio that was a unit error and a limit that was not the
    // clause's. The same file's own test pinned 0.00747 and 234 m from the
    // module and never compared them to what this engine produced, which is why
    // the gap lived; combined_footing_engine_rigidity_test.dart compares them.
    final ecNPerM2 = i.ecKnm2 * 1000;
    final eSoilNPerM2 = i.eSoilKnm2! * 1000;
    relativeStiffnessKr = relativeStiffness(
      ecNPerM2: ecNPerM2,
      ibM4: inertiaPerM,
      esoilNPerM2: eSoilNPerM2,
      bM: bM,
    );
    betaPerM = stiffnessBeta(
      kr: relativeStiffnessKr,
      bM: bM,
      ecITimesIM: ecNPerM2 * inertiaPerM,
    );
    spanLimitMm = rigidSpacingLimit(betaPerM) * 1000;
    adjacentSpacingMm = i.spacingMm;
    // 6-7-3, p.6-73: rigid when K_r >= 0.50 OR the adjacent spacing is under
    // the span limit - the page says either condition. The engine had 0.050, a
    // factor of ten the unsafe way: a strip that is not stiff was declared
    // stiff, and a stiff strip is designed on a linear pressure distribution the
    // clause only allows for one. It also required both conditions, which is a
    // gate stricter than the clause bolted onto a distribution looser than it.
    rigid = isRigid(
      kr: relativeStiffnessKr,
      spacingM: adjacentSpacingMm / 1000,
      beta: betaPerM,
    );

    totalUltimateKn = i.gammaF * totalServiceKn;
    quMaxKnm2 = i.gammaF * qMaxKnm2;
    quMinKnm2 = i.gammaF * qMinKnm2;

    // Block 8. The strip carries the factored columns only: the footing's own
    // weight is already in the net pressure, so adding it here would count it
    // twice.
    stripLoadKnm = lengthM <= 0 ? 0 : i.gammaF * sumServiceKn / lengthM;
    const stations = 20;
    final step = lengthMm / stations;
    final p1 = i.gammaF * i.p1Kn;
    final p2 = i.gammaF * i.p2Kn;
    final x1 = a1Mm;
    final x2 = a1Mm + i.spacingMm;
    sections = [
      for (var k = 0; k <= stations; k++)
        () {
          final x = step * k;
          final w = stripLoadKnm;
          final v =
              w * x / 1000 -
              (x > x1 + 1e-9 ? p1 : 0) -
              (x > x2 + 1e-9 ? p2 : 0);
          final m =
              w * (x / 1000) * (x / 1000) / 2 -
              (x > x1 + 1e-9 ? p1 * (x - x1) / 1000 : 0) -
              (x > x2 + 1e-9 ? p2 * (x - x2) / 1000 : 0);
          return (xMm: x, wKnm: w, vKn: v, mKnm: m);
        }(),
    ];

    // Block 9. The four sections stand d from a column face, and the shear at
    // each is the strip load out to that section minus the columns to its left.
    double vAt(double xMm) =>
        stripLoadKnm * xMm / 1000 -
        (xMm > x1 + 1e-9 ? p1 : 0) -
        (xMm > x2 + 1e-9 ? p2 : 0);
    s1Mm = a1Mm - i.c1xMm / 2 - effectiveDepthMm;
    s2Mm = a1Mm + i.c1xMm / 2 + effectiveDepthMm;
    s3Mm = a1Mm + i.spacingMm - i.c2xMm / 2 - effectiveDepthMm;
    s4Mm = a1Mm + i.spacingMm + i.c2xMm / 2 + effectiveDepthMm;
    vS1Kn = vAt(s1Mm);
    vS2Kn = vAt(s2Mm);
    vS3Kn = vAt(s3Mm);
    vS4Kn = vAt(s4Mm);
    vGovernKn = [
      vS1Kn,
      vS2Kn,
      vS3Kn,
      vS4Kn,
    ].map((v) => v.abs()).reduce((a, b) => a > b ? a : b);
    quLongitudinalNmm2 = i.widthMm * effectiveDepthMm == 0
        ? 0
        : vGovernKn * 1000 / (i.widthMm * effectiveDepthMm);
    qcuNmm2 = 0.16 * math.sqrt(i.fcu! / 1.5);
    shearRatioLongitudinal = qcuNmm2 == 0 ? 0 : quLongitudinalNmm2 / qcuNmm2;

    // Transverse: the cantilever out from the column face, checked at d.
    transverseProjectionMm = (i.widthMm - math.max(i.c1yMm, i.c2yMm)) / 2;
    transverseSectionMm = transverseProjectionMm - effectiveDepthMm;
    quTransverseNmm2 = effectiveDepthMm == 0
        ? 0
        : quMaxKnm2 *
              (transverseSectionMm <= 0 ? 0 : transverseSectionMm) /
              (1000 * effectiveDepthMm);
    shearRatioTransverse = qcuNmm2 == 0 ? 0 : quTransverseNmm2 / qcuNmm2;

    // Block 10, punching at the heavier column. The perimeter is at d/2 with
    // rounded corners, and the pressure is the net one, the footing's own weight
    // taken off.
    final cx = i.c1xMm, cy = i.c1yMm;
    punchingPerimeterMm = 2 * (cx + cy) + math.pi * effectiveDepthMm;
    punchingAreaM2 =
        ((cx + effectiveDepthMm) / 1000) * ((cy + effectiveDepthMm) / 1000);
    netPressureAtColumnKnm2 =
        quMaxKnm2 - i.gammaF * i.concreteDensity * (i.thicknessMm / 1000);
    punchingLoadKn =
        i.gammaF * i.p1Kn - netPressureAtColumnKnm2 * punchingAreaM2;
    qupNmm2 = punchingPerimeterMm * effectiveDepthMm == 0
        ? 0
        : punchingLoadKn * 1000 / (punchingPerimeterMm * effectiveDepthMm);
    final sqrtFcu = math.sqrt(i.fcu! / i.gammaC);
    final lambdaS = math.min(
      1.0,
      math.pow(1000 / effectiveDepthMm, 0.25).toDouble(),
    );
    // 4-2-2-3 by column position: alpha = 4 interior / 3 edge / 2 corner in
    // 4-46-a. It was a const 4, so an edge or corner column was given the
    // interior capacity.
    final alpha = switch (i.columnType) {
      1 => 4.0,
      2 => 3.0,
      _ => 2.0,
    };
    final aSide = math.min(cx, cy), bSide = math.max(cx, cy);
    qcupANmm2 =
        0.8 *
        lambdaS *
        (alpha * effectiveDepthMm / punchingPerimeterMm + 0.2) *
        sqrtFcu;
    // 4-46-c's first half caps this bracket at 1.0: the printed inequality
    // qcup <= 0.316 lambda_s sqrt(fcu/gamma_c) divided through says
    // [0.5 + a/b] <= 1.0.
    qcupBNmm2 = 0.316 * lambdaS * math.min(1, 0.5 + aSide / bSide) * sqrtFcu;
    // 4-46-c's second half, the absolute 1.70 N/mm2 ceiling, applied to
    // whichever of 4-46-a and 4-46-b wins. It used to be a third branch written
    // as min(0.316 lambda_s sqrt(fcu/gamma_c), 1.70), which is 4-46-b at
    // a/b = 0.5 and sat below both printed equations.
    qcupCNmm2 = 1.70;
    qcupUsedNmm2 = [
      math.min(qcupANmm2, qcupBNmm2),
      qcupCNmm2,
    ].reduce((a, b) => a < b ? a : b);
    punchingRatio = qcupUsedNmm2 == 0 ? 0 : qupNmm2 / qcupUsedNmm2;

    // Block 11. His C161 takes the bottom steel from the sagging moment, which
    // is what a bottom mat resists; his C158 labels the hogging moment as the
    // one that designs it, and that label does not match his own arithmetic
    // (2905.731 is the M+ value, not the M- one). The engine follows the
    // arithmetic: bottom steel from M+, and the top steel his sheet does not
    // design. cl 6-7-5-1-3 (printed p.6-77) requires top steel over a column
    // that can go into tension under seismic action; this engine cannot tell
    // whether the column can, so the sheet states the scope rather than the
    // conclusion.
    // design is left as a REVIEW rather than invented.
    // The critical stations are not on the twenty-point grid: the largest
    // sagging moment sits over each column, which is where the cantilever's own
    // arm is longest, so the two column centres are evaluated exactly. His C156
    // says the same in its note: grid plus the exact critical stations.
    double mAt(double xMm) {
      final w = stripLoadKnm, xm = xMm / 1000;
      return w * xm * xm / 2 -
          (xMm > x1 + 1e-9 ? p1 * (xMm - x1) / 1000 : 0) -
          (xMm > x2 + 1e-9 ? p2 * (xMm - x2) / 1000 : 0);
    }

    final critical = [...sections.map((e) => e.mKnm), mAt(x1), mAt(x2)];
    maxSaggingKnm = critical.reduce((a, b) => a > b ? a : b);
    maxHoggingKnm = critical.reduce((a, b) => a < b ? a : b);
    // Not a second formula: the one depth the section has, read from the
    // member that computed it. Two formulas here put the flexure 8 mm deeper
    // than the shear on a phi16, and a reader comparing the two rows had no
    // way to tell which one the drawing was made to.
    flexureDepthMm = effectiveDepthMm;
    stressBlockNmm2 = 0.67 * i.fcu! / 1.5;
    final fyd = i.fy! / 1.15;
    double asFrom(double mKnm) {
      final kbd = stressBlockNmm2 * i.widthMm * flexureDepthMm;
      final ratio =
          2 *
          mKnm *
          1e6 /
          (stressBlockNmm2 * i.widthMm * flexureDepthMm * flexureDepthMm);
      if (ratio >= 1) return double.nan;
      return kbd / fyd * (1 - math.sqrt(1 - ratio));
    }

    asBottomRequiredMm2 = asFrom(maxSaggingKnm);
    // cl 6-7-1: 0.15 percent for high strength steel on the gross section, and
    // the strip minimum of 5 bars of 12 per metre across B.
    asMinMm2 = 0.0015 * i.widthMm * i.thicknessMm;
    stripMinMm2 = 5 * math.pi * 12 * 12 / 4 * (i.widthMm / 1000);
    asAdoptedMm2 = [
      asBottomRequiredMm2,
      asMinMm2,
      stripMinMm2,
    ].where((v) => v.isFinite).reduce((a, b) => a > b ? a : b);
    final barArea = math.pi * i.bottomBarMm * i.bottomBarMm / 4;
    barsLongitudinal = (asAdoptedMm2 / barArea).ceil();
    // The cover is measured to the face of the bar, not to its centre: the
    // clear width between the two outer bars is the width less two covers and
    // one bar, and the centres divide that. Taking the centres off the cover
    // line put half a bar outside the cover at both ends, and the two ends were
    // not symmetrical - on a 2000 mm base with 75 mm cover and 15 bars it read
    // 132.14 mm with the first centre at 75, so the bar's face sat at 67.
    barSpacingMm = barsLongitudinal <= 1
        ? 0
        : (i.widthMm - 2 * i.coverMm - i.bottomBarMm) /
              (barsLongitudinal - 1);

    // Transverse: the cantilever out from the column face, per metre of width.
    transverseArmMm = (i.widthMm - i.c1yMm) / 2;
    transverseMomentKnmPerM =
        quMaxKnm2 * math.pow(transverseArmMm / 1000, 2) / 2;
    final kbdT = stressBlockNmm2 * 1000 * flexureDepthMm;
    final ratioT =
        2 *
        transverseMomentKnmPerM *
        1e6 /
        (stressBlockNmm2 * 1000 * flexureDepthMm * flexureDepthMm);
    asTransversePerM = ratioT >= 1
        ? double.nan
        : kbdT / (i.fy! / 1.15) * (1 - math.sqrt(1 - ratioT));
    asTransverseMinPerM = 0.0015 * 1000 * i.thicknessMm;
    asTransverseAdoptedPerM = [
      asTransversePerM,
      asTransverseMinPerM,
    ].where((v) => v.isFinite).reduce((a, b) => a > b ? a : b);

    // The top steel his sheet does not design. Same routine, from the top face,
    // with the top bar he names (C31, 12 mm) and the same cover.
    topDepthMm = i.thicknessMm - i.coverMm - i.topBarMm / 2;
    final kbdTop = stressBlockNmm2 * i.widthMm * topDepthMm;
    final ratioTop =
        2 *
        maxHoggingKnm.abs() *
        1e6 /
        (stressBlockNmm2 * i.widthMm * topDepthMm * topDepthMm);
    asTopRequiredMm2 = ratioTop >= 1
        ? double.nan
        : kbdTop / (i.fy! / 1.15) * (1 - math.sqrt(1 - ratioTop));
    final topBarArea = math.pi * i.topBarMm * i.topBarMm / 4;
    final asTopAdopted =
        asTopRequiredMm2.isFinite && asTopRequiredMm2 > asMinMm2
        ? asTopRequiredMm2
        : asMinMm2;
    barsTop = (asTopAdopted / topBarArea).ceil();
    // The same measure as the bottom mesh: the cover is to the bar's face.
    barSpacingTopMm = barsTop <= 1
        ? 0
        : (i.widthMm - 2 * i.coverMm - i.topBarMm) / (barsTop - 1);

    // Block 12. The strap equalises the pressure when the resultant is not under
    // the base centre: M_s = V_u |e|, carried over the clear span between the
    // column faces, in a beam of his b_s and h_s.
    strapMomentKnm = totalUltimateKn * (eccentricityMm.abs() / 1000);
    strapClearSpanMm = i.spacingMm - (i.c1xMm + i.c2xMm) / 2;
    strapShearKn = strapClearSpanMm <= 0
        ? 0
        : strapMomentKnm * 1000 / strapClearSpanMm;
    strapDepthMm = i.strapDepthMm - i.coverMm - i.bottomBarMm / 2;
    final kbdS = stressBlockNmm2 * i.strapWidthMm * strapDepthMm;
    final ratioS = (strapDepthMm <= 0 || i.strapWidthMm <= 0)
        ? 1.0
        : 2 *
              strapMomentKnm *
              1e6 /
              (stressBlockNmm2 * i.strapWidthMm * strapDepthMm * strapDepthMm);
    asStrapMm2 = (ratioS >= 1 || strapMomentKnm <= 0)
        ? 0
        : kbdS / (i.fy! / 1.15) * (1 - math.sqrt(1 - ratioS));
    strapShearStressNmm2 = (i.strapWidthMm * strapDepthMm) <= 0
        ? 0
        : strapShearKn * 1000 / (i.strapWidthMm * strapDepthMm);
    strapShearRatio = qcuNmm2 == 0 ? 0 : strapShearStressNmm2 / qcuNmm2;
    strapRequired = i.strap || strapMomentKnm.abs() > 1e-9;

    // The singly reinforced limit of his strap section, from the same k: a
    // moment past it is a section that is not adequate, not a steel of zero.
    final muLimit =
        0.189 *
        stressBlockNmm2 *
        i.strapWidthMm *
        strapDepthMm *
        strapDepthMm /
        1e6;
    strapMomentLimitKnm = muLimit;
    strapSectionAdequate =
        strapMomentKnm.abs() <= muLimit && strapShearRatio <= 1.0;
  }
}

/// The design a project's own inputs give, or null when the soil report's
/// pressure or the two grades are missing.
///
/// It used to be a method on the project object, which meant the input had to
/// know the engine. The design knows its input; that is the direction the
/// layers run.
extension CombinedFootingProjectDesign on CombinedFootingProject {
  CombinedFootingDesign? design({
    FootingSeismic? seismic,
    double? deadTotalKN,
  }) => CombinedFootingDesign.tryFrom(
    input,
    seismic: seismic,
    deadTotalKN: deadTotalKN,
  );
}
