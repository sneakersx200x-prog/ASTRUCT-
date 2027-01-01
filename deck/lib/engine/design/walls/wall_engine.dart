// Walls, as his workbook designs them.
//
// Ported from the sheet "الحوائط Walls" in build334, cell by cell, so the app and
// the sheet cannot drift: every number below names the cell it came from and the
// clause the sheet cites. The sheet's own notes say what it deliberately does
// not compute, and this engine does not compute those either:
//   - the biaxial moment (6-42, 6-43), because a wall bends in its own plane;
//   - the beta factor;
//   - the distribution of the steel along the length.
//
// Two routes, and the sheet keeps them separate:
//   - capacity (Eq 6-56, p 6-61): the axial capacity of the wall section, with
//     the effective length factor k the user enters, checked against Pu;
//   - moment (6-5-2-1-1(a), p 6-58): the section designed as a column by
//     6-4-2 to 6-4-6, with the minimum eccentricity, slenderness, the buckling
//     length and Madd, and the capacity from the same interaction the columns
//     use (Pb, Mcb, P0).
//
// A missing input is REVIEW and names the input, as the sheet does. FAIL comes
// only with a real shortfall and carries both numbers. Nothing is invented.

import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';
import '../../input/tools/outcome.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';
import './wall_bars.dart';
import './wall_interaction.dart';
// The seismic minimums of cl 6-8-3-3 are computed in one place, and this file
// reads them rather than computing a second version: two computations of one
// minimum would be two truths about one wall.
import 'walls_engine.dart'
    show
        WallSeismicMinimums,
        wallSeismicMinimums,
        SixFiveSteel,
        sixFiveSteel,
        WallsEngine;
// The two clauses whose answer is a state and not a number - 6-8-3-6 and
// 6-8-3-7 - are computed in one place, so the step engine and this one cannot
// answer one clause two ways.
import './wall_clauses.dart';
// The share of the storey shear the analysis gives this wall, when the caller
// could compute one. The row prints where the number in [WallInput.qU] came
// from, and the engine never computes a second share of its own.
import './lateral_share.dart' show LateralShare;
// gamma_c of the resistance equations, 1.50, the constant the development
// length and the rest of the code already use.
import '../../input/tools/development_length.dart' show kGammaC;
import '../../input/tools/crack_width.dart' show ExposureSection;

/// One sentence of the report in both languages: the English is the key, and
/// the Arabic is the dictionary's entry for it, so the engine carries one
/// sentence and the dictionary carries the pair.
(String, String) _pair(String en) => (en, arf(en, const <String>[]));

/// The same pair, with the sentence's slots filled in both languages.
(String, String) _pairf(String en, List<String> args) {
  var out = en;
  for (var i = 0; i < args.length; i++) {
    out = out.replaceAll('{$i}', args[i]);
  }
  return (out, arf(en, args));
}

/// The inputs the walls sheet reads, with the units printed on its header row.
/// How one end of a wall meets the plan, as the topology read it.
///
/// The engine needs it because cl 6-8-3-3-3 (أ) asks for concentrated steel at
/// every end, corner and intersection, and the paper says nothing about how much
/// an intersection takes. So the row names the joint and says the amount is not
/// on the page it holds - it does not invent a number, and it does not let the
/// minimum stand in for a rule nobody has read.
class WallEndJoint {
  const WallEndJoint({
    required this.kind,
    this.otherIds = const <String>[],
    this.alongM,
    this.endingAcMm2,
  });

  /// How far along the wall the joint is, in metres, when the joint is on the
  /// wall's length and not at its end. Null for an end: the end is the end.
  final double? alongM;

  /// The gross section, in mm2, of the wall whose own END is at this joint.
  ///
  /// cl 6-8-3-3-3 (أ) puts concentrated vertical steel at every wall end, at
  /// the corners and at the intersections, and (ج) is the only amount the
  /// clause prints: 0.2 per cent of the section inside the critical region,
  /// 0.1 per cent outside it, at every end of a wall. So a joint is quantified
  /// exactly when a wall ends at it - this wall, whose own end steel is on the
  /// end row, or another wall, whose section this is. A crossing is the one
  /// joint nobody ends at, and there (ج) prints no ratio and figure 6-43
  /// prints no amount: the steel stays UNDETERMINED.
  final double? endingAcMm2;

  /// tee, junction or cross. A corner is an end meeting an end, which the
  /// end-of-wall rule already covers; loose is an end meeting nothing.
  final String kind;

  /// The walls it meets there, by name, so the row can say which.
  final List<String> otherIds;

  bool get needsIntersectionRule =>
      kind == 'tee' || kind == 'junction' || kind == 'cross';
}

class WallInput {
  const WallInput({
    required this.id,
    this.x0,
    this.y0,
    this.x1,
    this.y1,
    /// The storey the wall stands on, 0 for the ground storey, from the plan
    /// row. A wall carried without it stands on the ground storey, and a wall
    /// on the fifth storey then takes the ground storey's shear - a design for
    /// a building that does not exist.
    this.level = 0,
    this.t,
    this.length,
    this.height,
    this.lf,
    this.bracing,
    this.support,
    this.qU,
    this.qUShare,
    this.qUOverridden = false,
    this.exposureSection,
    this.fireMin,
    this.rhoPct,
    this.puKn,
    this.m2Knm,
    this.m1Knm,
    this.k,

    /// cl 6-8-1: whether this wall is part of the seismic-resisting system.
    /// Null is nobody having said, and it is not false - the two must not be
    /// told apart by the arithmetic, and null takes the seismic floor of
    /// cl 6-8-3-2 and says it did.
    this.seismicWall,

    /// The clear storey height hu, mm. The seismic thickness floor of cl 6-8-3-2
    /// is taken on this, not on the wall's total height: the two are different
    /// numbers for the same wall, and a 15 m wall floored on its total height
    /// would demand a 1.5 m thickness.
    this.huMm,

    /// The bar diameter and the spacing of the distributed steel, in each
    /// direction, in mm. cl 6-8-3-3-1 (ب) and 6-8-3-3-2 (ب) put a floor and a
    /// cap on them, and a steel percentage does not fix either: 0.30 % of a
    /// 200 mm wall is six 12 mm bars a metre or nine 10 mm ones. Null until
    /// typed, and the row for that requirement says what it needs.
    this.barDiaMm,
    this.barSpacingMm,
    this.hBarDiaMm,
    this.hBarSpacingMm,

    /// The concentrated bars at ONE end of the wall: how many, and how thick.
    /// cl 6-8-3-3-3 (أ) asks for them at every end, corner and intersection,
    /// and 6-5-2-2-1 (printed p.6-61) counts them in the total vertical steel
    /// whose floor is 0.40 % of Ac. The engine places no bars, so it asks what
    /// was placed rather than assuming none: a zero here would quietly drop
    /// steel the detail carries.
    this.endBarCount,
    this.endBarDiaMm,

    /// How this wall's own ends meet the plan: one entry an end, from the
    /// topology. Empty when nothing read the plan, which is not the same as a
    /// wall whose ends meet nothing - an unread plan says so on its own row.
    this.endJoints = const <WallEndJoint>[],
    this.spanJoints = const <WallEndJoint>[],

    /// The drawing's layer this row sits on. Null on a row typed on the walls
    /// screen, which has no drawing to put it on.
    this.layer,

    /// The tie beam of cl 6-8-3-7 (printed p.6-93, items on p.6-94). The beam
    /// is a different element from the wall and carries its own numbers: the
    /// clear span, the total depth, and the diagonal steel the clause details.
    /// All null until typed, and the row asks for what is missing rather than
    /// assuming a span or a depth nobody entered.
    this.couplingClearSpanMm,
    this.couplingTotalDepthMm,
    this.couplingDiagonalBarsPerSet,
    this.couplingDiagonalSetAreaMm2,
    this.couplingDiagonalAngleDeg,
    this.couplingBeamWidthMm,
    this.couplingEffectiveDepthMm,
  });

  /// "W1", "W2" ... the wall's own name.
  final String id;

  /// Where the wall stands, in plan and in metres: from (x0, y0) to (x1, y1).
  /// A wall is axis aligned, so one of the two differences is zero. Null when
  /// the row carries no place yet - and a wall with no place is not drawn in
  /// the 3D, because a wall in an invented place is worse than a wall missing.
  final double? x0, y0, x1, y1;

  /// The storey the wall stands on, 0 for the ground storey.
  final int level;

  /// True when the row says where the wall stands.
  bool get placed => x0 != null && y0 != null && x1 != null && y1 != null;

  /// True when the row carries a design: somebody has set its loads.
  ///
  /// A line drawn on the plan starts at zero loads, and a wall with zero loads
  /// has not been designed - it is a place, not a member. This is what tells a
  /// drawn wall from a designed one, and it is what a delete is refused on: the
  /// steel of a designed wall is in the schedule, and the steel of a drawn one
  /// is not.
  bool get carriesDesign =>
      (puKn ?? 0) != 0 || (m2Knm ?? 0) != 0 || (m1Knm ?? 0) != 0;

  /// t (mm), row C.
  final double? t;

  /// L (mm), row D.
  final double? length;

  /// H (mm), row E.
  final double? height;

  /// Lf (mm), row F. Its meaning depends on the support case in [support]:
  /// the clear distance between horizontal supports (Lf2, eq 6-54) when the
  /// wall has more than one, or the clear distance from the single support to
  /// the free edge of the wall (Lf1, eq 6-55) when it has one. The code does not
  /// compare the two; the case is a property of the wall, not of the number.
  final double? lf;

  /// Design shear qU (kN): one number and one writer.
  ///
  /// It is the analysis's share of the storey shear when the caller computed
  /// one, and the engineer's number when he typed one over it - and the two are
  /// not added, averaged or kept side by side in the arithmetic. Which of the
  /// two wrote it is [qUOverridden], and what the analysis holds is [qUShare],
  /// so the row can print both and the design can use one.
  final double? qU;

  /// The analysis's share of the storey shear for this wall, when the caller
  /// could compute it. Null is the division not made, which is not a share of
  /// zero.
  final LateralShare? qUShare;

  /// True when [qU] is the engineer's number and not the analysis's.
  final bool qUOverridden;

  /// The project's exposure section, جدول (٤-١١) p.4-68, whose cover
  /// جدول (٤-١٣) p.4-72 gives. Null until chosen: the sheet's cover is
  /// arithmetic with no section behind it.
  final ExposureSection? exposureSection;

  /// Fire rating in minutes, one of 30/60/90/120/180/240, table 2-29 p.2-41.
  /// Null until chosen.
  final int? fireMin;

  /// Which support case the wall is in: 1 = more than one horizontal support
  /// (eq 6-54 on H/Lf2), 2 = a single support wall (eq 6-55 on H/Lf1). Null
  /// until the user chooses: nothing in the numbers can decide it, so it has no
  /// default.
  final int? support;

  /// تقييد 1/2, row G: 1 = restrained at both ends, 2 = free to rotate.
  final int? bracing;

  /// ρ %, row H, the vertical steel ratio the user enters.
  final double? rhoPct;

  /// Pu (kN), row I.
  final double? puKn;

  /// M2 (kN·m), row J, the larger end moment.
  final double? m2Knm;

  /// M1 (kN·m), row K, the smaller end moment.
  final double? m1Knm;

  /// k from Eq 6-56, row L: 0.8, 1.0 or 2.0 by restraint.
  final double? k;

  /// cl 6-8-1: null when nobody said, which is not the same as false.
  final bool? seismicWall;

  /// The clear storey height hu, mm. The seismic thickness floor of cl 6-8-3-2
  /// is taken on this, not on the wall's total height: the two are different
  /// numbers for the same wall, and a 15 m wall floored on its total height
  /// would demand a 1.5 m thickness.
  final double? huMm;

  /// Vertical distributed bar diameter (mm), cl 6-8-3-3-1 (ب).
  final double? barDiaMm;

  /// Vertical spacing of the distributed bars (mm), cl 6-8-3-3-1 (ب).
  final double? barSpacingMm;

  /// Horizontal distributed bar diameter (mm), cl 6-8-3-3-2 (ب).
  final double? hBarDiaMm;

  /// Horizontal spacing of the distributed bars (mm), cl 6-8-3-3-2 (ب).
  final double? hBarSpacingMm;

  /// Concentrated bars at one end of the wall, cl 6-8-3-3-3 (أ).
  final int? endBarCount;

  /// Diameter of the concentrated end bars (mm).
  final double? endBarDiaMm;

  /// The steel the two ends carry between them, mm², or null when the row has
  /// not said what the ends hold. Two ends, because a wall has two.
  double? get endSteelMm2 {
    final n = endBarCount, d = endBarDiaMm;
    if (n == null || d == null || n <= 0 || d <= 0) return null;
    return 2 * n * math.pi * d * d / 4.0;
  }

  /// The drawing's layer this wall is on, by the drawing's own name.
  final String? layer;

  /// How this wall's own ends meet the plan.
  final List<WallEndJoint> endJoints;

  /// The joints on this wall's LENGTH: another wall's end dying into it, or two
  /// walls crossing.
  ///
  /// cl 6-8-3-3-3 (أ) sends concentrated steel to the intersections as well as
  /// to the ends, and a wall that receives a tee has no joint at either of its
  /// own ends - so a row fed from [endJoints] alone cannot see the most common
  /// intersection in a plan. Read from the topology's `meetsOf`, which is every
  /// joint the wall touches.
  final List<WallEndJoint> spanJoints;

  /// The ends that meet another wall where the code states a rule for the ends
  /// but none for the meeting.
  List<WallEndJoint> get intersectionJoints => <WallEndJoint>[
        for (final WallEndJoint j in endJoints)
          if (j.needsIntersectionRule) j,
      ];

  /// The tie beam's clear span and total depth, mm: the two numbers whose
  /// ratio cl 6-8-3-7 divides tie beams by.
  final double? couplingClearSpanMm;
  final double? couplingTotalDepthMm;

  /// The diagonal steel of one set, item د: how many bars, the area of the set,
  /// and the angle of the bars to the beam's axis.
  final int? couplingDiagonalBarsPerSet;
  final double? couplingDiagonalSetAreaMm2;
  final double? couplingDiagonalAngleDeg;

  /// The beam's width and effective depth, mm - the b and d of equation 6-66.
  final double? couplingBeamWidthMm;
  final double? couplingEffectiveDepthMm;
}

/// The design constants the sheet reads from other sheets.
class WallConfig {
  const WallConfig({
    required this.fcu,
    required this.fy,
    required this.fcd,
    required this.dc,
    required this.dcs,
    required this.ka,
    required this.cbd,
    required this.cover,
  });

  /// fcu (MPa), Inputs C27.
  final double fcu;

  /// fy (MPa), Loads C6.
  final double fy;

  /// fcd (MPa), Loads C5.
  final double fcd;

  /// d_c (mm), Inputs C44, the column bar diameter.
  final double dc;

  /// d_cs (mm), Inputs C45, the stirrup diameter.
  final double dcs;

  /// k_a, Tables C12.
  final double ka;

  /// cb_d, Loads C14.
  final double cbd;

  /// cov_w (mm), Walls C8, defaults to the column cover cov_c.
  final double cover;

  double get fyd => fy / 1.15;
}

/// One wall, designed, with the sheet's own words for its state.
class WallDesign {
  WallDesign({
    required this.input,
    required this.coverMm,
    required this.r,
    required this.k2,
    required this.he,
    required this.lambda,
    required this.shortLimit,
    required this.kind,
    required this.lambdaLimit,
    required this.slendernessCheck,
    required this.delta,
    required this.madd,
    required this.mi,
    required this.emin,
    required this.md,
    required this.ac,
    required this.areq,
    required this.asMinTotalMm2,
    required this.asMax,
    required this.capacityKn,
    required this.utilisation,
    required this.capacityCheck,
    required this.dPrime,
    required this.z,
    required this.asProvided,
    required this.asPerFace,
    required this.pb,
    required this.mcb,
    required this.p0,
    required this.mCap,
    required this.momentCheck,
    required this.steelMaxCheck,
    required this.barDiaMm,
    required this.barSpacingMm,
    required this.asProvidedPerFaceMm2,
    required this.steelSpacingCheck,
    required this.horizontalBarDiaMm,
    required this.horizontalBarSpacingMm,
    required this.shear65Check,
    required this.shearDemandMpa,
    required this.shearCapacityMpa,
    required this.tieDiaMm,
    required this.tieSpacingMm,
    required this.endBarDiaMm,
    required this.endBarCountPerEnd,
    required this.horizontalProvidedPerFaceMm2,
    required this.horizontalSpacingCheck,
    required this.seismic,
    required this.seismicVerticalCheck,
    required this.seismicVerticalBarCheck,
    required this.seismicHorizontalCheck,
    required this.seismicHorizontalBarCheck,
    required this.seismicTieCheck,
    required this.seismicTotalVerticalCheck,
    required this.seismicConcentratedCheck,
    required this.checks,
  });

  final WallInput input;

  /// The cover the design was made with, to the face. The sheet places every
  /// bar a cover and a half diameter in from the face, and the schedule counts
  /// the bars the sheet places, so both read this one number.
  final double coverMm;

  /// r = H / Lf, M.
  final double? r;

  /// k from 6-54/55, N.
  final double? k2;

  /// He (mm), O.
  final double? he;

  /// λ, P.
  final double? lambda;

  /// حد الحائط القصير, Q.
  final double? shortLimit;

  /// حائط قصير or حائط نحيف, R.
  final String? kind;

  /// حد λ, S.
  final double? lambdaLimit;

  /// فحص النحافة, T.
  final String slendernessCheck;

  /// δ (mm), U.
  final double? delta;

  /// Madd (kN·m), V.
  final double? madd;

  /// Mi (kN·m), W.
  final double? mi;

  /// emin (mm), X.
  final double? emin;

  /// Md (kN·m), Y.
  final double? md;

  /// Ac (mm²), Z.
  final double? ac;

  /// Areq (mm²), AA.
  final double? areq;

  /// As,min (mm²), AB.
  final double? asMinTotalMm2;

  /// As,max (mm²), AC.
  final double? asMax;

  /// سعة 6-56 (kN), AD.
  final double? capacityKn;

  /// الاستغلال, AE.
  final double? utilisation;

  /// فحص السعة, AF.
  final String capacityCheck;

  /// d′ (mm), AH.
  final double? dPrime;

  /// z (mm), AI.
  final double? z;

  /// As,prov (mm²), AJ.
  final double? asProvided;

  /// As/face (mm²), AK.
  final double? asPerFace;

  /// Pb (kN), AL.
  final double? pb;

  /// Mcb (kN·m), AM.
  final double? mcb;

  /// P0 (kN), AN.
  final double? p0;

  /// Mcap (kN·m), AO.
  final double? mCap;

  /// حكم مسار العزم, AQ.
  final String momentCheck;

  /// فحص الحد الأقصى للتسليح, AC against AJ — 6-5-2-2-1, printed p.6-61.
  ///
  /// The clause caps the vertical steel at 4 % of the actual concrete section.
  /// The maximum was computed, carried on this object and printed beside the
  /// steel, and compared with nothing: a wall at 6 % printed its 4 % maximum
  /// and read as if it passed. A printed limit with no check behind it is worse
  /// than no limit, because it stops the reader asking.
  final String steelMaxCheck;

  /// The bar the engine chose for the wall's vertical steel, mm, and its
  /// spacing along the wall, mm. Null when no arrangement meets the spacing
  /// rules - the check says so rather than a spacing being rounded to fit.
  final double? barDiaMm, barSpacingMm;

  /// The steel that arrangement actually provides on one face, mm². It is at or
  /// above the area the design asked for: a wall is never detailed under the
  /// area it was designed for.
  final double? asProvidedPerFaceMm2;

  /// The spacing rule and the arrangement's verdict, in words.
  final String steelSpacingCheck;

  /// The horizontal steel's bar and spacing, and the steel one face carries,
  /// mm². The two directions are two requirements on two areas with two
  /// spacing ceilings (250 mm vertical from 6-5-2-2-1 p.6-61; horizontal the
  /// smaller of 15 d_b of the vertical bar and 200 mm, 6-5-2-2-2 p.6-62, which
  /// the seismic chapter's 200 mm does not lift), so they are two calls and
  /// never one averaged pair.
  final double? horizontalBarDiaMm, horizontalBarSpacingMm;
  final double? horizontalProvidedPerFaceMm2;

  /// The horizontal spacing rule and the arrangement's verdict, in words.
  final String horizontalSpacingCheck;

  /// The seismic minimums of cl 6-8-3-3, with the governing comparison against
  /// 6-5 inside them. Carried as numbers as well as sentences so a schedule or
  /// a report can read the value without parsing the words.
  final WallSeismicMinimums? seismic;

  /// 6-8-3-3-1 (أ): the vertical distributed steel against the larger of the
  /// 6-5 minimum and the 0.25 % seismic floor.
  final String seismicVerticalCheck;

  /// 6-8-3-3-1 (ب): bar ≥ 10 mm and spacing ≤ 200 mm.
  final String seismicVerticalBarCheck;

  /// 6-8-3-3-2 (أ): the horizontal steel the wall has to carry, and which
  /// clause produced that number.
  final String seismicHorizontalCheck;

  /// 6-8-3-3-2 (ب).
  final String seismicHorizontalBarCheck;

  /// 6-8-3-3-2 (ج): the ties and the 1 % line that turns them on.
  final String seismicTieCheck;

  /// 6-5-2-2-1, p.6-61: the 0.40 % floor on the TOTAL vertical steel.
  final String seismicTotalVerticalCheck;

  /// 6-8-3-3-3: the concentrated steel at the ends, corners and intersections.
  final String seismicConcentratedCheck;

  /// 6-8-3-3-2 (ج): the tie the row asks for, as a bar and a spacing, so the
  /// schedule can print the steel instead of the requirement. Null when the
  /// clause does not turn the ties on.
  /// 6-8-3-5 / Eq 6-65, printed p.6-92: the wall's shear, or the sentence that
  /// says no shear was entered and the wall is therefore not designed for it.
  final String shear65Check;
  final double? shearDemandMpa;
  final double? shearCapacityMpa;

  final double? tieDiaMm;
  final double? tieSpacingMm;

  /// 6-8-3-3-3: the concentrated bars at one end, as the wall holds them. Null
  /// until the row says what the ends carry.
  final double? endBarDiaMm;
  final int? endBarCountPerEnd;

  /// The same verdicts in the one shape every screen reads, with the seven
  /// states, the limit each number was held to, and the clause behind it. The
  /// free-text fields above stay as the sentences those rows print.
  final List<Check> checks;

  /// The wall's own verdict: the worst state any of its rows is in.
  ///
  /// A wall is not a pass because its numbers are inside their limits: a row
  /// that says the paper does not state the rule leaves the wall not ready to
  /// build, and this is what makes that visible on the card instead of leaving
  /// it in a line the reader has to find. Failure outranks the rest, then a
  /// question, then a row nothing computed.
  CheckVerdict get verdict {
    // The wall's own rows only. A row that is a condition on another element
    // (`otherElement`) prints on the card and does not decide this state: a
    // wall whose numbers all pass is a wall that passes, whatever a tie beam
    // between two other walls still waits for.
    final List<Check> own =
        checks.where((Check c) => !c.otherElement).toList(growable: false);
    if (own.any((Check c) => c.verdict == CheckVerdict.fail)) {
      return CheckVerdict.fail;
    }
    if (own.any((Check c) => c.verdict == CheckVerdict.review)) {
      return CheckVerdict.review;
    }
    if (own.any((Check c) => c.verdict == CheckVerdict.notComputed)) {
      return CheckVerdict.notComputed;
    }
    if (own.any((Check c) => c.verdict == CheckVerdict.notChecked)) {
      return CheckVerdict.notChecked;
    }
    if (own.isNotEmpty &&
        own.every((Check c) => c.verdict == CheckVerdict.notApplicable)) {
      return CheckVerdict.notApplicable;
    }
    return CheckVerdict.pass;
  }
}

/// The state a check's own sentence already carries, as the seven-state enum.
///
/// The engines of this family were written before `Check` existed and their
/// verdicts are the opening word of a sentence; this reads that word instead of
/// recomputing the comparison in a second place, where the two could disagree.
CheckVerdict _verdictOf(String sentence) {
  if (sentence.startsWith('FAIL')) return CheckVerdict.fail;
  if (sentence.startsWith('REVIEW')) return CheckVerdict.notComputed;
  if (sentence.startsWith('REQUIRED')) return CheckVerdict.pass;
  if (sentence.startsWith('not required')) return CheckVerdict.notApplicable;
  if (sentence.isEmpty || sentence.startsWith('OK')) return CheckVerdict.pass;
  return CheckVerdict.review;
}

String _n(double v) => v.toStringAsFixed(0);

/// The concentrated steel the two ends carry when the wall does not state it:
/// 0.2 per cent of the gross section at each end, in 12 mm bars, which is the
/// clause's own ratio and its own bar floor (6-8-3-3-3 (ب) and (ج), p.6-91).
///
/// Null when there is no section: a wall with no thickness has no ends to
/// reinforce, and a count invented for it would be a number nobody derived.
double? _computedEndSteelMm2(double? ac, double? enteredDia) {
  if (ac == null || ac <= 0) return null;
  final double dia = enteredDia ?? 12.0;
  final double aBar = math.pi * dia * dia / 4;
  final int perEnd = (0.002 * ac / aBar).ceil();
  return 2 * perEnd * aBar;
}

/// Designs one wall exactly as the sheet does. Pure: no state, no I/O.
/// The same closing sentence in Arabic, so the screen does not say
/// UNDETERMINED beside a number the row has just printed.
String _intersectionSteelSentenceAr(WallInput w) {
  final bool anyUnquantified =
      w.spanJoints.any((WallEndJoint j) => j.endingAcMm2 == null);
  if (anyUnquantified) {
    return tr('cl 6-8-3-3-3 (a) puts concentrated steel at the intersections and '
        'the pages this engine holds do not state how much, so the amount is '
        'UNDETERMINED');
  }
  return tr('every joint on this wall is an end of a wall, so 6-8-3-3-3 (c) '
      'states the concentrated steel at each one: 0.2 per cent inside the '
      'critical region and 0.1 per cent outside it; how long the critical '
      'region is at a wall end is not stated on the pages this engine holds');
}

/// The sentence that closes the intersection row: whether the clause states an
/// amount for the joints this wall has.
///
/// 6-8-3-3-3 (أ) puts concentrated vertical steel at the wall ends, at the
/// corners and at the intersections, and (ج) prints the only amount in the
/// clause - 0.2 per cent of the section inside the critical region, 0.1 per
/// cent outside it, at every end of a wall. A joint where a wall ends is
/// therefore quantified, and the crossing is the one joint where no wall ends:
/// there (ج) has no end to attach to and figure 6-43 prints no amount, so the
/// steel stays UNDETERMINED and the row says so instead of inventing a ratio.
String _intersectionSteelSentence(WallInput w) {
  final bool anyUnquantified =
      w.spanJoints.any((WallEndJoint j) => j.endingAcMm2 == null);
  if (anyUnquantified) {
    return 'cl 6-8-3-3-3 (أ) puts concentrated steel at the intersections and '
        'the pages this engine holds do not state how much, so the amount '
        'is UNDETERMINED - not the end rule, and not a number chosen here';
  }
  return 'every joint on this wall is an end of a wall, so 6-8-3-3-3 (ج) '
      'states the concentrated steel at each one - 0.2 per cent of the section '
      'of the wall that ends inside the critical region and 0.1 per cent '
      'outside it, bar 12 mm by (ب), tied by (د). How long the critical region '
      'is at a wall end is not stated on the pages this engine holds, so both '
      'ratios are printed and neither stands in for the other';
}

WallDesign designWall(WallInput w, WallConfig c) {
  // M: r = H / Lf
  final r = (w.height != null && w.lf != null && w.lf! > 0)
      ? w.height! / w.lf!
      : null;

  // N: k from 6-54/55, piecewise in r and in the bracing class.
  double? k2;
  if (r != null) {
    if (w.bracing == 1) {
      k2 = r < 0.5 ? 1.0 : (r <= 1 ? 1.5 - r : 1 / math.sqrt(1 + r * r));
    } else {
      k2 = r < 1
          ? 1.0
          : (r <= 2 ? 1 - 0.423 * (r - 1) : 1 / math.sqrt(1 + 0.5 * r * r));
    }
  }

  // O, P
  final he = (k2 != null && w.height != null) ? k2 * w.height! : null;
  final lambda = (he != null && w.t != null && w.t! > 0) ? he / w.t! : null;

  // Q: the short-wall limit, 15 for class 1 and 10 for class 2.
  final shortLimit = (w.bracing == 1 || w.bracing == 2)
      ? (w.bracing == 1 ? 15.0 : 10.0)
      : null;

  // R: short wall or slender wall.
  final kind = lambda == null
      ? null
      : (lambda < (shortLimit ?? double.negativeInfinity)
          ? 'حائط قصير'
          : 'حائط نحيف');

  // S: the lambda limit, 40, or 45 when rho is at least 1 %.
  double? lambdaLimit;
  if (w.bracing == 1) {
    lambdaLimit = (w.rhoPct != null && w.rhoPct! >= 1) ? 45 : 40;
  } else if (w.bracing == 2) {
    lambdaLimit = 30;
  }

  // T: the slenderness check, in the sheet's own words.
  String slendernessCheck;
  if (lambda == null) {
    slendernessCheck = tr('REVIEW: enter t, H and Lf');
  } else if (lambdaLimit == null) {
    slendernessCheck = 'تقييد 1 أو 2 | REVIEW: bracing 1 or 2';
  } else if (lambda <= lambdaLimit) {
    slendernessCheck = 'OK λ ${lambda.toStringAsFixed(2)} ≤ ${_n(lambdaLimit)}';
  } else {
    slendernessCheck =
        'FAIL λ ${lambda.toStringAsFixed(2)} > ${_n(lambdaLimit)} (Table 6-1)';
  }

  // U, V: delta and Madd, zero for a short wall.
  double? delta;
  if (lambda != null && shortLimit != null) {
    delta = lambda <= shortLimit ? 0.0 : lambda * lambda * w.t! / 2000;
  }
  final madd =
      (w.puKn != null && delta != null) ? w.puKn! * delta / 1000 : null;

  // W: Mi, the larger of the two end moments, with the 0.4 floor.
  double? mi;
  if (w.m2Knm != null && w.m1Knm != null) {
    mi = math.max(0.4 * w.m1Knm! + 0.6 * w.m2Knm!, 0.4 * w.m1Knm!);
  }

  // X: emin, 0.05 of the length or 20 mm, whichever is larger.
  final emin = w.length != null ? math.max(0.05 * w.length!, 20.0) : null;

  // Y: Md, the largest of the four moments.
  double? md;
  if (w.puKn != null &&
      w.m2Knm != null &&
      w.m1Knm != null &&
      madd != null &&
      mi != null &&
      emin != null) {
    md = [
      w.m2Knm!,
      mi + madd,
      w.m1Knm! + madd / 2,
      w.puKn! * emin / 1000,
    ].reduce(math.max);
  }

  // Z: Ac.
  final ac = (w.t != null && w.length != null) ? w.t! * w.length! : null;

  // AA: Areq from Eq 6-56, with the kH/32t term the equation needs.
  final k = w.k;
  double? kFactor;
  if (k != null && w.height != null && w.t != null && w.t! > 0) {
    kFactor = 1 - math.pow(k * w.height! / (32 * w.t!), 2).toDouble();
  }
  double? areq;
  if (w.t != null &&
      w.t! > 0 &&
      w.height != null &&
      w.puKn != null &&
      k != null &&
      (k == 0.8 || k == 1 || k == 2) &&
      kFactor != null &&
      kFactor > 0) {
    // Pu is in kN and 0.8 x 0.35 x fcu is N/mm2, so the quotient is in
    // thousands of mm2 until the kN becomes N. Without the x1000 the wall sheet
    // printed As,min = 0.2 mm2 where the 0.5 % floor on A_creq is 131 mm2.
    areq = w.puKn! * 1000.0 / (0.8 * 0.35 * c.fcu * kFactor);
  }

  // AB, AC: the steel limits, 0.50 % and 4 %.
  final asMinTotalMm2 = areq != null ? 0.005 * areq : null;
  final asMax = ac != null ? 0.04 * ac : null;

  // AD: the capacity of Eq 6-56 in kN.
  double? capacityKn;
  if (w.t != null &&
      w.t! > 0 &&
      w.height != null &&
      ac != null &&
      k != null &&
      (k == 0.8 || k == 1 || k == 2) &&
      kFactor != null &&
      kFactor > 0) {
    capacityKn = 0.8 * 0.35 * c.fcu * ac * kFactor / 1000;
  }

  // AE: utilisation.
  final utilisation = (w.puKn != null && capacityKn != null && capacityKn > 0)
      ? w.puKn! / capacityKn
      : null;

  // AF: the capacity check, with the sheet's REVIEW wording for each gap.
  String capacityCheck;
  if (w.t == null || w.t! <= 0) {
    capacityCheck = tr('REVIEW: enter t (mm)');
  } else if (w.height == null) {
    capacityCheck = tr('REVIEW: enter H (mm)');
  } else if (k == null) {
    capacityCheck = tr('REVIEW: enter k');
  } else if (w.puKn == null) {
    capacityCheck = tr('REVIEW: enter Pu (kN)');
  } else if (kFactor != null && kFactor <= 0) {
    capacityCheck =
        'REVIEW: kH/\u2066(32t)\u2069 ≥ 1 خارج نطاق 6-56 | kH/\u2066(32t)\u2069 ≥ 1, outside Eq 6-56';
  } else if (utilisation == null) {
    capacityCheck = tr('REVIEW: enter Pu, t, L, H and k');
  } else if (utilisation <= 1) {
    capacityCheck = 'OK ${utilisation.toStringAsFixed(2)} (Eq 6-56, p 6-61)';
  } else if (capacityKn == null) {
    // A FAIL with no capacity behind it is a verdict with no number: the row
    // says the capacity is missing instead of printing 0 kN beside the demand.
    capacityCheck =
        'REVIEW: capacity not computed - Eq 6-56 needs t, L, H, k and fcu';
  } else {
    capacityCheck =
        'FAIL ${_n(w.puKn!)} > ${_n(capacityKn)} kN (Eq 6-56, p 6-61)';
  }

  // AH, AI: the effective depth and the lever arm.
  final dPrime = c.cover + c.dcs + c.dc / 2;
  final zArm = w.length != null ? w.length! - 2 * dPrime : null;

  // AJ, AK: the steel the user entered, and half of it per face.
  final asProvided =
      (w.rhoPct != null && ac != null) ? w.rhoPct! / 100 * ac : null;
  final asPerFace = asProvided != null ? asProvided / 2 : null;

  // AC against AJ: the 4 % maximum of 6-5-2-2-1 (printed p.6-61), on the
  // actual concrete section. Percentages of two different areas are kept
  // apart: the floor is a percentage of A_creq, this ceiling of Ac.
  String steelMaxCheck;
  if (asMax == null) {
    steelMaxCheck = tr('REVIEW: enter t and L (mm)');
  } else if (asProvided == null) {
    steelMaxCheck = tr('REVIEW: enter rho %');
  } else if (asProvided <= asMax) {
    steelMaxCheck = 'OK ${(asProvided / asMax * 4).toStringAsFixed(2)} of 4 % '
        '(6-5-2-2-1, p 6-61)';
  } else {
    steelMaxCheck = 'FAIL ${_n(asProvided)} > ${_n(asMax)} mm2 — '
        '${(asProvided / ac! * 100).toStringAsFixed(2)} % of Ac over 4 % '
        '(6-5-2-2-1, p 6-61)';
  }

  // 6-8-3-3: the seismic minimums, and the governing comparison against 6-5.
  //
  // The wall is designed by 6-5 and carries these minimums: 6-8-3-1 (b) on
  // printed 6-90 lets the provisions of 6-5 be used only within the limits of
  // 6-8. Nothing here replaces the numbers above - the larger of the two
  // governs, and each row says which one it was. The walls this changes are
  // the ones whose Table 6-14 row is under a quarter of a per cent, which is
  // where high-strength steel lands at 0.15 % to 0.18 %.
  // 6-5's own minimum, from the same function the guide asks, so the
  // comparison is between two numbers in one unit. The engine's own
  // asMinTotalMm2 is NOT used here: it carries 0.005 × areq with areq in the
  // sheet's units (kN over MPa), which is a thousandth of the square-millimetre
  // figure, and comparing a wall's steel against it would make every wall look
  // governed by the seismic floor.
  final SixFiveSteel? sixFive = (w.t != null &&
          w.t! > 0 &&
          w.length != null &&
          w.length! > 0 &&
          w.puKn != null &&
          w.m2Knm != null &&
          w.height != null &&
          k != null)
      ? sixFiveSteel(
          t: w.t!,
          lw: w.length!,
          n: w.puKn!,
          m: w.m2Knm!,
          fcu: c.fcu,
          fy: c.fy,
          k: k,
          hw: w.height!,
        )
      : null;
  final WallSeismicMinimums? seismic =
      (ac != null && asProvided != null && sixFive != null)
          ? wallSeismicMinimums(
              acMm2: ac,
              verticalProvidedMm2: asProvided,
              vertical65Mm2: sixFive.asMinTotalMm2,
              // 6-5-2-2, printed p.6-62: 0.30 % for mild steel, 0.25 % for
              // high-strength, which is the same split the guide's step 10 uses.
              horizontal65Pct: c.fy >= 350 ? 0.25 : 0.30,
              verticalBarMm: w.barDiaMm,
              verticalSpacingMm: w.barSpacingMm,
              horizontalBarMm: w.hBarDiaMm,
              horizontalSpacingMm: w.hBarSpacingMm,
            )
          : null;

  String seismicVerticalCheck;
  if (seismic == null) {
    seismicVerticalCheck = 'REVIEW: enter t, L and rho | 6-8-3-3-1, p.6-91';
  } else {
    final governs = seismic.verticalFromSeismic ? '6-8-3-3-1' : '6-5';
    seismicVerticalCheck =
        '${seismic.verticalOk ? 'OK' : 'FAIL'} ${_n(asProvided!)} vs '
        '${_n(seismic.verticalSeismicMm2)} \u2066mm2\u2069 - 6-8-3-3-1 (أ) \u2066alone\u2069, \u2066judged\u2069 \u2066on\u2069 '
        'its own floor; the wall needs ${_n(seismic.verticalTotalRequiredMm2)} mm2 in '
        'total and $governs governs; 6-5 asks '
        '${_n(seismic.vertical65Mm2)} mm2 ('
        '${sixFive!.floorGoverns ? 'the 0.5 % floor on A_creq' : 'the Table 6-14 row'}), '
        '6-8-3-3-1 asks 0.25 % = ${_n(seismic.verticalSeismicMm2)} mm2 (p.6-91)';
  }

  final vBar = w.barDiaMm, vSpace = w.barSpacingMm;
  final String seismicVerticalBarCheck;
  if (vBar == null || vSpace == null) {
    seismicVerticalBarCheck =
        'REVIEW: enter the vertical bar diameter and spacing (mm) - '
        '6-8-3-3-1, p.6-91: bar >= 10 mm, spacing <= 200 mm';
  } else {
    final ok = vBar >= 10 && vSpace <= 200;
    seismicVerticalBarCheck =
        '${ok ? 'OK' : 'FAIL'} bar ${_n(vBar)} mm, spacing ${_n(vSpace)} mm - '
        '6-8-3-3-1, p.6-91: >= 10 mm and <= 200 mm';
  }

  final String seismicHorizontalCheck;
  if (seismic == null) {
    seismicHorizontalCheck = 'REVIEW: enter t and L | 6-8-3-3-2, p.6-91';
  } else {
    final governs = seismic.horizontalFromSeismic ? '6-8-3-3-2' : '6-5-2-2';
    seismicHorizontalCheck =
        'As,h >= ${_n(seismic.horizontalRequiredMm2)} mm2 - $governs governs; '
        '6-5-2-2 asks ${seismic.horizontal65Pct.toStringAsFixed(2)} % (p 6-62), '
        '6-8-3-3-2 asks 0.25 % (p.6-91). Not checked against a provided area: '
        'the wall row carries no horizontal steel';
  }

  final hBar = w.hBarDiaMm, hSpace = w.hBarSpacingMm;
  final String seismicHorizontalBarCheck;
  if (hBar == null || hSpace == null) {
    seismicHorizontalBarCheck =
        'REVIEW: enter the horizontal bar diameter and spacing (mm) - '
        '6-8-3-3-2, p.6-91: bar >= 10 mm, spacing <= 200 mm';
  } else {
    final ok = hBar >= 10 && hSpace <= 200;
    seismicHorizontalBarCheck =
        '${ok ? 'OK' : 'FAIL'} bar ${_n(hBar)} mm, spacing ${_n(hSpace)} mm - '
        '6-8-3-3-2, p.6-91: >= 10 mm and <= 200 mm';
  }

  final String seismicTieCheck;
  // The tie as a bar and a spacing, for the schedule: the row and the steel it
  // prints are the same answer, and a schedule that carried only the sentence
  // is a wall whose ties never reach the bill. Both are filled after the bars
  // are chosen, so the 0.25 d_b term is measured against the bar the wall is
  // detailed with: the typed one when it is typed, the engine's own when not.
  double? tieBarMm;
  double? tieSpacingMm2;

  // 6-5-2-2-1, printed p.6-61: «على ألا تقل نسبة التسليح الرأسي الكلي عن
  // 0.40٪» - a floor on the TOTAL vertical steel, the distributed bars plus the
  // concentrated ones at the ends. It is not a floor on the distributed steel,
  // so the two are separate rows: the distributed steel has its own minimum
  // (Table 6-14 and the seismic floor of 6-8-3-3-1), and this one is on their
  // sum with the concentrated steel.
  final double? totalVerticalMinMm2 =
      ac != null && !(sixFive?.noLoad ?? false) ? 0.004 * ac : null;
  final double? endSteelMm2 = w.endSteelMm2;
  final String seismicTotalVerticalCheck;
  if (totalVerticalMinMm2 == null || asProvided == null) {
    seismicTotalVerticalCheck =
        'REVIEW: enter t, L and rho | 6-5-2-2-1, p.6-61';
  } else if (asProvided >= totalVerticalMinMm2) {
    seismicTotalVerticalCheck =
        'OK the distributed steel alone is ${_n(asProvided)} mm2, over the '
        '${_n(totalVerticalMinMm2)} mm2 that 0.40 % of Ac asks for the whole '
        'vertical steel (6-5-2-2-1, p.6-61)';
  } else if (endSteelMm2 == null) {
    seismicTotalVerticalCheck =
        'REVIEW: the distributed steel is ${_n(asProvided)} mm2 of the '
        '${_n(totalVerticalMinMm2)} mm2 that 0.40 % of Ac asks for the total '
        'vertical steel (6-5-2-2-1, p.6-61). Enter the concentrated bars at the '
        'ends: they count toward it, and nothing here assumes the ends hold none';
  } else {
    final total = asProvided + endSteelMm2;
    seismicTotalVerticalCheck =
        '${total >= totalVerticalMinMm2 ? 'OK' : 'FAIL'} distributed '
        '${_n(asProvided)} + the two ends ${_n(endSteelMm2)} = ${_n(total)} mm2 '
        'against ${_n(totalVerticalMinMm2)} mm2, 0.40 % of Ac for the total '
        'vertical steel (6-5-2-2-1, p.6-61)';
  }

  // 6-8-3-3-3 (ب) and (ج), printed p.6-91: the concentrated vertical steel at
  // each end of the wall is not below 0.2 per cent of the gross section inside
  // the critical region and 0.1 per cent outside it, and the bar is not below
  // 12 mm. The row said the clause printed no ratio; it prints two, and the
  // reader was told the code was silent about a number it states.
  final String seismicConcentratedCheck;
  // The bars the ends are detailed with, computed from the ratio: the schedule
  // prints these, so a wall whose ends the clause sizes has a row to cut.
  double? endBarDiaOut = w.endBarDiaMm;
  int? endBarCountOut = w.endBarCount;
  if (ac == null) {
    seismicConcentratedCheck = 'REVIEW: enter t and L | 6-8-3-3-3, p.6-91';
  } else {
    final insideMm2 = 0.002 * ac;
    final outsideMm2 = 0.001 * ac;
    // The clause prints the ratio, not the bars: 0.2 % of the gross section at
    // each end inside the critical region, 0.1 % outside it, and a bar of 12 mm
    // or more. The count follows from the ratio and the bar, so it is computed
    // here and not asked for - a count typed beside a ratio is a second answer
    // to one question.
    // The bar first, then the steel: the count is what the clause sizes, and
    // it needs the diameter. Reading the steel off a diameter nobody has set
    // yet said the ends were missing while the schedule below cut them.
    final dia = w.endBarDiaMm ?? (w.seismicWall == true ? 12.0 : null);
    final entered = w.endSteelMm2 ?? _computedEndSteelMm2(ac, dia);
    if (dia != null && dia > 0) {
      final double aBar = math.pi * dia * dia / 4;
      endBarDiaOut = dia;
      endBarCountOut = (0.002 * ac / aBar).ceil();
    }
    if (entered == null || dia == null) {
      seismicConcentratedCheck =
          'FIELD MISSING: the end bars - ${_n(insideMm2)} mm2 at each end inside '
          'the critical region (0.2 % of Ac) and ${_n(outsideMm2)} mm2 outside it '
          '(0.1 %), bar >= 12 mm; 6-8-3-3-3 (ب) and (ج), p.6-91. Corners and '
          'wall intersections carry the same rule and need the plan';
    } else {
      final perEnd = entered / 2;
      final ok = perEnd + 1e-9 >= insideMm2 && dia + 1e-9 >= 12;
      seismicConcentratedCheck =
          '${ok ? 'OK' : 'FAIL'} ${_n(perEnd)} mm2 at each end against '
          '${_n(insideMm2)} mm2 inside the critical region (0.2 % of Ac) and '
          '${_n(outsideMm2)} mm2 outside it (0.1 %); bar ${_n(dia)} mm against '
          '12 mm - 6-8-3-3-3 (ب) and (ج), p.6-91';
    }
  }

  // The steel the ends carry as designed - the entered bars when there are
  // some, and otherwise the count the clause above just sized. One number for
  // the row and for the schedule: a row that read only the entered count said
  // the ends were missing beside a schedule that cut thirty bars.
  final double? endSteelOutMm2 = endSteelMm2 ??
      (endBarCountOut == null || endBarDiaOut == null
          ? null
          : 2 * endBarCountOut * math.pi * endBarDiaOut * endBarDiaOut / 4.0);

  /// The minimum the total vertical steel is held to, and the one the row
  /// prints: 6-5's own figure when it is computed - it already carries the
  /// Table 6-14 row, the 0.40 % total floor and the 0.50 % of A_creq floor -
  /// and the local 0.50 % figure when it is not.
  final bool noLoad = sixFive?.noLoad ?? false;
  final double? steelMinLimit =
      noLoad ? null : (sixFive?.asMinTotalMm2 ?? asMinTotalMm2);

  // AL, AM, AN: the interaction points, on the section as a column.
  final kaCbd = c.ka * c.cbd;
  double? pb;
  double? mcb;
  double? p0;
  if (w.t != null && w.t! > 0 && w.length != null) {
    pb = c.fcd * w.t! * kaCbd * (w.length! - dPrime) / 1000;
    final blockDepth = kaCbd * (w.length! - dPrime);
    mcb = c.fcd * w.t! * blockDepth * (w.length! - blockDepth) / 2 / 1000000;
  }
  if (ac != null && asProvided != null) {
    p0 = (c.fcd * ac + (c.fyd - c.fcd) * asProvided) / 1000;
  }

  // AO: Mcap, by the same interaction the columns use.
  double? mCap;
  if (ac != null &&
      asProvided != null &&
      pb != null &&
      w.puKn != null &&
      pb > 0 &&
      p0 != null &&
      mcb != null &&
      asPerFace != null &&
      zArm != null) {
    final steelMoment = asPerFace * c.fyd * zArm / 1000000;
    if (w.puKn! <= pb) {
      mCap = steelMoment + w.puKn! / pb * mcb;
    } else {
      final drop = math.max(0, p0 - w.puKn!);
      final span = math.max(p0 - pb, 0.02 * p0);
      mCap = (mcb + steelMoment) * drop / span;
    }
  }

  // 6-8-3-5 / Eq 6-65, printed p.6-92: the shear a wall resists. The walls
  // sheet has no shear column, so the demand comes from the analysis - and
  // until it is entered the wall is NOT designed for shear. That is the row's
  // subject: a wall whose steel was sized on bending and a minimum is a wall
  // nobody has checked against its shear, and a screen that says nothing about
  // it reads as a wall that passed.
  final String shear65Check;
  double? shearDemandMpa;
  double? shearCapacityMpa;
  if (w.qU == null) {
    shear65Check =
        'NO SHEAR ENTERED: this wall is not designed for shear. 6-8-3-5 / '
        'Eq 6-65 (printed p.6-92) sizes the section against Q_u, and the walls '
        'sheet carries no shear column - enter Q_u from the analysis';
  } else if (ac == null ||
      w.length == null ||
      w.height == null ||
      w.length! <= 0 ||
      w.rhoPct == null) {
    shear65Check = 'REVIEW: enter t, L, H and rho % | 6-8-3-5, p.6-92';
  } else {
    final aspect = w.height! / w.length!;
    final s65 = WallsEngine.shear65Capacity(
      fcu: c.fcu,
      fy: c.fy,
      rhoPct: w.rhoPct!,
      aspect: aspect,
    );
    final qAct = w.qU! * 1000.0 / ac;
    final ductile = w.seismicWall == true;
    // 6-8-3-5 (ب) to (د), printed p.6-93: a wall with the required ductility
    // takes one and a quarter on the shear from the seismic loads, and drops
    // the concrete from its critical region only while the axial load is under
    // 0.05 f_cu A_c.
    final demand = ductile ? 1.25 * qAct : qAct;
    final concreteMayBeDropped =
        w.puKn != null && w.puKn! * 1000.0 < 0.05 * c.fcu * ac;
    final capacity =
        (ductile && concreteMayBeDropped) ? s65.steelTerm : s65.qMax;
    shearDemandMpa = demand;
    shearCapacityMpa = capacity;
    shear65Check = '${demand <= capacity ? 'OK' : 'FAIL'} '
        '${demand.toStringAsFixed(2)} vs ${capacity.toStringAsFixed(2)} N/mm2 - '
        '6-8-3-5 / Eq 6-65, p.6-92'
        '${ductile ? '; 1.25 x the seismic demand, and the concrete term is '
            '${concreteMayBeDropped ? 'dropped' : 'kept'} in the critical '
            'region (axial ${concreteMayBeDropped ? 'under' : 'at or over'} '
            '0.05 f_cu A_c)' : ''}'
        '${s65.capped ? '; the 0.55 sqrt(f_cu/gamma_c) cap governs' : ''}';
  }

  // The bar and the spacing, chosen from the area the design already holds.
  //
  // The engine computed As/face above; it never said which bar provides it. The
  // rules are the wall's own and they are printed in the code: 250 mm on the
  // vertical spacing and 200 mm on the horizontal (6-5-2-2-1 p.6-61 and 6-5-2-2
  // p.6-62), tightened to 200 mm on both when the wall is in the seismic system
  // (6-8-3-3-1-ب and 6-8-3-3-2-ب, p.6-91). The choice is made once, in
  // wall_bars.dart, so this engine and the walls screen cannot detail one wall
  // two ways.
  //
  // The area the bars carry is not the entered ratio alone: it is the larger of
  // the 6-5 minimum, the seismic floor of 0.25 % and the ratio, because a wall
  // detailed under the minimum its own rows print is a wall whose drawing and
  // whose design disagree. The minimum is applied here, to the choice, instead
  // of being printed beside it.
  double? barDiaMm;
  double? barSpacingMm;
  double? asProvidedPerFace;
  double? horizontalBarDiaMm;
  double? horizontalBarSpacingMm;
  double? horizontalProvidedPerFace;
  String steelSpacingCheck;
  String horizontalSpacingCheck;
  // The engine's own choice, kept so a row whose bars the engineer entered can
  // still say what it would have chosen. Null until the choice is made.
  WallBars? chosenBars;
  final tMm = w.t;
  final lengthMm = w.length;
  if (asPerFace == null || asPerFace <= 0) {
    steelSpacingCheck = tr('REVIEW: enter rho %');
    horizontalSpacingCheck = tr('REVIEW: enter rho %');
  } else if (tMm == null || tMm <= 0 || lengthMm == null || lengthMm <= 0) {
    steelSpacingCheck = tr('REVIEW: enter t and L');
    horizontalSpacingCheck = tr('REVIEW: enter t and L');
  } else {
    // 6-5's own minimum for the vertical steel, from the same function the
    // walls engine asks, and the seismic floor of 6-8-3-3-1 (أ) beside it.
    final verticalRequiredMm2 = math.max(
      math.max(sixFive?.asMinTotalMm2 ?? 0, 0.0025 * ac!),
      asProvided!,
    );
    // 6-5-2-2-2 p.6-62: 0.30 % for mild steel, 0.25 % from fy 350, against the
    // 0.25 % floor of 6-8-3-3-2 (أ). The sheet carries no horizontal input, so
    // this area has no ratio to be lifted by.
    final hRatio = c.fy >= 350 ? 0.25 : 0.30;
    final horizontalRequiredMm2 = math.max(hRatio / 100.0 * ac!, 0.0025 * ac!);
    final bars = wallBarsFor(
      verticalRequiredTotalMm2PerM: wallAreaPerMetre(
        totalMm2: verticalRequiredMm2,
        lengthMm: lengthMm,
      ),
      horizontalRequiredTotalMm2PerM: wallAreaPerMetre(
        totalMm2: horizontalRequiredMm2,
        lengthMm: lengthMm,
      ),
      seismicWall: w.seismicWall,
      verticalAreaBasis:
          'the larger of the 6-5 minimum, the 0.25 % seismic floor and rho '
          '${w.rhoPct!.toStringAsFixed(2)} % = ${_n(verticalRequiredMm2)} mm2',
      horizontalAreaBasis:
          'the larger of ${hRatio.toStringAsFixed(2)} % and 0.25 % of the '
          'section = ${_n(horizontalRequiredMm2)} mm2',
    );
    barDiaMm = bars.vertical.placed ? bars.vertical.diameterMm : null;
    barSpacingMm = bars.vertical.placed ? bars.vertical.spacingMm : null;
    asProvidedPerFace = bars.vertical.placed
        ? bars.vertical.providedPerFaceMm2PerM * lengthMm / 1000
        : null;
    chosenBars = bars;
    steelSpacingCheck = bars.vertical.note;
    horizontalBarDiaMm =
        bars.horizontal.placed ? bars.horizontal.diameterMm : null;
    horizontalBarSpacingMm =
        bars.horizontal.placed ? bars.horizontal.spacingMm : null;
    horizontalProvidedPerFace = bars.horizontal.placed
        ? bars.horizontal.providedPerFaceMm2PerM * lengthMm / 1000
        : null;
    horizontalSpacingCheck = bars.horizontal.note;

    // The bars the engineer entered are the bars. They are what the sheet
    // draws, what the schedule builds and what every row judges; the engine's
    // choice above fills a gap only. Where the two differ the sheet says so in
    // words instead of drawing a bar nobody asked for: a drawing is an
    // instruction to build, and an instruction that silently differs from the
    // engineer's own decision is a construction error waiting to happen.
    final double? enteredVDia = w.barDiaMm;
    final double? enteredVSpace = w.barSpacingMm;
    if (enteredVDia != null &&
        enteredVDia > 0 &&
        enteredVSpace != null &&
        enteredVSpace > 0) {
      final double engineDia = barDiaMm ?? 0;
      final double engineSpace = barSpacingMm ?? 0;
      barDiaMm = enteredVDia;
      barSpacingMm = enteredVSpace;
      asProvidedPerFace = math.pi /
          4 *
          enteredVDia *
          enteredVDia *
          1000 /
          enteredVSpace *
          lengthMm /
          1000;
      // The note is rebuilt below, from the entered pair, once the ceilings
      // that pair sets are known.
    }
    final double? enteredHDia = w.hBarDiaMm;
    final double? enteredHSpace = w.hBarSpacingMm;
    if (enteredHDia != null &&
        enteredHDia > 0 &&
        enteredHSpace != null &&
        enteredHSpace > 0) {
      final double engineDia = horizontalBarDiaMm ?? 0;
      final double engineSpace = horizontalBarSpacingMm ?? 0;
      horizontalBarDiaMm = enteredHDia;
      horizontalBarSpacingMm = enteredHSpace;
      horizontalProvidedPerFace = math.pi /
          4 *
          enteredHDia *
          enteredHDia *
          1000 /
          enteredHSpace *
          lengthMm /
          1000;
      // The note is rebuilt below, from the entered pair, once the ceilings
      // that pair sets are known.
    }
  }

  /// What the seismic floor asks when it is NOT the governing minimum.
  ///
  /// 6-8-3-3-1 (أ) asks 0.25 % of Ac and 6-5's floor is above it on every wall
  /// bent on one face, so the floor almost never decides - but it is a real
  /// requirement and a reader is entitled to see it. It rides in `steel_min`'s
  /// sentence instead of standing as a row that is grey on every wall: a row
  /// with no verdict on every wall teaches a reader to skip a line, and a
  /// number that disappears teaches him nothing.
  final String seismicFloorSentence =
      (seismic != null && !seismic.verticalFromSeismic)
      ? ' The seismic floor of 6-8-3-3-1 (أ) is '
            '${_n(seismic.verticalSeismicMm2)} mm2 (0.25 % of Ac, p.6-91) and '
            '6-5 is above it at ${_n(seismic.verticalTotalRequiredMm2)} mm2, so '
            '6-5 governs.'
      : '';

  /// The steel the wall will actually carry: the bars the engine chose, both
  /// faces, which is the number the schedule prints and the drawing shows.
  ///
  /// It is NOT [asProvided]. That one is rho × Ac, the ratio the engineer
  /// typed, and the bars are chosen to carry the LARGER of it, 6-5's minimum and
  /// the seismic floor - so on a 200 x 4000 wall at 0.25 % the ratio is 2000 mm2
  /// and the bars carry 3590. Judged on the ratio, the row marked REVIEW a wall
  /// whose steel the engine had already sized to 3200, and the sheet's schedule
  /// printed a heavier bar than the check believed was there. The ratio stays
  /// the design input; the verdict follows the steel.
  final double? asDetailedMm2 = (asProvidedPerFace != null && asProvidedPerFace! > 0)
      ? 2 * asProvidedPerFace!
      : asProvided;

  // 6-8-3-3-2 (ج), printed p.6-91: the tie is 8 mm or 0.25 d_b, whichever is
  // larger, and it crosses the wall at not fewer than four points a square
  // metre. Four points a square metre is one tie each 500 mm by 500 mm, so the
  // spacing is the clause's own count and not a number chosen here.
  final double? tieVBar = w.barDiaMm ?? barDiaMm;
  final bool tieFromBar = tieVBar != null &&
      WallsEngine.seismicTieBarFraction * tieVBar > WallsEngine.seismicTieMinMm;
  final double tieMin = tieFromBar
      ? WallsEngine.seismicTieBarFraction * tieVBar!
      : WallsEngine.seismicTieMinMm;
  if (seismic == null) {
    seismicTieCheck = 'REVIEW: enter t, L and rho | 6-8-3-3-2, p.6-91';
  } else if (!seismic.tieApplies) {
    seismicTieCheck = 'not required: the vertical distributed steel is '
        '${(asProvided! / ac! * 100).toStringAsFixed(2)} % of Ac, not over '
        '1 % - 6-8-3-3-2 (ties item), p.6-91';
  } else {
    final tieBar = wallBarDiameters.firstWhere(
      (d) => d + 1e-9 >= tieMin,
      orElse: () => wallBarDiameters.last,
    );
    final tieSpacing =
        (1000 / math.sqrt(seismic.tiePointsPerM2.toDouble())).floorToDouble();
    tieBarMm = tieBar;
    tieSpacingMm2 = tieSpacing;
    seismicTieCheck =
        'REQUIRED T${_n(tieBar)}@${_n(tieSpacing)} both ways: closed ties >= '
        '${_n(tieMin)} mm '
        '${tieFromBar ? '(0.25 d_b of the ${_n(tieVBar!)} mm vertical bar, above the 8 mm floor)' : '(the 8 mm floor; a quarter of the vertical bar is under it)'}, '
        'crossing the wall thickness at >= ${seismic.tiePointsPerM2} points per '
        'm2 - the vertical distributed steel is '
        '${(asProvided! / ac! * 100).toStringAsFixed(2)} % of Ac, over 1 % '
        '(6-8-3-3-2 (ج), ⁦p.6-91)⁩';
  }

  // AQ: the moment route's verdict, with the sheet's REVIEW wording.
  String momentCheck;
  if (ac == null) {
    momentCheck = tr('REVIEW: enter t and L');
  } else if (md == null) {
    momentCheck = tr('REVIEW: enter Pu, M2 and M1');
  } else if (w.rhoPct == null) {
    momentCheck = tr('REVIEW: enter ρ %');
  } else if (mCap == null) {
    momentCheck = tr('REVIEW: capacity undefined');
  } else if (md <= mCap) {
    momentCheck = '';
  } else {
    momentCheck =
        'FAIL Mcap ${_n(mCap)} < Md ${_n(md)} kN·m (6-4-4; the design moments '
        'are 6-38 and 6-39, p.6-46)';
  }

  // The Q_u row's sentence: who wrote the number, and by what route the
  // analysis got it. No number is typed in either sentence - the row carries
  // the number in its value column - so the dictionary holds one sentence per
  // case and the engine holds no Arabic of its own.
  final (String qUNoteEn, String qUNoteAr) = w.qU == null
      ? _pair(
          'not computed: the project holds no seismic run with a base shear, '
          'and no Q_u is entered',
        )
      : (w.qUOverridden
          ? _pair(
              'entered by the engineer, and it governs over the analysis\'s '
              'share of the storey shear (8-7-3-2-3 item 5, p.137)',
            )
          : _pairf(
              'the wall\'s share of the shear at storey {0} - the forces at and '
              'above it - divided over the walls of that storey by their own '
              'stiffness (8-7-3-2-3 item 5, p.137) with the torsional factor of '
              '8-7-3-2-4, Eq 8-20',
              <String>['${(w.qUShare?.level ?? 0) + 1}'],
            ));

  // The wall's verdicts as `Check`, the one shape every screen reads.
  //
  // They were free text: 'OK ...', 'FAIL ...', 'REVIEW: ...' in a string, which
  // no screen can filter, count or put a `blocks` on, and which left the walls
  // as the one family outside the seven states. Each row below carries the same
  // number the sentence above it prints, the limit it was held to, the clause
  // and the page, and its state - so a row that could not be computed is not a
  // red mark, and a failure is not a sentence the reader has to parse.
  //
  // The effective bars are the ones the wall is detailed with: what the row
  // carries when somebody typed a bar, and the engine's own choice otherwise.
  final double? effVBar = w.barDiaMm ?? barDiaMm;
  final double? effVSpace = w.barSpacingMm ?? barSpacingMm;
  final double? effHBar = w.hBarDiaMm ?? horizontalBarDiaMm;
  final double? effHSpace = w.hBarSpacingMm ?? horizontalBarSpacingMm;
  final bool barsFromEngine = w.barDiaMm == null || w.barSpacingMm == null;
  final double vCeiling = wallVerticalMaxSpacing(w.seismicWall).mm;
  final String vCeilingClause = wallVerticalMaxSpacing(w.seismicWall).clause;
  // 6-5-2-2-2 (p.6-62) caps the horizontal spacing at 15 d_b of the VERTICAL
  // bar or 200 mm, whichever is smaller, so the ceiling needs the vertical bar
  // and is null until there is one: a ceiling computed from a bar nobody has is
  // a pass on a number nobody derived.
  final ({double mm, String clause, bool fromFifteen})? hCeilingCall =
      (effVBar == null || effVBar <= 0)
      ? null
      : wallHorizontalMaxSpacing(
          seismicWall: w.seismicWall,
          verticalBarMm: effVBar,
        );
  final double? hCeiling = hCeilingCall?.mm;
  final double hFloor = wallHorizontalMinBar(w.seismicWall, effVBar ?? 0);

  // The note has to describe the bars the row JUDGES.
  //
  // The verdict measures effVBar/effVSpace (the engineer's when he entered
  // them, the engine's when he did not) against vCeiling and hCeiling, and the
  // horizontal ceiling is 15 d_b of the vertical bar - so an entered vertical
  // bar moves it. The note was built from the engine's own choice, which made a
  // row read "OK T10@150 ... 150 <= 150" over a verdict of FAIL on the phi 12
  // at 200 the wall is drawn with: one row, two pairs of bars. The note is
  // built again here, from the pair the verdict measured, and the engine's
  // choice follows as information rather than leading as the answer.
  if (!barsFromEngine && chosenBars != null) {
    String withEngineChoice(String note, WallBarCall chosen, double dia,
        double space) {
      if (chosen.diameterMm <= 0 ||
          (chosen.diameterMm == dia && chosen.spacingMm == space)) {
        return note;
      }
      return '$note The engine would have chosen phi ${_n(chosen.diameterMm)} '
          'at ${_n(chosen.spacingMm)} mm.';
    }

    if (effVBar != null && effVSpace != null) {
      final WallBarCall entered = WallBarCall(
        face: WallSteelFace.vertical,
        diameterMm: effVBar,
        spacingMm: effVSpace,
        requiredTotalMm2PerM: chosenBars!.vertical.requiredTotalMm2PerM,
        maxSpacingMm: vCeiling,
        maxSpacingClause: vCeilingClause,
        minBarMm: chosenBars!.vertical.minBarMm,
        areaBasis: chosenBars!.vertical.areaBasis,
        placed: true,
        maxProvidedPerFaceMm2PerM: chosenBars!.vertical.maxProvidedPerFaceMm2PerM,
      );
      steelSpacingCheck = withEngineChoice(
          entered.note, chosenBars!.vertical, effVBar, effVSpace);
    }
    if (effHBar != null && effHSpace != null && hCeilingCall != null) {
      final WallBarCall entered = WallBarCall(
        face: WallSteelFace.horizontal,
        diameterMm: effHBar,
        spacingMm: effHSpace,
        requiredTotalMm2PerM: chosenBars!.horizontal.requiredTotalMm2PerM,
        maxSpacingMm: hCeilingCall.mm,
        maxSpacingClause: hCeilingCall.clause,
        minBarMm: hFloor,
        areaBasis: chosenBars!.horizontal.areaBasis,
        placed: true,
        maxProvidedPerFaceMm2PerM:
            chosenBars!.horizontal.maxProvidedPerFaceMm2PerM,
      );
      horizontalSpacingCheck = withEngineChoice(
          entered.note, chosenBars!.horizontal, effHBar, effHSpace);
    }
  }

  // The M-N interaction of the section, as an EXTRA check.
  //
  // It is not clause 6-56 and it does not replace it: 6-56 is an axial capacity,
  // and this is the section read as a column bent in its own plane (6-4-2 to
  // 6-4-6, which 6-5-2-1-1-أ sends the wall to). The two can disagree - a wall
  // inside its 6-56 capacity can sit outside the interaction diagram - and when
  // they do, both rows show. One covering for the other is how a screen stops
  // being readable.
  double? mnUtilisation;
  if (ac != null &&
      w.rhoPct != null &&
      w.t != null &&
      w.t! > 0 &&
      w.length != null &&
      w.length! > 0 &&
      effVBar != null) {
    final interaction = WallInteraction.of(w, c, barDiaMm: effVBar);
    // Null when the section is not defined; the row above already says what it
    // needs, so the extra analysis stays not computed rather than plotting a
    // curve on a wall that is not there.
    if (interaction != null) {
      mnUtilisation = interaction.demandOf(w)?.utilisation;
    }
  }

  // 6-8-3-6, printed p.6-93: the clause prints no number, so its row is a
  // state and not a value - محقق / غير محقق / مش محدد, and مش منطبق for a wall
  // the clause is not about. A number here would be read as a computed check,
  // and the row says in words that it is a condition.
  final nonSeismic = NonSeismicElement.of(seismicWall: w.seismicWall);
  final (nonSeismicEn, nonSeismicAr) = switch (nonSeismic.state) {
    ClauseState.notApplicable => _pair(
        'cl 6-8-3-6, p.6-93: state NOT APPLICABLE - the wall was taken as part of '
        'the seismic-resisting system, and the clause is about the elements '
        'that were not. A condition, not a computation.'),
    ClauseState.undetermined => _pair(
        'cl 6-8-3-6, p.6-93: state UNDETERMINED - nobody has said whether the wall '
        'is part of the seismic-resisting system, so it is not known whether '
        'the clause is about this wall at all. The clause asks for a minimum '
        'ductility, a design for the moments and shears from the lateral '
        'displacement, and transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1. A '
        'condition, not a computation.'),
    ClauseState.met => _pair('cl 6-8-3-6, p.6-93: state MET.'),
    ClauseState.notMet => _pair(
        'cl 6-8-3-6, p.6-93: state NOT VERIFIED - the wall was stated as outside '
        'the seismic-resisting system, and the clause still asks it for a '
        'minimum ductility, a design for the moments and shears the lateral '
        'displacement produces (or detailing that lets a plastic hinge form), '
        'and transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1. None of the three is '
        'arithmetic and this engine checks none of them, so "not verified" is '
        'about the engine, not a defect it found in the wall. A condition, not '
        'a computation.'),
  };

  // 6-8-3-7, printed p.6-93 with ج and د on p.6-94: the tie beam between coupled
  // shear walls. The ratio of clear span to total depth decides the route, and
  // on the diagonal route the clause prints two numbers this can check - four
  // bars in each set, and q_u of equation 6-66.
  final coupling = CouplingBeam.of(
    clearSpanMm: w.couplingClearSpanMm,
    totalDepthMm: w.couplingTotalDepthMm,
    diagonalBarsPerSet: w.couplingDiagonalBarsPerSet,
    diagonalSetAreaMm2: w.couplingDiagonalSetAreaMm2,
    angleDeg: w.couplingDiagonalAngleDeg,
    beamWidthMm: w.couplingBeamWidthMm,
    effectiveDepthMm: w.couplingEffectiveDepthMm,
    fy: c.fy,
    fcu: c.fcu,
    gammaC: kGammaC,
  );
  final couplingRatio = coupling.ratio?.toStringAsFixed(2);

  /// The coupling route's sentence: one key per route, the ratio its slot, and
  /// the Arabic in the dictionary. The engine holds no sentence in one language.
  const String branchBeams =
      'clear span / total depth = {0} >= 4, so the beam satisfies 6-8-2-3-1';
  const String branchEither =
      'clear span / total depth = {0} is between 2 and 4, so the beam may take 6-8-2-3-1 or the two crossing sets (item \u062c, p.6-94)';
  const String branchDiagonal =
      'clear span / total depth = {0} <= 2, so the beam takes two crossing sets of symmetric diagonal steel about mid-span, figure 6-44';
  const String branchUndetermined =
      'the clear span and the total depth are not held';
  final String couplingBranchKey = switch (coupling.route) {
    CouplingRoute.beams => branchBeams,
    CouplingRoute.either => branchEither,
    CouplingRoute.diagonal => branchDiagonal,
    CouplingRoute.undetermined => branchUndetermined,
  };
  final couplingBranchEn =
      fillSlots(couplingBranchKey, <String>['$couplingRatio']);
  final couplingBranchAr = arf(couplingBranchKey, <String>['$couplingRatio']);
  final couplingDetailEn = coupling.route == CouplingRoute.beams
      ? 'the beam itself is not designed by this engine'
      : 'each set not fewer than 4 bars'
          '${coupling.barsOk == null ? ' (the count is not held)' : ' (${coupling.barsPerSet} bars, ${coupling.barsOk! ? 'met' : 'not met'})'}'
          '; ties per 6-8-2-2-3 and the bars run into the wall by the tension '
          'development length, both detailing and not arithmetic'
          '${coupling.qU == null ? '; q_u of eq 6-66 needs ${coupling.missing.join(', ')}' : '; q_u = ${coupling.qU!.toStringAsFixed(2)} N/mm2 against the cap ${coupling.qCap!.toStringAsFixed(2)} N/mm2, ${coupling.qOk! ? 'met' : 'not met'} - equation 6-66 caps the shear stress, so q_u is an upper limit and not a resistance to design against'}';
  final couplingDetailAr = coupling.route == CouplingRoute.beams
      ? 'والكمرة نفسها مش مصممة هنا — الفرع هو اللي محسوب'
      : 'وكل مجموعة ≥ ٤ أسياخ (د)'
          '${coupling.barsOk == null ? ' (العدد مش مدخل)' : ' (${coupling.barsPerSet} سيخ، ${coupling.barsOk! ? 'مقبول' : 'مرفوض'})'}'
          ' · وكانات كل مجموعة طبقا للبند 6-8-2-2-3 والأسياخ تمتد جوه الحائط بطول '
          'التماسك في الشد — الشرطين دول تفصيل ومش حساب'
          '${coupling.qU == null ? ' · وq_u (معادلة 6-66) محتاجة: ${coupling.missing.join(' · ')}' : ' · وq_u = ${coupling.qU!.toStringAsFixed(2)} ن/مم² مقابل الحد ${coupling.qCap!.toStringAsFixed(2)} ن/مم² — ${coupling.qOk! ? 'مقبول' : 'مرفوض'} · معادلة ٦-٦٦ حد أعلى على إجهاد القص، فـq_u سقف مش مقاومة يتصمم عليها'}';

  final checks = <Check>[
    Check(
      id: 'slenderness',
      elementId: 'walls',
      nameKey: 'Slenderness against its limit',
      verdict: _verdictOf(slendernessCheck),
      source: const SourceRef.code('Tables 6-13-a and 6-13-b', page: '6-59'),
      value: lambda,
      limit: lambdaLimit,
      atMost: true,
      noteEn: slendernessCheck,
      noteAr: tr(
          'the slenderness ratio against the limit the table gives this restraint'),
      fillInEn: lambda == null || lambdaLimit == null
          ? 'enter t, H, Lf and the bracing class'
          : '',
      fillInAr: lambda == null || lambdaLimit == null
          ? tr('enter t, H, Lf and bracing 1 or 2')
          : '',
    ),
    Check(
      id: 'axial_6_56',
      elementId: 'walls',
      nameKey: 'Axial capacity, Eq 6-56',
      verdict: _verdictOf(capacityCheck),
      source: const SourceRef.code('Eq 6-56', page: '6-61'),
      value: utilisation,
      limit: 1,
      atMost: true,
      noteEn: capacityCheck,
      noteAr: tr('the Eq 6-56 capacity against Pu'),
      fillInEn: utilisation == null ? 'enter t, H, k and Pu' : '',
      fillInAr: utilisation == null ? tr('enter t, H, k and Pu') : '',
    ),
    Check(
      id: 'steel_min',
      elementId: 'walls',
      nameKey: 'Minimum vertical steel',
      // 6-5-2-2-1-1 printed p.6-61: the total vertical steel is not below
      // 0.50 per cent of A_creq, the concrete area the design requires, and
      // Table 6-14 sets the rows. The total is the distributed steel plus the
      // concentrated steel at the ends. The 0.40 per cent seismic floor is its
      // own row (total_vertical_floor_6_5); measuring the distributed steel alone
      // against the 0.40 per cent of the whole section was a unit error, not
      // severity, and it failed walls that the other row passed.
      // One number for the comparison and for the limit. The row used to test
      // the total against the local 0.50 %-of-A_creq figure and print the
      // Table 6-14 limit beside it, so a wall with 2000 mm2 against a 3200 mm2
      // limit came out PASS while its own note read "2000 against 3200" - a
      // shortfall of 1200 mm2 wearing a green tick. The limit printed is the
      // limit tested.
      verdict: asDetailedMm2 == null || steelMinLimit == null
          ? CheckVerdict.notComputed
          : (asDetailedMm2 + (endSteelOutMm2 ?? 0) + 1e-9 >= steelMinLimit
              ? CheckVerdict.pass
              : (endSteelOutMm2 == null
                  ? CheckVerdict.review
                  : CheckVerdict.fail)),
      source: const SourceRef.code('6-5-2-2-1 and Table 6-14', page: '6-61'),
      value: asDetailedMm2 == null ? null : asDetailedMm2 + (endSteelOutMm2 ?? 0),
      limit: steelMinLimit,
      unit: 'mm2',
      noteEn: noLoad
          ? 'no load on this wall, so nothing is designed: Pu and M are both '
                'zero and Table 6-14 is not reached'
          : 'total vertical steel (the bars both faces + concentrated) '
          '${asDetailedMm2 == null ? 'not held' : '${_n(asDetailedMm2 + (endSteelOutMm2 ?? 0))} mm2'} '
          'against As,min ${steelMinLimit == null ? 'not computed' : '${_n(steelMinLimit)} mm2'} '
          'from Table 6-14, never below 0.50 per cent of A_creq '
          '(${_n(asMinTotalMm2 ?? 0)} mm2).$seismicFloorSentence',
      noteAr: seismicFloorSentence.isEmpty
          ? tr('the total vertical steel against 0.50 per cent of A_creq')
          : trf(
              'the total vertical steel against 0.50 per cent of A_creq{0}',
              <String>[
                trf(
                  ' · the seismic floor of 6-8-3-3-1 is {0} mm2 and 6-5 is above it at {1}, so 6-5 governs',
                  <String>[
                    _n(seismic?.verticalSeismicMm2 ?? 0),
                    _n(seismic?.verticalTotalRequiredMm2 ?? 0),
                  ],
                ),
              ],
            ),
      fillInEn: asProvided == null ? 'enter rho %' : '',
      fillInAr: asProvided == null ? tr('enter rho %') : '',
    ),
    Check(
      id: 'steel_max',
      elementId: 'walls',
      nameKey: 'Maximum vertical steel',
      // 6-5-2-2-1-1 p.6-61: the 4 per cent ceiling is on the TOTAL vertical
      // steel against the actual section, the same quantity the floor row
      // measures - a ceiling on the distributed steel alone would let a wall
      // pass with the ends carrying it over 4 per cent.
      verdict: asMax == null || asDetailedMm2 == null || noLoad
          ? CheckVerdict.notComputed
          : (asDetailedMm2 + (endSteelOutMm2 ?? 0) <= asMax + 1e-9
              ? CheckVerdict.pass
              : CheckVerdict.fail),
      source: const SourceRef.code('6-5-2-2-1', page: '6-61'),
      value: asDetailedMm2 == null ? null : asDetailedMm2 + (endSteelOutMm2 ?? 0),
      limit: asMax,
      unit: 'mm2',
      atMost: true,
      noteEn: noLoad
          ? 'no load on this wall, so nothing is designed: Pu and M are both '
                'zero and the 0.40 % floor is not reached'
          : asDetailedMm2 == null
          ? 'no vertical steel is held'
          : '${_n(asDetailedMm2 + (endSteelOutMm2 ?? 0))} mm2 of vertical steel '
              'against the ${_n(asMax ?? 0)} mm2 ceiling, 4 % of the section '
              '(6-5-2-2-1, p.6-61)',
      noteAr: tr('the 4 % ceiling on the actual section'),
      fillInEn: asMax == null ? 'enter t and L' : '',
      fillInAr: asMax == null ? tr('enter t and L') : '',
    ),
    Check(
      id: 'vertical_bar_diameter',
      elementId: 'walls',
      nameKey: 'Vertical bar diameter',
      verdict: effVBar == null
          ? CheckVerdict.notComputed
          : (effVBar >= 10 ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('6-5-2-2-1', page: '6-61'),
      value: effVBar,
      limit: 10,
      unit: 'mm',
      noteEn: effVBar == null
          ? 'no bar'
          : 'T${_n(effVBar)} against the 10 mm floor'
              '${barsFromEngine ? ' (the engine chose it)' : ' (entered)'}',
      noteAr: tr('the vertical bar against the 10 mm floor'),
      fillInEn:
          effVBar == null ? 'enter rho % so the engine can choose the bar' : '',
      fillInAr: effVBar == null ? tr('enter rho % to choose the bar') : '',
    ),
    Check(
      id: 'vertical_bar_spacing',
      elementId: 'walls',
      nameKey: 'Vertical bar spacing',
      verdict: effVSpace == null
          ? CheckVerdict.notComputed
          : (effVSpace <= vCeiling ? CheckVerdict.pass : CheckVerdict.fail),
      source: w.seismicWall == false
          ? const SourceRef.code('6-5-2-2-1', page: '6-61')
          : const SourceRef.code('6-8-3-3-1-ب', page: '6-91'),
      value: effVSpace,
      limit: vCeiling,
      unit: 'mm',
      atMost: true,
      noteEn: steelSpacingCheck,
      // The clause address inside an Arabic line is Arabic too: a Latin "p."
      // in front of a number throws the number to the other end of the line.
      noteAr: trf('the vertical spacing against the {0} ceiling', [
        vCeilingClause.replaceAll('p.', tr('p.')),
      ]),
      fillInEn: effVSpace == null
          ? 'enter rho % so the engine can choose the spacing'
          : '',
      fillInAr:
          effVSpace == null ? tr('enter rho % to choose the spacing') : '',
    ),
    Check(
      id: 'horizontal_bar_diameter',
      elementId: 'walls',
      nameKey: 'Horizontal bar diameter',
      verdict: effHBar == null
          ? CheckVerdict.notComputed
          : (effHBar >= hFloor ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('6-5-2-2', page: '6-62'),
      value: effHBar,
      limit: hFloor,
      provided: effHBar,
      requirement: hFloor,
      unit: 'mm',
      noteEn: horizontalSpacingCheck,
      noteAr: tr(
          'the horizontal bar against its floor (8 mm or a quarter of the vertical bar)'),
      fillInEn:
          effHBar == null ? 'enter rho % so the engine can choose the bar' : '',
      fillInAr: effHBar == null ? tr('enter rho % to choose the bar') : '',
    ),
    Check(
      id: 'horizontal_bar_spacing',
      elementId: 'walls',
      nameKey: 'Horizontal bar spacing',
      verdict: effHSpace == null || hCeiling == null
          ? CheckVerdict.notComputed
          : (effHSpace <= hCeiling! ? CheckVerdict.pass : CheckVerdict.fail),
      source: (hCeilingCall?.fromFifteen ?? false) ||
              (hCeilingCall != null && w.seismicWall == false)
          ? const SourceRef.code('6-5-2-2-2', page: '6-62')
          : const SourceRef.code('6-8-3-3-2-ب', page: '6-91'),
      value: effHSpace,
      limit: hCeiling,
      unit: 'mm',
      atMost: true,
      noteEn: horizontalSpacingCheck,
      noteAr: hCeiling == null
          ? tr('the horizontal spacing needs the vertical bar')
          : trf('the horizontal spacing against the {0} mm ceiling', <String>[
              _n(hCeiling!),
            ]),
      fillInEn: hCeiling == null
          ? 'enter the vertical bar: 15 d_b sets the horizontal spacing'
          : (effHSpace == null
                ? 'enter rho % so the engine can choose the spacing'
                : ''),
      fillInAr: hCeiling == null
          ? tr('enter the vertical bar: 15 d_b sets the horizontal spacing')
          : (effHSpace == null
                ? tr('enter rho % to choose the spacing')
                : ''),
    ),
    Check(
      id: 'moment',
      elementId: 'walls',
      nameKey: 'Moment capacity against the design moment',
      verdict: _verdictOf(momentCheck),
      source: const SourceRef.code('6-4-4 to 6-4-6, Eqs 6-38 and 6-39',
          page: '6-46'),
      value: md,
      limit: mCap,
      unit: 'kN.m',
      atMost: true,
      noteEn: momentCheck.isEmpty
          ? 'Mcap ${_n(mCap ?? 0)} >= Md ${_n(md ?? 0)} kN.m'
          : momentCheck,
      noteAr: tr(
          'the moment capacity from the interaction against M2, the design moment'),
      fillInEn: md == null ? 'enter Pu, M2 and M1' : '',
      fillInAr: md == null ? tr('enter Pu, M2 and M1') : '',
    ),
    // The extra analysis, and the row says it is not a clause.
    Check(
      id: 'mn_interaction',
      elementId: 'walls',
      nameKey: 'M-N interaction in the wall plane (extra analysis)',
      verdict: mnUtilisation == null
          ? CheckVerdict.notComputed
          : (mnUtilisation <= 1 ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.method(
        'M-N interaction of the wall section as a column bent in its own plane '
        '(an extra analysis, not a clause)',
      ),
      value: mnUtilisation,
      limit: 1,
      atMost: true,
      evidence: CheckEvidence.calculation,
      noteEn: mnUtilisation == null
          ? 'not computed: the section or the vertical steel is not known'
          : 'Demand is ${mnUtilisation.toStringAsFixed(2)} of the diagram at '
              'Pu ${_n(w.puKn ?? 0)} kN and M ${_n(w.m2Knm ?? 0)} kN.m on '
              'T${_n(effVBar!)} in two curtains. An extra analysis beside the '
              '6-56 row, not a clause; the two are read together and neither '
              'covers the other',
      noteAr: tr(
          'an extra analysis beside the 6-56 row, not a clause; the two are read together'),
      fillInEn: mnUtilisation == null ? 'enter t, L, rho and Pu' : '',
      fillInAr: mnUtilisation == null ? tr('enter t, L, rho and Pu') : '',
    ),
    // The row is here when the 6-8-3-3-1 floor is the one that decides, and
    // absent when 6-5 is above it - the sentence in steel_min carries the floor
    // then. A row that is grey on every wall is a row a reader learns to skip.
    if (seismic == null || seismic.verticalFromSeismic)
      Check(
        id: 'seismic_vertical',
        elementId: 'walls',
        nameKey: 'Vertical distributed steel, 6-5 and the seismic floor',
      // The row only appears when this floor is the governing minimum, so its
      // verdict is this floor's own comparison - the drawn steel against the
      // 0.25 % floor, not the ratio somebody typed.
      verdict: seismic == null || asDetailedMm2 == null
          ? _verdictOf(seismicVerticalCheck)
          : (asDetailedMm2 + 1e-9 >= seismic.verticalSeismicMm2
              ? CheckVerdict.pass
              : CheckVerdict.fail),
      source: const SourceRef.code('6-8-3-3-1-أ', page: '6-91'),
      value: asDetailedMm2,
      // The row is 6-8-3-3-1 (أ), so its limit is that clause's floor. The
      // 6-5 total is the steel_min row's limit; one row, one clause.
      limit: seismic?.verticalSeismicMm2,
      unit: 'mm2',
      noteEn: seismicVerticalCheck,
      noteAr: seismicFloorSentence.isEmpty
          ? tr('the distributed vertical steel against the seismic floor and 6-5')
          : trf(
              'the distributed vertical steel against the seismic floor and 6-5',
              const <String>[],
            ),
      fillInEn: seismic == null ? 'enter t, L and rho' : '',
      fillInAr: seismic == null ? tr('enter t, L and rho') : '',
    ),
    Check(
      id: 'seismic_vertical_bar',
      elementId: 'walls',
      nameKey: 'Vertical bar and spacing, seismic clause',
      verdict: effVBar == null || effVSpace == null
          ? CheckVerdict.notComputed
          : (w.seismicWall == false
              ? CheckVerdict.notApplicable
              : (effVBar >= 10 && effVSpace <= 200
                  ? CheckVerdict.pass
                  : CheckVerdict.fail)),
      source: const SourceRef.code('6-8-3-3-1-ب', page: '6-91'),
      value: effVSpace,
      limit: 200,
      unit: 'mm',
      atMost: true,
      noteEn: seismicVerticalBarCheck,
      noteAr: tr('the vertical bar and spacing under 6-8-3-3-1 (b)'),
      fillInEn: effVBar == null ? 'enter rho %' : '',
      fillInAr: effVBar == null ? tr('enter rho %') : '',
    ),
    Check(
      id: 'horizontal_area',
      elementId: 'walls',
      nameKey: 'Horizontal distributed steel area',
      // One computation, two rows: seismic.horizontalRequiredMm2 is the area the
      // bars are detailed from (wallSeismicMinimums), and this row reads the
      // same number rather than computing a second minimum. It is the larger of
      // 6-5-2-2-2 p.6-62 - 0.30 % of Ac for fy 240, 0.25 % from fy 350 - and
      // 6-8-3-3-2 (أ) p.6-91, 0.25 % of Ac.
      verdict: seismic == null || horizontalProvidedPerFace == null
          ? CheckVerdict.notComputed
          : (2 * horizontalProvidedPerFace! + 1e-9 >=
                  seismic!.horizontalRequiredMm2
              ? CheckVerdict.pass
              : CheckVerdict.fail),
      source: const SourceRef.code('6-8-3-3-2 (أ) and 6-5-2-2-2', page: '6-91'),
      value: horizontalProvidedPerFace == null
          ? null
          : 2 * horizontalProvidedPerFace!,
      limit: seismic?.horizontalRequiredMm2,
      unit: 'mm2',
      noteEn: 'horizontal steel over both faces '
          '${horizontalProvidedPerFace == null ? 'not held' : '${_n(2 * horizontalProvidedPerFace!)} mm2'} '
          'against ${seismic == null ? 'no requirement' : '${_n(seismic!.horizontalRequiredMm2)} mm2'} '
          'on Ac: the larger of 0.30 % (fy 240) or 0.25 % (fy 350 and up) from '
          '6-5-2-2-2 and 0.25 % from 6-8-3-3-2 (أ)',
      noteAr: tr('the horizontal area over both faces against the larger of '
          '6-5-2-2-2 and 6-8-3-3-2 (a), on Ac'),
      fillInEn:
          horizontalProvidedPerFace == null ? 'enter the horizontal bars' : '',
      fillInAr: horizontalProvidedPerFace == null
          ? tr('enter the horizontal bars')
          : '',
    ),
    Check(
      id: 'seismic_horizontal_bar',
      elementId: 'walls',
      nameKey: 'Horizontal bar and spacing, seismic clause',
      verdict: effHBar == null || effHSpace == null
          ? CheckVerdict.notComputed
          : (w.seismicWall == false
              ? CheckVerdict.notApplicable
              : (effHBar >= 10 && effHSpace <= 200
                  ? CheckVerdict.pass
                  : CheckVerdict.fail)),
      source: const SourceRef.code('6-8-3-3-2-ب', page: '6-91'),
      value: effHSpace,
      limit: 200,
      unit: 'mm',
      atMost: true,
      noteEn: seismicHorizontalBarCheck,
      noteAr: tr('the horizontal bar and spacing under 6-8-3-3-2 (b)'),
      fillInEn: effHBar == null ? 'enter rho %' : '',
      fillInAr: effHBar == null ? tr('enter rho %') : '',
    ),
    Check(
      id: 'seismic_ties',
      elementId: 'walls',
      nameKey: 'Ties linking the vertical and horizontal steel',
      verdict: seismic == null
          ? CheckVerdict.notComputed
          : (seismic.tieApplies
              ? CheckVerdict.pass
              : CheckVerdict.notApplicable),
      source: const SourceRef.code('6-8-3-3-2-ج', page: '6-91'),
      // A state as well: the 1 % line turns the ties ON, so a value over its
      // limit is the clause being met, not broken. As a comparison it read
      // backwards; the sentence carries the two numbers.
      qualitative: true,
      noteEn: seismicTieCheck,
      noteAr: tr(
          'ties are required when the distributed vertical steel is over 1 % of the section'),
      fillInEn: seismic == null ? 'enter t, L and rho' : '',
      fillInAr: seismic == null ? tr('enter t, L and rho') : '',
    ),
    Check(
      id: 'total_vertical_floor_6_5',
      elementId: 'walls',
      nameKey: '0.40 % floor, 6-5-2-2-1 alone',
      verdict: totalVerticalMinMm2 == null || asDetailedMm2 == null
          ? CheckVerdict.notComputed
          : (asDetailedMm2 + (endSteelOutMm2 ?? 0) + 1e-9 >= totalVerticalMinMm2
              ? CheckVerdict.pass
              : (endSteelOutMm2 == null
                  ? CheckVerdict.review
                  : CheckVerdict.fail)),
      source: const SourceRef.code('6-5-2-2-1', page: '6-61'),
      value: asDetailedMm2 == null ? null : asDetailedMm2 + (endSteelOutMm2 ?? 0),
      limit: totalVerticalMinMm2,
      provided: asDetailedMm2 == null ? null : asDetailedMm2 + (endSteelOutMm2 ?? 0),
      requirement: totalVerticalMinMm2,
      unit: 'mm2',
      noteEn: noLoad
          ? 'no load on this wall, so nothing is designed: Pu and M are both '
                'zero and the 0.40 % floor is not reached'
          : asDetailedMm2 == null
          ? 'no vertical steel is held'
          : '${_n(asDetailedMm2 + (endSteelOutMm2 ?? 0))} mm2 of vertical steel - '
              'the bars both faces plus the ends - against '
              '${_n(totalVerticalMinMm2 ?? 0)} mm2, 0.40 % of the section '
              '(6-5-2-2-1, p.6-61)',
      noteAr: tr(
          'total vertical = distributed + the ends, against 0.40 % of the section'),
      fillInEn: endSteelOutMm2 == null && asProvided != null
          ? 'enter the concentrated bars at the ends'
          : (asProvided == null ? 'enter rho %' : ''),
      fillInAr: endSteelOutMm2 == null && asProvided != null
          ? tr('enter the concentrated bars at the ends')
          : (asProvided == null ? tr('enter rho %') : ''),
    ),
    // Where Q_u came from. The number is one - the analysis's share of the
    // storey shear, or the engineer's override of it - and a card that printed
    // a computed number over a typed one would be telling the reader that his
    // own number was not used, which is the quiet way a design stops being his.
    Check(
      id: 'q_u',
      elementId: 'walls',
      nameKey: 'Q_u, the wall\'s share of the storey shear',
      verdict: w.qU == null ? CheckVerdict.notComputed : CheckVerdict.pass,
      source: const SourceRef.code('8-7-3-2-3', page: '138'),
      value: w.qU,
      unit: 'kN',
      noteEn: qUNoteEn,
      noteAr: qUNoteAr,
      fillInEn: w.qU == null ? 'enter Q_u from the analysis' : '',
      fillInAr: w.qU == null ? tr('enter Q_u from the analysis') : '',
    ),
    // 6-8-3-5 / Eq 6-65, printed p.6-92. A state and a number: with no Q_u the
    // wall is not designed for shear and the row says so, because a screen that
    // omits the clause reads as a wall that passed it.
    Check(
      id: 'shear_65',
      elementId: 'walls',
      nameKey: 'Shear, 6-8-3-5',
      verdict: w.qU == null
          ? CheckVerdict.notComputed
          : (shearDemandMpa == null || shearCapacityMpa == null
              ? CheckVerdict.review
              : (shearDemandMpa! <= shearCapacityMpa!
                  ? CheckVerdict.pass
                  : CheckVerdict.fail)),
      source: const SourceRef.code('6-8-3-5', page: '6-92'),
      // A state, not a number with a limit. It was a value and a limit whose
      // direction flag was the wrong way round, so a screen reading the flag
      // coloured a wall green for being over its capacity. The numbers live in
      // the sentence, where nothing compares them by a flag.
      qualitative: true,
      noteEn: w.qU == null
          ? 'no shear entered: the wall is not designed for shear (Eq 6-65)'
          : 'the demand of Eq 6-65 is '
              '${shearDemandMpa == null ? 'not computed' : '${shearDemandMpa!.toStringAsFixed(2)} N/mm2'} '
              'against a capacity of '
              '${shearCapacityMpa == null ? 'not computed' : '${shearCapacityMpa!.toStringAsFixed(2)} N/mm2'}',
      noteAr: tr(w.qU == null
          ? 'no shear entered: the wall is not designed for shear (Eq 6-65)'
          : 'the demand of Eq 6-65 against the capacity it prints'),
      fillInEn: w.qU == null ? 'enter Q_u from the analysis' : '',
      fillInAr: w.qU == null ? tr('enter Q_u from the analysis') : '',
    ),
    Check(
      id: 'seismic_concentrated',
      elementId: 'walls',
      nameKey: 'Concentrated vertical steel at the ends and corners',
      // 6-8-3-3-3 printed p.6-91: at each end of the wall the concentrated
      // vertical steel is not below 0.2 per cent of the gross section inside the
      // critical region and 0.1 per cent outside it, and the bar is not below
      // 12 mm. The end bars run the full height, so the end that crosses the
      // critical region governs: 0.2 per cent of Ac at each end, and both ends
      // together are the 0.40 per cent the seismic total floor measures.
      // The bar the ends are detailed with: the entered one, or the 12 mm the
      // clause sizes them at for a seismic wall. The row read only the entered
      // bar, so a wall the schedule cut in 12 mm bars read as not computed.
      verdict: w.seismicWall != true
          ? CheckVerdict.notApplicable
          : (ac == null || endSteelOutMm2 == null || endBarDiaOut == null
              ? CheckVerdict.notComputed
              : ((endSteelOutMm2 / 2 + 1e-9 >= 0.002 * ac &&
                      endBarDiaOut! >= 12)
                  ? CheckVerdict.pass
                  : CheckVerdict.fail)),
      source: const SourceRef.code('6-8-3-3-3 (ب) ⁦and⁩ (ج)', page: '6-91'),
      value: endSteelOutMm2 == null ? null : endSteelOutMm2 / 2,
      limit: ac == null ? null : 0.002 * ac,
      unit: 'mm2',
      noteEn: 'concentrated steel at one end '
          '${endSteelOutMm2 == null ? 'not held' : '${_n(endSteelOutMm2 / 2)} mm2'} against '
          '${ac == null ? 'no section' : '${_n(0.002 * ac)} mm2, 0.2 per cent of Ac inside the critical region'} '
          '(${ac == null ? '' : '${_n(0.001 * ac)} mm2 outside it'}); bar '
          '${endBarDiaOut == null ? 'not held' : '${_n(endBarDiaOut)} mm'} against 12 mm',
      noteAr:
          tr('the concentrated steel at each end against 0.2 per cent inside '
              'the critical region and 0.1 per cent outside it, bar 12 mm'),
      fillInEn: endSteelOutMm2 == null ? 'enter t and L' : '',
      fillInAr: endSteelOutMm2 == null ? tr('enter t and L') : '',
    ),
    // 6-8-3-3-3 (أ), printed p.6-91: the concentrated steel goes at every end,
    // corner and intersection - and the pages this engine holds state the
    // amount for an end (0.2 per cent of Ac inside the critical region) and
    // nothing at all for an intersection. So the row names the joint and says
    // the amount is not read, rather than letting the end rule stand in for a
    // rule nobody has seen, or counting the intersection as a plain end.
    //
    // The end rule keeps running beside it: a minimum the paper states is not
    // withdrawn because a second condition is unread. The wall's verdict is
    // REVIEW, not PASS, and the row says why.
    Check(
      id: 'seismic_intersections',
      elementId: 'walls',
      nameKey: 'Concentrated steel at the wall intersections',
      verdict: w.intersectionJoints.isEmpty && w.spanJoints.isEmpty
          ? CheckVerdict.notApplicable
          : CheckVerdict.review,
      source: const SourceRef.code('6-8-3-3-3 (أ)', page: '6-91'),
      qualitative: true,
      noteEn: w.intersectionJoints.isEmpty && w.spanJoints.isEmpty
          ? 'no end of this wall meets another wall in a tee, a junction or a '
              'crossing, and no other wall meets this one along its length, so '
              'there is no intersection to detail'
          : 'this wall meets another wall: '
              '${<String>[
                for (final WallEndJoint j in w.intersectionJoints)
                  '${j.kind} with '
                      '${j.otherIds.isEmpty ? 'a wall not named' : j.otherIds.join(' and ')} at its end',
                for (final WallEndJoint j in w.spanJoints)
                  '${j.kind} with '
                      '${j.otherIds.isEmpty ? 'a wall not named' : j.otherIds.join(' and ')}'
                      '${j.alongM == null ? ' along its length' : ' at ${j.alongM!.toStringAsFixed(2)} m along its length'}'
                      '${j.endingAcMm2 == null ? '' : ', where the wall that ends carries the steel of 6-8-3-3-3 (ج) at that end: ${_n(0.002 * j.endingAcMm2!)} mm2 inside the critical region (0.2 per cent of its section) and ${_n(0.001 * j.endingAcMm2!)} mm2 outside it (0.1 per cent), tied by 6-8-3-3-3 (د)'}'
              ].join('; ')}. '
              '${_intersectionSteelSentence(w)}',
      noteAr: w.intersectionJoints.isEmpty && w.spanJoints.isEmpty
          ? tr('no end of this wall meets another wall, so there is no '
              'intersection to detail')
          : trf(
              'this wall meets another wall: {0}. {1}',
              <String>[
                <String>[
                  for (final WallEndJoint j in w.intersectionJoints)
                    '${j.kind}${j.otherIds.isEmpty ? '' : ' (${j.otherIds.join(', ')})'}',
                  for (final WallEndJoint j in w.spanJoints)
                    '${j.kind}${j.otherIds.isEmpty ? '' : ' (${j.otherIds.join(', ')})'}'
                        '${j.alongM == null ? '' : ' at ${j.alongM!.toStringAsFixed(2)} m'}'
                    '${j.endingAcMm2 == null ? '' : '، ' + trf('and the wall that ends there carries the steel of 6-8-3-3-3 (c): {0} mm2 inside the critical region (0.2 per cent of its section) and {1} mm2 outside it (0.1 per cent), tied by 6-8-3-3-3 (d)', <String>[_n(0.002 * j.endingAcMm2!), _n(0.001 * j.endingAcMm2!)])}',
                  ].join('; '),
                  _intersectionSteelSentenceAr(w),
                ],
            ),
    ),
    // 6-8-3-6, printed p.6-93: a condition, not a number. The verdict carries
    // the state, and `qualitative` keeps a screen from drawing it as a value.
    Check(
      id: 'non_seismic_element',
      elementId: 'walls',
      nameKey: 'Elements outside the seismic-resisting system',
      verdict: switch (nonSeismic.state) {
        ClauseState.notApplicable => CheckVerdict.notApplicable,
        ClauseState.undetermined => CheckVerdict.notComputed,
        ClauseState.met => CheckVerdict.pass,
        ClauseState.notMet => CheckVerdict.review,
      },
      source: const SourceRef.code('6-8-3-6', page: '6-93'),
      noteEn: nonSeismicEn,
      noteAr: nonSeismicAr,
      qualitative: true,
      fillInEn: nonSeismic.state == ClauseState.undetermined
          ? 'say whether the wall is part of the seismic-resisting system'
          : '',
      fillInAr: nonSeismic.state == ClauseState.undetermined
          ? tr('say whether the wall is part of the seismic-resisting system')
          : '',
    ),
    // 6-8-3-7, printed p.6-93 and p.6-94: the ratio decides the route, and the
    // two printed numbers of the diagonal route are checked where entered.
    Check(
      id: 'coupling_beams',
      elementId: 'walls',
      // A tie beam between two walls is not this wall: the row prints, and it
      // does not decide the wall's state.
      otherElement: true,
      nameKey: 'Tie beams between coupled shear walls',
      verdict: switch (coupling.route) {
        CouplingRoute.undetermined => CheckVerdict.notComputed,
        // The route is decided and the beam is 6-8-2-3-1's; this engine does not
        // design tie beams, and the row says so instead of calling it a pass.
        CouplingRoute.beams => CheckVerdict.notChecked,
        CouplingRoute.either => CheckVerdict.review,
        CouplingRoute.diagonal =>
          coupling.barsOk == null || coupling.qOk == null
              ? CheckVerdict.notComputed
              : (coupling.barsOk! && coupling.qOk!
                  ? CheckVerdict.pass
                  : CheckVerdict.fail),
      },
      source: const SourceRef.code('6-8-3-7', page: '6-93 و 6-94'),
      value: coupling.qU,
      limit: coupling.qCap,
      unit: 'N/mm2',
      atMost: true,
      noteEn: 'cl 6-8-3-7: $couplingBranchEn; $couplingDetailEn',
      noteAr: '6-8-3-7: $couplingBranchAr · $couplingDetailAr',
      fillInEn: coupling.missing.isEmpty
          ? ''
          : 'enter ${coupling.missing.join(', ')}',
      fillInAr: coupling.missing.isEmpty
          ? ''
          : 'ادخل ${coupling.missing.join(' · ')}',
    ),
  ];

  return WallDesign(
    input: w,
    coverMm: c.cover,
    r: r,
    k2: k2,
    he: he,
    lambda: lambda,
    shortLimit: shortLimit,
    kind: kind,
    lambdaLimit: lambdaLimit,
    slendernessCheck: slendernessCheck,
    delta: delta,
    madd: madd,
    mi: mi,
    emin: emin,
    md: md,
    ac: ac,
    areq: areq,
    asMinTotalMm2: asMinTotalMm2,
    asMax: asMax,
    capacityKn: capacityKn,
    utilisation: utilisation,
    capacityCheck: capacityCheck,
    dPrime: dPrime,
    z: zArm,
    asProvided: asProvided,
    asPerFace: asPerFace,
    pb: pb,
    mcb: mcb,
    p0: p0,
    mCap: mCap,
    momentCheck: momentCheck,
    steelMaxCheck: steelMaxCheck,
    barDiaMm: barDiaMm,
    barSpacingMm: barSpacingMm,
    asProvidedPerFaceMm2: asProvidedPerFace,
    steelSpacingCheck: steelSpacingCheck,
    horizontalBarDiaMm: horizontalBarDiaMm,
    horizontalBarSpacingMm: horizontalBarSpacingMm,
    shear65Check: shear65Check,
    shearDemandMpa: shearDemandMpa,
    shearCapacityMpa: shearCapacityMpa,
    tieDiaMm: tieBarMm,
    tieSpacingMm: tieSpacingMm2,
    endBarDiaMm: endBarDiaOut,
    endBarCountPerEnd: endBarCountOut,
    horizontalProvidedPerFaceMm2: horizontalProvidedPerFace,
    horizontalSpacingCheck: horizontalSpacingCheck,
    seismic: seismic,
    seismicVerticalCheck: seismicVerticalCheck,
    seismicVerticalBarCheck: seismicVerticalBarCheck,
    seismicHorizontalCheck: seismicHorizontalCheck,
    seismicHorizontalBarCheck: seismicHorizontalBarCheck,
    seismicTieCheck: seismicTieCheck,
    seismicTotalVerticalCheck: seismicTotalVerticalCheck,
    seismicConcentratedCheck: seismicConcentratedCheck,
    checks: checks,
  );
}

/// Every wall in a project, in order, the way the sheet lists them.
/// Design every wall, or none.
///
/// A null config is the project's answer when it has not entered its grades: a
/// wall designed on the app's own 30/400 is a wall for another building, so the
/// call returns no rows and the caller says which input is missing.
/// Every wall designed, or the reason none was.
///
/// It used to return an empty list when the config was null, with the intent
/// written in a comment and no caller to read it: the first caller that wrote
/// `designWalls(...)[0]` would have repeated the slab schedule's crash. The
/// answer is an [Outcome], so a caller that has not handled the refusal does not
/// compile.
Outcome<List<WallDesign>> designWalls(
  List<WallInput> walls,
  WallConfig? config,
) {
  if (config == null) {
    // A wall is designed on the project's grades and its code's coefficients,
    // and none of them has a default here: a wall designed on the engine's own
    // numbers is a wall for another building.
    return Refused<List<WallDesign>>(
      code: RefusalCode.missingInputs,
      numbers: {RefusalKeys.requested: walls.length.toDouble()},
      // What is missing, in words, not the names of the fields it lives in:
      // this sentence reaches the engineer through `trf` in
      // `walls_for_model.dart`, and a list of the config's own field names is
      // the code talking to itself. That caller names the missing numbers one
      // by one, and returns before it gets here, so this branch answers a
      // caller that did not - not the engineer, who has already been told
      // which numbers he is waiting for.
      detail: tr('the wall inputs are not complete'),
    );
  }
  return Settled([for (final w in walls) designWall(w, config)]);
}
