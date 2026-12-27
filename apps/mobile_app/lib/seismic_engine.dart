// Seismic actions - ECP 201 (2012), chapter 8, from the zone to the base shear,
// then the P-Delta stability coefficient, the foundation's response factor, the
// two global stability checks and the per-element actions.
//
// 203 has no seismic load chapter: clause 6-8-1 p.6-78 sends the loads to 201
// and keeps the detailing for itself. So every number here is 201 chapter 8,
// and the one thing taken from 203 is the load combination (3-2-1-1 branch b,
// p.3-2 to 3-4) and the 0.85 discount on R for a frame detailed below the
// limited-ductility rules (6-8-2-1 p.6-81).
//
// The module returns nothing when a gate fails. A missing input is not zero and
// not a default: it is named, and the run stops where the number would have
// been invented. The gates are the ones the chapter states, in the order of
// their effect, and the worst of them is a building that is not permitted.
//
// Pure Dart: no Flutter import, so it runs and is tested on its own.

import 'dart:math' as math;

import 'l10n.dart';

import 'seismic_zones.dart';
import 'seismic_detailing.dart';
import 'frame3_for_model.dart';

/// Table (8-3) p.123: the soil class. The type (1) and type (2) rows of the
/// same class are different numbers - class C has T_C 0.25 in type (1) and 0.6
/// in type (2) - so the type is a key, not a detail.
enum SoilClass { a, b, c, d, e }

/// Clause 8-4-2-1-3 p.120: type (1) for the whole country, type (2) for the
/// Mediterranean coast within 40 km. The print says "both" for the coast and
/// the figure's title gives type (2) to the coast alone; a coastal site is run
/// on both and the worse one is reported.
enum SpectralType { type1, type2 }

/// Table (8-9) p.149. It sets the importance factor and, from table (8-10)
/// p.154, the drift multiplier - one answer, two numbers.
enum ImportanceGroup { i, ii, iii, iv }

/// The building's use. It sets psi_EI for the seismic mass (table 8-7 p.134)
/// and alpha for the combination (203 p.3-3). The two lists split the same way,
/// so one answer feeds both - and neither has a default: alpha 0.25 on a
/// hospital halves the live load in the seismic combination.
enum BuildingUse { residential, general, longTerm }

/// Table (8-8) p.155, one value per row of the table. Only the moment frames
/// row has two levels, and only that row asks the ductility question.
enum StructuralSystem {
  bearingWallsRcShearWalls(4.5),
  bearingWallsReinforcedMasonry(3.5),
  bearingWallsUnreinforcedMasonry(2.0),
  simpleFramesRcShearFrames(5.0),
  simpleFramesReinforcedMasonryWalls(4.5),
  simpleFramesBracedFrames(4.5),
  momentFrames(null),
  dualSystemRigidityShare(6.0),
  dualSystemWallsAloneOrFramesQuarter(5.0),
  latticeTowers(3.0),
  minaretsChimneysSilos(3.5);

  const StructuralSystem(this.r);

  /// The row's name in the page's language.
  ///
  /// It is a getter rather than a constructor argument because an enum's
  /// arguments are const and `tr` is not: the name of the row was the last
  /// Arabic left in this engine, and it is a dictionary entry now.
  String get label => switch (this) {
    StructuralSystem.bearingWallsRcShearWalls =>
      tr('load-bearing walls - reinforced concrete shear walls'),
    StructuralSystem.bearingWallsReinforcedMasonry =>
      tr('load-bearing walls - reinforced masonry'),
    StructuralSystem.bearingWallsUnreinforcedMasonry =>
      tr('load-bearing walls - unreinforced masonry'),
    StructuralSystem.simpleFramesRcShearFrames =>
      tr('simple frames - reinforced concrete shear frames'),
    StructuralSystem.simpleFramesReinforcedMasonryWalls =>
      tr('simple frames - reinforced masonry walls'),
    StructuralSystem.simpleFramesBracedFrames =>
      tr('simple frames - braced frames'),
    StructuralSystem.momentFrames => tr('space frames resisting moments'),
    StructuralSystem.dualSystemRigidityShare =>
      tr('composite system - case 1 (stiffness shared)'),
    StructuralSystem.dualSystemWallsAloneOrFramesQuarter =>
      tr('composite system - cases 2 and 3'),
    StructuralSystem.latticeTowers => tr('lattice towers'),
    StructuralSystem.minaretsChimneysSilos =>
      tr('minarets, chimneys and silos'),
  };

  /// R from table (8-8) p.155, or null where the row has two levels and the
  /// ductility decides between them.
  final double? r;

  bool get hasDuctilityLevels => this == StructuralSystem.momentFrames;
}

/// The three states of a frame's detailing. 201's table (8-8) prints two
/// (adequate 7.0, limited 5.0); 203 6-8-2-1 p.6-81 adds the third, a frame
/// that meets neither set of rules, at 0.85 of the limited value.
enum DuctilityLevel { adequate, limited, belowLimited }

/// Where the fundamental period came from. A code formula (annex 8-b) carries
/// no modal mass; a period out of an analysis is only admissible with the
/// participating mass of clause 8-4-2-6 p.126.
enum PeriodSource { codeFormula, analysis }

/// Table (8-4) p.123: the spectrum's damping correction. It enters the elastic
/// spectrum only - the design spectrum divides by R and carries no eta.
///
/// The run in this file never calls the elastic or the vertical spectrum, so
/// this correction has no path into any number here. [SeismicInput] carried a
/// `material` field for it until this build; a field that changes nothing is a
/// field the next screen will offer and a reader will trust, so it was removed
/// rather than wired to nothing. The enum stays for the elastic spectrum when
/// it is built.
enum StructuralMaterial {
  steelWelded(1.20, 1.00),
  steelBolted(1.05, 0.75),
  reinforcedConcrete(1.00, 0.70),
  prestressedConcrete(1.05, 0.75),
  reinforcedMasonryWalls(0.95, 0.65);

  const StructuralMaterial(this.eta, this.etaV);
  final double eta;
  final double etaV;
}

/// Table (8-3) p.123, one row.
class SoilFactors {
  const SoilFactors(this.s, this.tb, this.tc, this.td);
  final double s;
  final double tb;
  final double tc;
  final double td;

  @override
  String toString() => 'S = $s · T_B = $tb · T_C = $tc · T_D = $td';
}

/// One storey: its height, its permanent and live loads, and the elastic drift
/// the analysis gave it. The drift is nullable because the module does not run
/// an analysis: without it theta is not computed, and a run without theta is
/// not a seismic design (8-8-2-2 p.150-151).
/// 8-8-3-2 p.153 item 1: the three drift limits, each attached to the kind of
/// non-structural element the building has.
///
/// 0.0050 h for brittle elements that are adjacent (unreinforced masonry, a
/// brittle facade close to the frame); 0.0075 h for ductile ones; 0.010 h for
/// elements fixed so they cannot interact with the frame at all. The same
/// clause's drift is d_r nu, and nu is table (8-10)'s importance-group number.
enum DriftElementKind {
  brittleAdjacent(0.0050),
  ductile(0.0075),
  fixed(0.010);

  const DriftElementKind(this.ratio);

  /// The limit as a fraction of the storey height, as printed.
  final double ratio;
}

class SeismicStorey {
  const SeismicStorey({
    required this.heightM,
    required this.deadKN,
    required this.liveKN,
    this.elasticDriftM,
  });

  final double heightM;
  final double deadKN;
  final double liveKN;

  /// d_e at this storey from the design spectrum analysis, clause 8-7-4
  /// p.146. The design displacement is 0.7 R d_e - eq (8-25).
  final double? elasticDriftM;
}

/// Everything the module reads. Every field the user must answer is nullable:
/// a null is a question the screen still has to ask, and the run stops on it
/// with the clause that asked it. Nothing here defaults to zero or false.
class SeismicInput {
  const SeismicInput({
    this.place,
    this.agG,
    this.spectralType,
    this.nearMediterraneanCoast = false,
    this.southOfSafagaWithin40Km = false,
    this.soil,
    this.importance,
    this.use,
    this.system,
    this.ductility,
    this.flatSlabInSystem = false,
    this.storeys = const [],
    this.planLengthM,
    this.planWidthM,
    this.regularInPlan,
    this.regularInElevation,
    this.periodSource = PeriodSource.codeFormula,
    this.analysisPeriodS,
    this.participatingMassRatio,
    this.baseIsolated = false,
    this.frictionCoefficient,
    this.requiredOverturningFactor,
    this.requiredSlidingFactor,
    this.separateModels = false,
    this.driftElements,
    this.soilLayers,
    this.storeyPlans,
  });

  /// A place the table (8-2-b) p.119 names. Null with [agG] null is a stop.
  final String? place;

  /// a_g in g, when the place is not in the table and the user read the map
  /// (figure 8-1 p.118). The table's value wins when [place] is found.
  final double? agG;

  final SpectralType? spectralType;
  final bool nearMediterraneanCoast;
  final bool southOfSafagaWithin40Km;
  final SoilClass? soil;
  final ImportanceGroup? importance;
  final BuildingUse? use;
  final StructuralSystem? system;
  final DuctilityLevel? ductility;

  /// A flat slab inside a frame of adequate ductility is refused by 6-8-2-3
  /// p.6-86: "not permitted", not "less preferred".
  final bool flatSlabInSystem;

  final List<SeismicStorey> storeys;

  /// L in the direction of the analysis, for the accidental eccentricity
  /// e_ai = 0.05 L (eq 8-15 p.135).
  final double? planLengthM;

  /// B in the direction of the force, the lever arm of the resisting moment in
  /// the overturning check.
  final double? planWidthM;

  /// Clause 8-6-3-2 and 8-6-3-3 pp.129-131. Unknown is not "regular": the
  /// simplified method is forbidden on an irregular building (8-7-3-2-1 p.136).
  final bool? regularInPlan;
  final bool? regularInElevation;

  final PeriodSource periodSource;
  final double? analysisPeriodS;

  /// Clause 8-4-2-6 p.126: the period used in the design spectrum must carry
  /// more than 90% of the mass. Required when the period comes from an
  /// analysis, because that is the only case where the number can be checked.
  final double? participatingMassRatio;

  /// Clause 8-4-2-5 item 3 p.126: the design spectrum is not sufficient for a
  /// base-isolated or damped structure.
  final bool baseIsolated;

  /// Sliding: the friction coefficient between the base and the soil. The code
  /// asks for the check (8-8-2-4 p.151) and does not print a value.
  final double? frictionCoefficient;

  /// The acceptance factors. The code requires equilibrium under the 8-5
  /// combinations and prints no factor in the pages read, so a factor is the
  /// user's, and a check without one is not a pass.
  final double? requiredOverturningFactor;
  final double? requiredSlidingFactor;

  /// Clause 8-7-3-2-4 item 4 p.139: 1.2 instead of 0.6 in the torsional
  /// amplification when the two directions are modelled separately.
  final bool separateModels;

  /// The plan of each storey, when the model has one. 8-6-3-2's criteria are
  /// computed from it; with no plan the criteria are not judged, and the
  /// engineer's yes/no answer to «regular in plan» is what the method choice
  /// rests on, as before.
  final List<StoreyPlanGeometry>? storeyPlans;

  /// The soil profile, for eq (8-1) p.116. Null where the engineer has not
  /// entered one: the soil class is the answer V_S,30 gives, and a profile the
  /// app was never given is not a profile it may invent.
  final List<SoilLayer>? soilLayers;

  /// Clause 8-8-3-2 p.153 item 1: which of the clause's three drift limits
  /// applies is decided by the non-structural elements, and the clause prints
  /// all three. Null is a question the engineer has not answered, not the
  /// middle limit: the strictest of the three governs a building with
  /// unreinforced masonry, and a default here would let that building through
  /// on a limit it does not qualify for.
  final DriftElementKind? driftElements;
}

/// A gate: a limit the chapter states, the clause and page that state it, and
/// what the screen says. A gate stops the run; it is not a warning.
class SeismicGate {
  const SeismicGate({
    required this.clause,
    required this.page,
    required this.printed,
    required this.message,
    this.codeRefusal = true,
    this.book = '201',
  });

  /// The clause as the print numbers it.
  final String clause;
  final String page;

  /// Which code the clause is in: '201' the loads code, '203' the concrete
  /// code. A gate that cites 203's 6-8-2-3 must not read as a chapter-8 clause
  /// of 201, and 203 prints its chapter-6 numbers with the groups reversed, so
  /// the number alone cannot say which book it is.
  final String book;

  /// The clause and the page as one line, and nothing at all when there is no
  /// clause to point at. A gate may refuse without a number - an unread citation
  /// is worse than none - and a bare ' · ' is not a source.
  String get source {
    final parts = clause.split(' ');
    final hasCode = parts.length > 1 && int.tryParse(parts.first) != null;
    final code = hasCode ? 'ECP ${parts.first}' : 'ECP $book';
    final number = hasCode ? parts.sublist(1).join(' ') : clause;
    return [
      if (code.isNotEmpty) code,
      if (number.isNotEmpty) 'cl. $number',
      if (page.isNotEmpty) page,
    ].join(' · ');
  }

  /// What the clause says, in one line.
  final String printed;

  /// What the screen says, with the numbers of this run.
  final String message;

  /// True when the code forbids the building or the method; false when this
  /// module has not implemented what the code requires instead.
  final bool codeRefusal;

  @override
  String toString() => '[$clause $page] $message';
}

/// One step of the trace, so a report can show how a number was made.
class SeismicStep {
  const SeismicStep(
    this.key,
    this.text, {
    this.clause,
    this.page,
    this.computed = true,
  });

  final String key;
  final String text;
  final String? clause;
  final String? page;
  final bool computed;

  @override
  String toString() => text;
}

enum SeismicStatus { computed, incomplete, refused, failed }

/// The four bands of clause 8-8-2-2 items 2 to 5 pp.150-151.
enum ThetaBand {
  /// theta <= 0.10 - second-order effects are neglected.
  neglected,

  /// 0.10 <= theta <= 0.20 - the seismic forces are multiplied by 1/(1-theta).
  amplify,

  /// 0.20 < theta <= 0.30 - a P-Delta analysis is required.
  pDeltaAnalysis,

  /// theta > 0.30 - not permitted.
  notPermitted,
}

/// One storey's share of the base shear, with its torsional moment and its
/// stability coefficient.
class SeismicStoreyForce {
  const SeismicStoreyForce({
    required this.level,
    required this.heightM,
    required this.zM,
    required this.weightKN,
    required this.forceKN,
    required this.shearKN,
    required this.overturningKNm,
    required this.eccentricityM,
    required this.torsionKNm,
    this.theta,
  });

  /// 1 for the first storey above the foundation.
  final int level;
  final double heightM;

  /// Height above the foundation level, z_i in eq (8-18) p.138.
  final double zM;
  final double weightKN;
  final double forceKN;

  /// The shear at this storey: the sum of the forces at and above it.
  final double shearKN;

  /// The overturning moment at the base from this storey's force.
  final double overturningKNm;

  /// e_ai = 0.05 L (eq 8-15 p.135), or null when L was not entered. Null, not
  /// zero: an eccentricity of zero is a symmetric building, and a building
  /// whose plan dimension nobody entered is not symmetric - it is unasked.
  final double? eccentricityM;

  /// M_ti = e_ai F_i (eq 8-19 p.138), null with [eccentricityM].
  final double? torsionKNm;

  /// The stability coefficient of this storey, or null when the drift was not
  /// entered.
  final double? theta;
}

/// The two global checks of clause 8-8-2-4 p.151, under the 8-5 combinations.
class StabilityCheck {
  const StabilityCheck({
    required this.overturningKNm,
    required this.resistingKNm,
    required this.overturningFactor,
    required this.requiredOverturning,
    required this.slidingKN,
    required this.frictionKN,
    required this.slidingFactor,
    required this.requiredSliding,
  });

  final double overturningKNm;

  /// N B/2 with N = 0.90 D, the stability combination (203 eq 3-9 p.3-4).
  final double resistingKNm;
  final double overturningFactor;
  final double? requiredOverturning;
  final double slidingKN;

  /// mu N, with N = 0.90 D.
  final double frictionKN;
  final double slidingFactor;
  final double? requiredSliding;

  bool? get overturningPass => requiredOverturning == null
      ? null
      : overturningFactor >= requiredOverturning!;

  bool? get slidingPass =>
      requiredSliding == null ? null : slidingFactor >= requiredSliding!;
}

/// The numbers a completed run produces. Every one of them is a double the
/// caller can use; the text for the screen is in [SeismicReport.steps].
class SeismicValues {
  const SeismicValues({
    required this.zone,
    required this.agG,
    required this.agFloored,
    required this.type,
    required this.altTypeSdG,
    required this.soil,
    required this.factors,
    required this.gammaI,
    required this.nu,
    required this.r,
    required this.ct,
    required this.periodS,
    required this.periodIsCodeFormula,
    required this.sdG,
    required this.spectrumBranch,
    required this.floorApplied,
    required this.lambda,
    required this.weightKN,
    required this.baseShearKN,
    required this.forces,
    required this.thetaMax,
    required this.thetaLevel,
    required this.thetaBand,
    required this.amplification,
    required this.designBaseShearKN,
    required this.designForces,
    required this.foundationR,
    required this.pileR,
    required this.stability,
    required this.topDesignDriftM,
    required this.driftLimitM,
  });

  final String zone;

  /// a_g in g, after the Red Sea floor when it applies.
  final double agG;
  final bool agFloored;
  final SpectralType type;

  /// The other type's S_d at T1 when the site is on the Mediterranean coast,
  /// where the print asks for both. Null inland.
  final double? altTypeSdG;
  final SoilClass soil;
  final SoilFactors factors;
  final double gammaI;
  final double nu;
  final double r;
  final double ct;
  final double periodS;
  final bool periodIsCodeFormula;
  final double sdG;
  final String spectrumBranch;
  final bool floorApplied;
  final double lambda;
  final double weightKN;
  final double baseShearKN;
  final List<SeismicStoreyForce> forces;

  /// The governing stability coefficient, 8-8-2-2 p.150. It is on the result
  /// beside its band and its factor, because a design multiplied by 1.25 has
  /// to say so.
  final double thetaMax;

  /// The storey theta belongs to, 1 for the first above the foundation. The
  /// worst storey is the one the user has to do something about, and it is not
  /// always the roof.
  final int thetaLevel;
  final ThetaBand thetaBand;

  /// 1/(1-theta) in the amplify band, 1.0 when the effects are neglected, and
  /// null where the code stops the design.
  final double? amplification;

  /// The base shear after the P-Delta amplification, which is what the design
  /// uses. Equal to [baseShearKN] when the effects are neglected.
  final double designBaseShearKN;
  final List<SeismicStoreyForce> designForces;
  final double foundationR;
  final double pileR;
  final StabilityCheck? stability;
  final double? topDesignDriftM;
  final double? driftLimitM;
}

/// What one run returns: the status, the gates that stopped it, the trace, the
/// declared assumptions, and the numbers when there are any.
class SeismicReport {
  const SeismicReport({
    required this.status,
    required this.gates,
    required this.steps,
    required this.notes,
    this.checks = const [],
    this.values,
  });

  final SeismicStatus status;
  final List<SeismicGate> gates;
  final List<SeismicStep> steps;
  final List<String> notes;

  /// The checks whose limit the code states: drift, overturning, sliding. A
  /// failed check is why [status] is [SeismicStatus.failed].
  final List<SeismicCheck> checks;
  final SeismicValues? values;

  bool get refused => status != SeismicStatus.computed;
}

/// One point of the design spectrum.
class SdPoint {
  const SdPoint(this.sd, this.branch, this.beforeFloor, this.floorApplied);
  final double sd;
  final String branch;

  /// The equation's own value, before the 0.20 a_g gamma_I floor.
  final double beforeFloor;
  final bool floorApplied;
}

/// The chapter's numbers and the path from the zone to the base shear.
/// 8-7-3-5-2 p.145 item 1: the six cases in which the vertical component of the
/// earthquake is applied at all. Five are properties of the element and one is
/// the size of the vertical acceleration itself.
enum VerticalCase {
  /// a_vg, the vertical design ground acceleration, above 0.25g.
  acceleration,

  /// Horizontal and near-horizontal elements with spans of 20.0 m or more.
  longSpan,

  /// Horizontal and near-horizontal cantilevers over 5.0 m, as printed on
  /// 8-7-3-5-2 p.145 («الكوابيل ... التي تزيد على ٥٫٠ متر»).
  cantilever,

  /// Prestressed horizontal and near-horizontal beams.
  prestressed,

  /// Beams carrying columns, for existing buildings.
  beamCarryingColumn,

  /// Base-isolated structures.
  baseIsolated,
}

/// What 8-7-3-5-2 says about one building, and why.
///
/// `applies` is three-valued on purpose: true, false, and null where nothing
/// the page names has been stated. A case nobody entered is not a «no», and a
/// row that reads null as false has answered a question with silence.
class VerticalGate {
  const VerticalGate({
    required this.applies,
    required this.caseName,
    required this.reason,
    this.reviewNumber = false,
  });

  final bool? applies;
  final VerticalCase? caseName;
  final String reason;

  /// True where the case turns on a printed number the reader should check
  /// against his own copy before relying on it. No case sets it today: the
  /// cantilever's threshold was carried as 50.0 m as a suspected typographical
  /// error, and printed 145 reads 5.0 m, which is not one.
  final bool reviewNumber;
}

/// One layer of the soil profile, for eq (8-1).
///
/// [isRock] is the print's «طبقة صخرية ممتدة»: where the profile ends in an
/// extensive rock layer, only five metres of it enter V_S,30.
class SoilLayer {
  const SoilLayer({
    required this.thicknessM,
    required this.shearVelocityMps,
    this.isRock = false,
  });

  final double thicknessM;
  final double shearVelocityMps;
  final bool isRock;
}

/// One storey's plan, as the model draws it, for the regularity criteria of
/// 8-6-3-2 (printed 130).
///
/// The criteria I read on the page: a regular plan has projections of not more
/// than 5 % of the storey area, a diaphragm stiff enough not to change the
/// distribution of the loads, L_x/L_y of not more than 4.00, and an eccentricity
/// between the centre of mass and the centre of rigidity of not more than 15 %
/// of the dimension, in each direction.
///
/// Two of the four are geometry the model has: the overall dimensions and the
/// area outside the bounding rectangle. The other two are not: the centre of
/// rigidity needs the stiffness of every lateral element, and the diaphragm is a
/// declaration. A criterion nobody can compute is null here, and a null is not
/// a pass.
class StoreyPlanGeometry {
  const StoreyPlanGeometry({
    required this.lxM,
    required this.lyM,
    required this.storeyAreaM2,
    this.projectionAreaM2,
    this.eccentricityXM,
    this.eccentricityYM,
    this.diaphragmStiffEnough,
    this.storeyNumber,
  });

  final double lxM;
  final double lyM;
  final double storeyAreaM2;

  /// The area of the plan outside its bounding rectangle: the projections.
  final double? projectionAreaM2;

  /// The distance between the centre of mass and the centre of rigidity along
  /// each direction.
  final double? eccentricityXM;
  final double? eccentricityYM;

  final bool? diaphragmStiffEnough;
  final int? storeyNumber;
}

/// One criterion: what the print states, the number this plan gives, and
/// whether it is met. Null [value] means nobody could compute it, and a null is
/// never a pass.
class RegularityCriterion {
  const RegularityCriterion({
    required this.name,
    required this.clause,
    required this.page,
    required this.value,
    required this.limit,
    required this.atMost,
    required this.printed,
  });

  final String name;
  final String clause;
  final String page;
  final double? value;
  final double? limit;
  final bool atMost;

  /// The rule as the page states it, for the row to print beside the number.
  final String printed;

  bool? get pass {
    if (value == null || limit == null) return null;
    return atMost ? value! <= limit! : value! >= limit!;
  }
}

/// 8-6-3-2's four criteria for one storey's plan, as far as the model can
/// answer them.
List<RegularityCriterion> planRegularity(StoreyPlanGeometry plan) {
  final out = <RegularityCriterion>[];
  // L_x / L_y not more than 4.00, in either direction: the print gives one
  // ratio, so the longer side is taken over the shorter.
  final longSide = math.max(plan.lxM, plan.lyM);
  final shortSide = math.min(plan.lxM, plan.lyM);
  out.add(
    RegularityCriterion(
      name: 'L_x/L_y',
      clause: '8-6-3-2',
      page: 'p.130',
      value: shortSide <= 0 ? null : longSide / shortSide,
      limit: 4.00,
      atMost: true,
      printed: tr('L_x/L_y not more than 4.00'),
    ),
  );
  out.add(
    RegularityCriterion(
      name: tr('projections'),
      clause: '8-6-3-2',
      page: 'p.130',
      value: plan.projectionAreaM2 == null || plan.storeyAreaM2 <= 0
          ? null
          : plan.projectionAreaM2! / plan.storeyAreaM2,
      limit: 0.05,
      atMost: true,
      printed: tr('projections not more than 5% of the floor area'),
    ),
  );
  out.add(
    RegularityCriterion(
      name: tr('eccentricity e_o'),
      clause: '8-6-3-2',
      page: 'p.130',
      value: plan.eccentricityXM == null || plan.eccentricityYM == null
          ? null
          : math.max(
              plan.lxM <= 0 ? double.infinity : plan.eccentricityXM! / plan.lxM,
              plan.lyM <= 0 ? double.infinity : plan.eccentricityYM! / plan.lyM,
            ),
      limit: 0.15,
      atMost: true,
      printed: tr('e_o between the centre of mass and the centre of stiffness not more than 15% of the dimension'),
    ),
  );
  out.add(
    RegularityCriterion(
      name: tr('slab stiffness'),
      clause: '8-6-3-2',
      page: 'p.130',
      value: plan.diaphragmStiffEnough == null
          ? null
          : (plan.diaphragmStiffEnough! ? 1.0 : 0.0),
      limit: 1.0,
      atMost: false,
      printed: tr('a slab stiff enough not to affect the load distribution'),
    ),
  );
  return out;
}

/// The verdict over a set of criteria: irregular if any fails, unknown if any
/// cannot be computed, regular only when every one of them passed. A plan with
/// one unknown criterion is not a regular plan.
String regularityVerdict(List<RegularityCriterion> criteria) {
  if (criteria.isEmpty) return 'unknown';
  if (criteria.any((c) => c.pass == false)) return 'irregular';
  if (criteria.any((c) => c.pass == null)) return 'unknown';
  return 'regular';
}

/// Eq (8-1) p.116, read on the page: V_S,30 = H_s / Σ(h_i / V_i), with H_s the
/// total thickness of the layers and N_s their number.
///
/// The same page's rule for the end of the profile: where the sequence ends in
/// an extensive rock layer, **only five metres of that layer count**, so the
/// weak soil above it is not averaged away by a deep rock column. A layer of
/// zero or negative thickness, or of zero shear velocity, is not a layer: it
/// makes the sum infinite or the division undefined, and the answer is null
/// rather than a number that came out of a zero.
double? vs30(List<SoilLayer> layers) {
  if (layers.isEmpty) return null;
  var total = 0.0;
  var travel = 0.0;
  for (var i = 0; i < layers.length; i++) {
    final l = layers[i];
    if (l.shearVelocityMps <= 0 || l.thicknessM < 0) return null;
    var h = l.thicknessM;
    if (l.isRock && i == layers.length - 1) {
      h = math.min(h, 5.0);
    }
    if (h == 0) continue;
    total += h;
    travel += h / l.shearVelocityMps;
  }
  if (travel <= 0) return null;
  return total / travel;
}

class SeismicActions {
  const SeismicActions._();

  /// Table (8-3) p.123, type (1).
  static const Map<SoilClass, SoilFactors> kType1 = {
    SoilClass.a: SoilFactors(1.0, 0.05, 0.25, 1.2),
    SoilClass.b: SoilFactors(1.35, 0.05, 0.25, 1.2),
    SoilClass.c: SoilFactors(1.5, 0.10, 0.25, 1.2),
    SoilClass.d: SoilFactors(1.8, 0.10, 0.30, 1.2),
    SoilClass.e: SoilFactors(1.6, 0.05, 0.25, 1.2),
  };

  /// Table (8-3) p.123, type (2). Class C: S 1.15 against 1.5, T_C 0.6
  /// against 0.25 - the type is a key, not a parameter.
  static const Map<SoilClass, SoilFactors> kType2 = {
    SoilClass.a: SoilFactors(1.0, 0.15, 0.4, 2.0),
    SoilClass.b: SoilFactors(1.2, 0.15, 0.5, 2.0),
    SoilClass.c: SoilFactors(1.15, 0.20, 0.6, 2.0),
    SoilClass.d: SoilFactors(1.35, 0.20, 0.8, 2.0),
    SoilClass.e: SoilFactors(1.4, 0.15, 0.5, 2.0),
  };

  /// Table (8-5) p.124, the vertical spectrum. Its own table: T_B 0.05,
  /// T_C 0.15 and T_D 1.0 for every class and every type, and a_vg is a printed
  /// ratio of a_g that does not depend on the soil.
  static const double verticalTb = 0.05;
  static const double verticalTc = 0.15;
  static const double verticalTd = 1.0;
  static const double verticalAmplification = 3.0;

  // Table (8-5) p.124 also prints a_vg / a_g: 0.45 for type (1) and 0.90 for
  // type (2). The two functions that read it are gone: `verticalAgRatio` and
  // `verticalElastic` had no caller but their own test, and a vertical spectrum
  // with no load case to enter is a number with no consumer. They come back
  // with the clause that consumes them - 8-7-3-5-2 p.145, the vertical component
  // in the six cases - which is read as a heading and not as text.

  /// 8-7-3-5-2 p.145, item 1: the six cases in which the vertical component of
  /// the earthquake is applied at all. Five are properties of the element and
  /// one is the size of the vertical acceleration itself.
  ///
  /// The page reads: «يجب أن تؤخذ المركبة الرأسية ... في الحالات الآتية: جميع
  /// المنشآت في حالة ما إذا كانت المركبة الرأسية للعجلة الأرضية التصميمية
  /// (a_vg) أكبر من 0.25g · العناصر الأفقية وشبه الأفقية ذات بحور (٢٠.٠) متر
  /// أو أكثر · الكوابيل ... التي تزيد على ٥٫٠ أمتار · الكمرات سابقة الإجهاد ·
  /// الكمرات الحاملة للأعمدة (للمباني القائمة) · المنشآت المعزولة زلزالياً».
  ///
  /// The gate is not the size of the vertical acceleration, it is whether the
  /// acceleration is applied at all: a build that multiplies by 0.45 and stops
  /// has answered this question with table (8-5)'s number.
  static VerticalGate verticalGate({
    bool nonLinearStatic = false,
    double? avgOverG,
    double? longestSpanM,
    double? longestCantileverM,
    bool? prestressedBeams,
    bool? beamsCarryingColumns,
    bool? baseIsolated,
  }) {
    if (nonLinearStatic) {
      // Item 5: «في حالة عمل تحليل غير إستاتيكي خطى للمنشأ non-linear static
      // analysis فإنه يمكن إهمال المركبة الرأسية». The Arabic is printed with
      // two words swapped («غير إستاتيكي خطى» reads non-static linear); the
      // English gloss on the same line says non-linear static, and the English
      // decides: a non-linear static analysis may drop the vertical component.
      return VerticalGate(
        applies: false,
        caseName: null,
        reason: pickText(
          'البند (5): تحليل إستاتيكي غير خطي، فالبند بيسمح بإهمال المركبة '
              'الرأسية. (العربي المطبوع فيه قلب: «غير إستاتيكي خطى»، والإنجليزي '
              'على نفس السطر بيحسم المعنى.)',
          'item (5): a non-linear static analysis, so the clause allows the '
              'vertical component to be left out. (The printed Arabic reverses '
              'it, and the English on the same line settles the meaning.)',
        ),
      );
    }
    if (avgOverG != null && avgOverG > 0.25) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.acceleration,
        reason: pickText(
          'a_vg أكبر من 0.25g، فالبند (1) بيطلب المركبة الرأسية لكل المنشآت.',
          'a_vg is greater than 0.25g, so item (1) asks for the vertical '
              'component on every structure.',
        ),
      );
    }
    if (longestSpanM != null && longestSpanM >= 20.0) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.longSpan,
        reason: pickText(
          'البحر ${longestSpanM.toStringAsFixed(1)} م، والبند بيطلبها '
              'للعناصر ذات بحور 20.0 م أو أكثر.',
          'the longest span is ${longestSpanM.toStringAsFixed(1)} m, and the '
              'clause asks for it on elements spanning 20.0 m or more.',
        ),
      );
    }
    if (longestCantileverM != null && longestCantileverM > 5.0) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.cantilever,
        reason: pickText(
          'الكابولي ${longestCantileverM.toStringAsFixed(1)} م، والبند '
              'بيطلبها للكوابيل اللي تزيد على 5.0 م (8-7-3-5-2 ص145).',
          'the longest cantilever is '
              '${longestCantileverM.toStringAsFixed(1)} m, and the clause asks '
              'for it on cantilevers over 5.0 m (8-7-3-5-2 p.145).',
        ),
      );
    }
    if (prestressedBeams == true) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.prestressed,
        reason: tr('prestressed beams: the clause asks for it with no condition.'),
      );
    }
    if (beamsCarryingColumns == true) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.beamCarryingColumn,
        reason: tr('beams carrying columns: the clause asks for it in existing buildings.'),
      );
    }
    if (baseIsolated == true) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.baseIsolated,
        reason: tr('a seismically isolated structure: the clause asks for it with no condition.'),
      );
    }
    final unstated = <String>[
      if (avgOverG == null) 'a_vg',
      if (longestSpanM == null) tr('longest span'),
      if (longestCantileverM == null) tr('longest cantilever'),
      if (prestressedBeams == null) tr('prestressed beams'),
      if (beamsCarryingColumns == null) tr('beams carrying columns'),
      if (baseIsolated == null) tr('seismic isolation'),
    ];
    if (unstated.isNotEmpty) {
      return VerticalGate(
        applies: null,
        caseName: null,
        reason: pickText(
          'مفيش حالة من الستة اتحققت من اللي دخل، و${unstated.join(' و')} '
              'مش مدخل. والحالة اللي مش مدخلة مش «لأ»: البند بيتسأل مش بيتخمّن.',
          'none of the six cases was met by what is entered, and '
              '${unstated.join(' and ')} is not entered. A case that is not '
              'entered is not a no: the clause is asked, not guessed.',
        ),
      );
    }
    return VerticalGate(
      applies: false,
      caseName: null,
      reason: pickText(
        'ولا حالة من الستة اتحققت: a_vg ≤ 0.25g، وأطول بحر أقل من 20.0 م، '
            'وأطول كابولي ≤ 5.0 م، ومفيش كمرات سابقة الإجهاد ولا حاملة لأعمدة '
            'ولا عزل زلزالي — فالبند مابيطلبش المركبة الرأسية.',
        'none of the six cases was met: a_vg ≤ 0.25g, the longest span is '
            'under 20.0 m, the longest cantilever is 5.0 m or less, and there '
            'are no prestressed beams, no beams carrying columns and no '
            'seismic isolation - so the clause does not ask for the vertical '
            'component.',
      ),
    );
  }

  /// Table (8-5) p.124: a_vg / a_g is 0.45 for a type (1) spectrum and 0.90
  /// for type (2), and the page prints it as not depending on the soil.
  static double verticalAgRatio(SpectralType type) {
    // The ratio of table (8-5): 0.45 for type (1), 0.90 for type (2).
    final ratio = type == SpectralType.type1 ? 0.45 : 0.90;
    return ratio;
  }

  /// Eqs (8-6) to (8-9) p.124, the vertical elastic spectrum, read on the page
  /// and transcribed as printed:
  ///
  ///   0 <= T <= T_B        S_ve = a_vg gamma_I [1 + (T/T_B)(3.0 eta_v - 1)]   (8-6)
  ///   T_B <= T <= T_C      S_ve = 3.0 a_vg gamma_I eta_v                      (8-7)
  ///   T_C <= T <= T_D      S_ve = 3.0 a_vg gamma_I eta_v [T_C / T]            (8-8)
  ///   T_D <= T <= 4 sec    S_ve = 3.0 a_vg gamma_I eta_v [T_C T_D / T^2]      (8-9)
  ///
  /// It is not the horizontal curve with a factor in front of it. The
  /// horizontal elastic value is S times 2.5 with the damping correction; the
  /// vertical is a flat 3.0 a_vg gamma_I eta_v, with eta_v its own column of
  /// table (8-4), and its own T_B 0.05, T_C 0.15 and T_D 1.0 from table (8-5),
  /// the same for every soil and both spectrum types. There is no R: this is
  /// the elastic spectrum the vertical component is taken from.
  ///
  /// The equations are printed to T <= 4 s. Past 4 s the page has nothing, and
  /// null says so instead of a number nobody wrote.
  static double? verticalElastic({
    required double t,
    required double avg,
    required double gammaI,
    required double etaV,
  }) {
    if (t < 0 || t > 4.0) return null;
    final plateau = verticalAmplification * avg * gammaI * etaV;
    if (t <= verticalTb) {
      final ratio = verticalTb == 0 ? 0.0 : t / verticalTb;
      return avg * gammaI * (1 + ratio * (verticalAmplification * etaV - 1));
    }
    if (t <= verticalTc) return plateau;
    if (t <= verticalTd) return plateau * verticalTc / t;
    return plateau * verticalTc * verticalTd / (t * t);
  }

  /// The vertical base shear: the vertical elastic spectrum at the building's
  /// period times its seismic weight.
  ///
  /// No lambda and no R. Lambda (0.85, 8-7-3-2-2 p.137) is printed for the
  /// horizontal base shear of a building whose first mode carries most of the
  /// mass, and the vertical clause prints none; R is a design reduction and
  /// S_ve is the elastic value the component is taken from. A build that
  /// reused either of them here would be applying a horizontal clause's number
  /// to a vertical question.
  ///
  /// Null where the spectrum itself is null - past 4 s the page has nothing.
  static double? verticalBaseShearKN({
    required double t,
    required double avg,
    required double gammaI,
    required double etaV,
    required double weightKN,
  }) {
    final sve = verticalElastic(t: t, avg: avg, gammaI: gammaI, etaV: etaV);
    if (sve == null) return null;
    return sve * weightKN;
  }

  /// 8-4-2-7 p.126, read on the page: «يؤخذ طيف التجواب التصميمي الرأسي
  /// (للتحليل الإنشائي المرن) مساويا لطيف التجواب الرأسي المرن مع الأخذ في
  /// الاعتبار أن (R = 1.0). ما عدا خزانات المياه فيؤخذ طبقا لما هو مذكور في
  /// الباب العاشر.»
  ///
  /// So the vertical design value IS the vertical elastic value, with the
  /// reduction factor printed as 1.0 - not the structure's R, and not the
  /// horizontal spectrum's. A water tank takes chapter ten instead, and this
  /// module does not carry chapter ten: a tank gets null, not a number from the
  /// wrong chapter.
  static double? verticalDesignFactor({required bool waterTank}) =>
      waterTank ? null : 1.0;

  /// Table (8-9) p.149.
  static double importanceFactor(ImportanceGroup g) => switch (g) {
    ImportanceGroup.i => 1.40,
    ImportanceGroup.ii => 1.20,
    ImportanceGroup.iii => 1.00,
    ImportanceGroup.iv => 0.80,
  };

  /// Table (8-10) p.154 - the same group, a second number.
  static double driftMultiplier(ImportanceGroup g) => switch (g) {
    ImportanceGroup.i => 0.4,
    ImportanceGroup.ii => 0.4,
    ImportanceGroup.iii => 0.5,
    ImportanceGroup.iv => 0.5,
  };

  /// Table (8-7) p.134: the seismic mass takes D in full plus psi_EI of L.
  static double massFactor(BuildingUse use) => switch (use) {
    BuildingUse.residential => 0.25,
    BuildingUse.general => 0.50,
    BuildingUse.longTerm => 1.00,
  };

  /// 203 (3-5) p.3-3: the live-load factor of the seismic combination.
  static double alphaFactor(BuildingUse use) => switch (use) {
    BuildingUse.residential => 0.25,
    BuildingUse.general => 0.50,
    BuildingUse.longTerm => 1.00,
  };

  static SoilFactors soilFactors(SpectralType type, SoilClass soil) =>
      (type == SpectralType.type1 ? kType1 : kType2)[soil]!;

  /// Table (8-8) p.155 and 6-8-2-1 p.6-81. A moment frame without a ductility
  /// answer has no R: 5.0 and 7.0 differ by 40% on every seismic force, so the
  /// number is asked for, never assumed.
  ///
  /// The grade does not hand out the number by itself. 6-8-2-1 ties R to
  /// compliance with the requirements, and table (8-8)'s footnote makes the
  /// adequate values conditional on a detailing that lets plastic hinges form
  /// at the joints. A grade whose detailing this build does not compute
  /// therefore takes 85 % of the limited value, 4.25, and the page says why:
  /// the number the page prints and the number the frame has earned are the
  /// same number, which is the only way the two cannot drift apart. The day
  /// the detailing exists, `detailingMet` returns true and R moves by itself.
  static double? responseFactor(StructuralSystem system, DuctilityLevel? d) {
    if (!system.hasDuctilityLevels) return system.r;
    if (d == null) return null;
    return switch (d) {
      DuctilityLevel.adequate =>
        detailingMet(DuctilityLevel.adequate)
            ? kAdequateResponseFactor
            : kUngradedResponseFactor,
      DuctilityLevel.limited =>
        detailingMet(DuctilityLevel.limited)
            ? kLimitedResponseFactor
            : kUngradedResponseFactor,
      DuctilityLevel.belowLimited => kUngradedResponseFactor,
    };
  }

  /// Why the page prints the R it prints, when the grade asked for a larger
  /// one. Empty when the grade's own value is the one on the page.
  static String responseFactorReason(
    StructuralSystem system,
    DuctilityLevel? d,
  ) {
    if (!system.hasDuctilityLevels || d == null) return '';
    final r = responseFactor(system, d);
    final own = switch (d) {
      DuctilityLevel.adequate => kAdequateResponseFactor,
      DuctilityLevel.limited => kLimitedResponseFactor,
      DuctilityLevel.belowLimited => kUngradedResponseFactor,
    };
    if (r == own) return '';
    return detailingReason(d);
  }

  /// Annex (8-b) p.156, eq (B-1): C_t by structural family. The annex names
  /// systems, not materials: 0.085 for steel space frames resisting moments,
  /// 0.075 for concrete space frames, 0.050 for everything else.
  static double periodCoefficient(StructuralSystem system) => switch (system) {
    StructuralSystem.momentFrames => 0.075,
    StructuralSystem.latticeTowers => 0.085,
    _ => 0.050,
  };

  /// Annex (8-b) p.156, eq (B-1): T1 = C_t H^0.75, H in metres from the top of
  /// the foundations, and the formula is printed for buildings up to 60 m.
  static double codePeriod({required double ct, required double heightM}) =>
      ct * math.pow(heightM, 0.75).toDouble();

  /// Eqs (8-2) to (8-5) p.122, the horizontal ELASTIC spectrum, read on the
  /// page:
  ///
  ///   0 ≤ T ≤ T_B   S_e = a_g γ_I S [1 + (T/T_B)(2.5 η − 1)]      (8-2)
  ///   T_B ≤ T ≤ T_C S_e = 2.5 a_g γ_I S η                        (8-3)
  ///   T_C ≤ T ≤ T_D S_e = 2.5 a_g γ_I S η (T_C/T)                (8-4)
  ///   T_D ≤ T ≤ 4 s S_e = 2.5 a_g γ_I S η (T_C T_D/T²)           (8-5)
  ///
  /// η is table (8-4)'s damping correction and enters here only: the design
  /// spectrum divides by R and carries none.
  ///
  /// The class is asked, never inferred. If the soil class is null the answer
  /// is null: a ground type nobody determined is not a ground type, and a
  /// spectrum built on a guessed class is a number with a letter in front of it.
  static SdPoint? elasticSd({
    required double t,
    required double ag,
    required double gammaI,
    required SoilFactors? f,
    required double eta,
  }) {
    if (f == null || t < 0) return null;
    if (t > 4.0) return null; // the print stops at 4 seconds
    final base = ag * gammaI * f.s * eta;
    if (t <= f.tb) {
      final v = base * (1.0 + (f.tb <= 0 ? 0.0 : t / f.tb) * (2.5 - 1.0));
      return SdPoint(v, '8-2', v, false);
    }
    if (t <= f.tc) {
      final v = base * 2.5;
      return SdPoint(v, '8-3', v, false);
    }
    if (t <= f.td) {
      final v = base * 2.5 * (f.tc / t);
      return SdPoint(v, '8-4', v, false);
    }
    final v = base * 2.5 * (f.tc * f.td / (t * t));
    return SdPoint(v, '8-5', v, false);
  }

  /// Eq (8-11) to (8-14) p.125. S_d is in multiples of g, so the base shear is
  /// S_d times lambda times W with no second division by g - the trap the
  /// chapter's own example records: dividing again gives a shear 9.8 times
  /// too small.
  static SdPoint designSd({
    required double t,
    required double ag,
    required double gammaI,
    required SoilFactors f,
    required double r,
  }) {
    final base = ag * gammaI * f.s;
    if (t <= f.tb) {
      final ratio = f.tb == 0 ? 0.0 : t / f.tb;
      final v = base * (2.0 / 3.0 + ratio * (2.5 / r - 2.0 / 3.0));
      return SdPoint(v, '8-11', v, false);
    }
    if (t <= f.tc) {
      final v = base * (2.5 / r);
      return SdPoint(v, '8-12', v, false);
    }
    final floor = 0.20 * ag * gammaI;
    if (t <= f.td) {
      final v = base * (2.5 / r) * (f.tc / t);
      return SdPoint(math.max(v, floor), '8-13', v, v < floor);
    }
    final v = base * (2.5 / r) * (f.tc * f.td / (t * t));
    return SdPoint(math.max(v, floor), '8-14', v, v < floor);
  }

  /// Annex (8-ج) p.158, named by 8-4-2-6 p.126: the alternative way to compute
  /// the horizontal design acceleration spectrum when the fundamental period is
  /// greater than T_B. Three branches as printed, with the same [0.20] γ_I a_g
  /// floor on the two long-period ones.
  ///
  /// Read against eq (8-12) to (8-14) of 8-4-2-5, the three branches are the
  /// same three expressions: beyond T_B the alternative and the design spectrum
  /// are one curve. So the value of computing it is not a second number - it is
  /// that the equality is checked on every run and printed, and a future edit to
  /// either side shows up as a difference instead of as a silent choice. What
  /// the clause really changes is the period: 8-4-2-6 asks for one from a
  /// dynamic analysis that reaches 90 % of the participating mass.
  static SdPoint annexDesignSd({
    required double t,
    required double ag,
    required double gammaI,
    required SoilFactors f,
    required double r,
  }) {
    final base = ag * gammaI * f.s;
    if (t <= f.tc) {
      final v = base * (2.5 / r);
      return SdPoint(v, '8-C-1', v, false);
    }
    final floor = 0.20 * ag * gammaI;
    if (t <= f.td) {
      final v = base * (2.5 / r) * (f.tc / t);
      return SdPoint(math.max(v, floor), '8-C-2', v, v < floor);
    }
    final v = base * (2.5 / r) * (f.tc * f.td / (t * t));
    return SdPoint(math.max(v, floor), '8-C-3', v, v < floor);
  }

  // The run and the element helpers live in extensions below, where they can
  // read the whole class without a forward reference; these are the names a
  // caller uses.
  static SeismicReport run(SeismicInput input) => SeismicRun.run(input);

  static SeismicCombination? combination({
    required double deadKN,
    required double liveKN,
    required double seismicKN,
    required BuildingUse? use,
  }) => SeismicElements.combination(
    deadKN: deadKN,
    liveKN: liveKN,
    seismicKN: seismicKN,
    use: use,
  );

  static double governingLateral({
    required double seismicKN,
    required double windKN,
  }) => SeismicElements.governingLateral(seismicKN: seismicKN, windKN: windKN);

  static ({double combined, double srss, double thirtyPercent, String governs})
  combineDirections({required double xKN, required double yKN}) =>
      SeismicElements.combineDirections(xKN: xKN, yKN: yKN);

  static ({
    double combined,
    double caseX,
    double caseY,
    double caseZ,
    String governs,
    bool verticalApplies,
  })
  combineWithVertical({
    required double xKN,
    required double yKN,
    required double zKN,
    required bool verticalApplies,
  }) => SeismicElements.combineWithVertical(
    xKN: xKN,
    yKN: yKN,
    zKN: zKN,
    verticalApplies: verticalApplies,
  );

  static double torsionalAmplification({
    required double xM,
    required double leM,
    bool separateModels = false,
  }) => SeismicElements.torsionalAmplification(
    xM: xM,
    leM: leM,
    separateModels: separateModels,
  );

  static double foundationResponseFactor({
    required double structureR,
    bool tiedByTieBeams = true,
  }) => SeismicElements.foundationResponseFactor(
    structureR: structureR,
    tiedByTieBeams: tiedByTieBeams,
  );

  static double pileResponseFactor({
    bool plasticHingesAtCaps = false,
    bool inclined = false,
  }) => SeismicElements.pileResponseFactor(
    plasticHingesAtCaps: plasticHingesAtCaps,
    inclined: inclined,
  );

  static JointCapacity? jointCapacity({
    required List<double>? beamCapacitiesKNm,
    required double? sumColumnCapacitiesKNm,
    required double? axialKN,
    required double? grossAreaMm2,
    required double? fcu,
  }) => SeismicElements.jointCapacity(
    beamCapacitiesKNm: beamCapacitiesKNm,
    sumColumnCapacitiesKNm: sumColumnCapacitiesKNm,
    axialKN: axialKN,
    grossAreaMm2: grossAreaMm2,
    fcu: fcu,
  );
}

/// A computed check against a limit the code states. A check that fails is not
/// a warning: it is the reason the design cannot be used.
class SeismicCheck {
  const SeismicCheck({
    required this.key,
    required this.text,
    required this.clause,
    required this.page,
    required this.value,
    required this.limit,
    this.atLeast = false,
    this.book = '201',
  });

  final String key;
  final String text;
  final String clause;
  final String page;

  /// '201' for the loads code's chapter 8, '203' for the concrete code. See
  /// [SeismicGate.book]: the number alone does not name the book.
  final String book;
  final double value;
  final double limit;

  /// True where the check is a factor that must not fall below the limit
  /// (overturning, sliding); false where the value must not exceed it (drift).
  final bool atLeast;

  bool get pass => atLeast ? value >= limit : value <= limit;
}

/// The element-action holder used to live here: a null-until-entered record of
/// an element's axial, its two moments and its shear, with a gap named
/// 8-7-3-2-3 p.137 that refused rather than showing a zero.
///
/// It was removed on 27 December because it had no producer and never would:
/// the space frame already answers this question, and answers it better. A
/// lateral case goes into [frame3Envelope], which solves it and returns, per
/// column and per storey, the largest |M| in each plane **with the name of the
/// case it came from** (`ColumnEnvelopeMoment.governingCaseX`), plus
/// `casesMissing` for the cases it could not solve. A holder that nothing fills
/// reads as a distribution that exists; the envelope's own gap is the one a
/// screen can act on.
///
/// So the role is taken: by the frame's envelope for the member moments, and by
/// `seismicLateralCases` for the join from the module's storey forces to the
/// cases. What is still not carried is the distribution of a storey's force to
/// the individual resisting elements inside a level - the frame shares it
/// equally over the columns of that level and says so.

/// The frame type as the screen asks it. The three states map to the code's two
/// ductility levels plus 203's discount, and the mapping is printed beside each
/// value so the number is never separated from its clause.
enum BeamFrameType {
  ordinary(kUngradedResponseFactor, '6-8-2-1', 'p.6-81'),
  intermediate(kLimitedResponseFactor, '8-8', 'p.155'),
  special(kAdequateResponseFactor, '8-8', 'p.155');

  const BeamFrameType(this.r, this.clause, this.page);

  /// The row's name in the page's language: a getter, because an enum's
  /// arguments are const and `tr` is not.
  String get label => switch (this) {
    BeamFrameType.ordinary => tr('ordinary frame - without detailing 6-8-2-2'),
    BeamFrameType.intermediate =>
      tr('intermediate frame - limited ductility 6-8-2-2'),
    BeamFrameType.special => tr('special frame - adequate ductility 6-8-2-3'),
  };
  final double r;
  final String clause;

  /// The printed page the clause was read on: 6-8-2-1 on 203's p.6-81, and
  /// table (8-8) on 201's p.155. A clause without its page is a number a
  /// reader cannot check.
  final String page;
}

/// The joint's capacity check, 6-8-2-3-2 item c, printed p.6-87: where the
/// axial compression exceeds 0.04 A_g f_cu the column moments must exceed 1.2
/// times the beams' - the strong-column weak-beam order the chapter asks for.
///
/// The area is the GROSS area A_g, which is what the page prints: «إذا زادت
/// قيمة الضغط المحوري في العمود عن 0.04A_g f_cu». The parameter carries the
/// name so a caller cannot hand it the concrete area by mistake.
class JointCapacity {
  const JointCapacity({
    required this.sumBeamKNm,
    required this.sumColumnKNm,
    required this.requiredColumnKNm,
    required this.compressionRatio,
    required this.required,
  });

  final double sumBeamKNm;
  final double sumColumnKNm;
  final double requiredColumnKNm;

  /// N / (A_g f_cu). The condition applies above 0.04.
  final double compressionRatio;

  /// False where the clause's condition is not met, so the check is not asked.
  final bool required;

  bool? get pass => !required ? null : sumColumnKNm >= requiredColumnKNm;
}

/// The run: the zone to the base shear, the stability coefficient, the
/// foundation's R, and the two global stability checks. A gate stops it; the
/// report then carries no values at all.
extension SeismicRun on SeismicActions {
  static SeismicReport run(SeismicInput i) {
    final gates = <SeismicGate>[];
    final steps = <SeismicStep>[];
    final notes = <String>[];
    final checks = <SeismicCheck>[];

    SeismicReport stop(SeismicStatus status) => SeismicReport(
      status: status,
      gates: gates,
      steps: steps,
      notes: notes,
      checks: checks,
    );

    // 8-4-2-5 item 3 p.126: the spectrum is not sufficient for a base-isolated
    // or damped structure. It stops before any number.
    if (i.baseIsolated) {
      gates.add(
        SeismicGate(
          clause: '8-4-2-5',
          page: 'p.126',
          printed: pickText(
            'الطيف التصميمي غير كافٍ لمنشآت ذات قواعد مطاطية أو مخمدات',
            'The design spectrum is not enough for structures on rubber '
                'bearings or with dampers',
          ),
          message: pickText(
            'المنشأ فيه عزل قاعدي أو مخمدات — الباب الثامن مش بيغطيه، '
                'ومفيش حساب بطيف مش معمول للحالة دي.',
            'The structure has base isolation or dampers - chapter eight does '
                'not cover it, and there is no spectrum computed for that case.',
          ),
        ),
      );
      return stop(SeismicStatus.refused);
    }

    // Every required input, named with the clause that asks it. A missing one
    // is not filled with a default: the run says which question is open.
    void need(bool present, String what, String clause, String page) {
      if (present) return;
      gates.add(
        SeismicGate(
          clause: clause,
          page: page,
          printed: what,
          message: pickText(
            'مُدخل ناقص: $what — مفيش رقم بيتحسب من غيره.',
            'Missing input: $what - no number is computed without it.',
          ),
          codeRefusal: false,
        ),
      );
    }

    need(i.soil != null, tr('soil class'), '8-4-2-2', 'p.123');
    need(i.spectralType != null, tr('spectrum type (1) or (2)'), '8-4-2-1-3', 'p.120');
    need(i.importance != null, tr('importance group'), 'table 8-9', 'p.149');
    need(i.system != null, tr('structural system'), 'table 8-8', 'p.155');
    if (i.system != null && i.system!.hasDuctilityLevels) {
      need(
        i.ductility != null,
        tr('ductility level (adequate / limited / below limited)'),
        '6-8-2-1',
        'p.6-81',
      );
    }
    need(
      i.use != null,
      pickText(
            'نوع المنشأ (سكني / عام / طويل الأحمال) — يغذي ψ_EI وα وγ_I',
            'Structure type (residential / public / long-period) - feeds ψ_EI, α and γ_I',
          ),
      'table 8-7',
      'p.134',
    );
    need(i.storeys.isNotEmpty, tr('the building storeys with their loads'), '8-7-1', 'p.134');
    need(i.regularInPlan != null, tr('regularity in plan'), '8-6-3-2', 'p.129');
    need(
      i.regularInElevation != null,
      tr('regularity in elevation'),
      '8-6-3-3',
      'p.130',
    );
    if (i.periodSource == PeriodSource.analysis) {
      need(
        i.analysisPeriodS != null,
        tr('the period from the analysis'),
        '8-7-3-2-2',
        'p.137',
      );
      need(
        i.participatingMassRatio != null,
        tr('the participating mass ratio'),
        '8-4-2-6',
        'p.126',
      );
    }
    if (gates.isNotEmpty) return stop(SeismicStatus.incomplete);

    // 8-4-2-6 p.126: the period used in the design spectrum must carry more
    // than 90% of the mass. Below that the period is not admissible and every
    // number after it is wrong however right it is.
    final massRatio = i.participatingMassRatio;
    if (massRatio != null && massRatio <= 0.90) {
      gates.add(
        SeismicGate(
          clause: '8-4-2-6',
          page: 'p.126',
          printed: pickText(
            'الزمن الدوري يجب أن يحقق كتلة مشاركة أكبر من 90٪',
            'The period must carry more than 90% of the participating mass',
          ),
          message:
              pickText(
            'الكتلة المشاركة ${_pct(massRatio)} — أقل من 90٪ المطلوبة. '
              'الزمن الدوري ده مش مقبول، وكل اللي بعده غلط مهما كان صح.',
            'The participating mass is ${_pct(massRatio)} - under the 90% asked for. This period is not admissible, and every number after it is wrong however right it is.',
          ),
        ),
      );
      return stop(SeismicStatus.refused);
    }

    // 8-6-3-2 p.130: the plan criteria, where the model has a plan to judge.
    // A criterion nobody can compute is null and the verdict is 'unknown', not
    // 'regular': a uniform building is a conclusion, not a default.
    final plans = i.storeyPlans;
    if (plans != null && plans.isNotEmpty) {
      for (final plan in plans) {
        final criteria = planRegularity(plan);
        for (final c in criteria) {
          final pass = c.pass;
          if (pass == null) continue;
          checks.add(
            SeismicCheck(
              key: 'regularity-${c.name}-${plan.storeyNumber ?? 0}',
              text: pickText(
                'الانتظام · ${c.name} = ${_n(c.value!, c.name == 'L_x/L_y' ? 2 : 3)} '
                'والحد ${_n(c.limit!, c.name == 'L_x/L_y' ? 2 : 3)} '
                '(${c.printed} · ${c.clause} · كود ٢٠١ ${c.page})',
                'Regularity · ${c.name} = ${_n(c.value!, c.name == 'L_x/L_y' ? 2 : 3)} '
                'against a limit of ${_n(c.limit!, c.name == 'L_x/L_y' ? 2 : 3)} '
                '(${c.printed} · ${c.clause} · ECP 201 ${c.page})',
              ),
              clause: c.clause,
              page: c.page,
              value: c.value!,
              limit: c.limit!,
              atLeast: !c.atMost,
            ),
          );
        }
        final verdict = regularityVerdict(criteria);
        final unjudged = criteria.where((c) => c.pass == null).map((c) => c.name);
        notes.add(
          pickText(
            'انتظام المسقط للدور ${plan.storeyNumber ?? '—'}: '
                '${verdict == 'regular' ? 'منتظم' : verdict == 'irregular' ? 'غير منتظم' : 'مش محسوم'}'
                '${unjudged.isEmpty ? '' : ' — ومعايير مش محسوبة: ${unjudged.join('، ')} (8-6-3-2 p.130)'}',
            'Regularity of the plan at storey ${plan.storeyNumber ?? '-'}: '
                '${verdict == 'regular' ? 'regular' : verdict == 'irregular' ? 'irregular' : 'not settled'}'
                '${unjudged.isEmpty ? '' : ' - criteria not computed: ${unjudged.join(', ')} (8-6-3-2 p.130)'}',
          ),
        );
      }
    }
    // 8-7-3-2-1 p.136: regularity in both plans is a condition, not a
    // preference. The alternative is the multimodal method (8-7-3-3 p.139),
    // which this module does not implement - so an irregular building gets no
    // seismic numbers here, and the screen says why.
    if (i.regularInPlan == false || i.regularInElevation == false) {
      gates.add(
        SeismicGate(
          clause: '8-7-3-2-1',
          page: 'p.136',
          printed: tr('the simplified method is allowed only for a structure regular in both views'),
          message: pickText(
            'المبنى غير منتظم — الطريقة المبسطة مرفوضة بالنص، '
                'والبديل تحليل مركب متعدد الأنماط (8-7-3-3 p.139) مش منفّذ هنا. '
                'مفيش قص قاعدي ولا توزيع ولا إزاحة من الموديول ده.',
            'The building is irregular - the simplified method is refused by the '
                'text, and the alternative, a multimodal analysis (8-7-3-3 '
                'p.139), is not implemented here. No base shear, no distribution '
                'and no displacement comes out of this module.',
          ),
        ),
      );
      return stop(SeismicStatus.refused);
    }

    // 1 — the zone, table (8-2-b) p.119, and a_g, table (8-2-a) p.116.
    final entry = i.place == null ? null : seismicZoneOf(i.place!);
    // A row that names two zones - الجيزة and شمال سيناء print «3،2» - has no
    // single a_g in the table: the choice inside the governorate is the
    // specific site's, and the table's own note says so. The module takes the
    // governing (higher) of the named zones, which is what clause 8-4-1-4
    // p.117 asks for, and an a_g the engineer read off the map wins over it,
    // because on such a row the map is what fixes the site's zone.
    double? ag;
    if (entry == null) {
      ag = i.agG;
    } else if (i.agG != null) {
      // An a_g the engineer typed wins over the table for every row, not only
      // the multi-zone ones. The table is where the number comes from when
      // nobody typed one; a value read off the map (figure 8-1 p.118) or out of
      // a report is the site's own, and a field that accepts a number and then
      // discards it is worse than a field that is not there. Where the two
      // disagree the note says both, so the reader sees the difference instead
      // of a silent override.
      ag = i.agG;
      final table = entry.agG;
      if (entry.multiZone) {
        // English in the engine, the Arabic beside it in the dictionary
        // (lib/l10n.dart), because an engine file carries no Arabic sentence:
        // the screen translates the sentence and the numbers ride on their own
        // line, left to right, so a bidi run cannot reorder them.
        notes.add(
          'Table (8-2-b) p.119 prints more than one zone for this governorate, '
          'and the choice inside it is the site\'s. The calculation here is on '
          'the a_g typed from the map (figure 8-1 p.118).',
        );
        notes.add(
          'a_g = ${_g(ag!)} g · table (8-2-b) p.119 «${_zoneCell(entry.zone)}» '
          '· \u2066${entry.governorate}\u2069',
        );
      } else if (table != null && (table - ag!).abs() > 0.000001) {
        notes.add(
          'The a_g typed in governs, and table (8-2-a) p.116 prints a different '
          'value for this governorate. Both are shown because the difference is '
          'the engineer\'s decision: the typed number is the site reading, the '
          'table is the governorate value.',
        );
        notes.add(
          'a_g typed = ${_g(ag)} g · table (8-2-a) p.116 = ${_g(table)} g · '
          '\u2066${entry.governorate}\u2069',
        );
      } else {
        notes.add(
          'The a_g typed matches table (8-2-a) p.116 for this governorate.',
        );
        notes.add('a_g = ${_g(ag!)} g · \u2066${entry.governorate}\u2069');
      }
    } else {
      ag = entry.agG;
      if (entry.multiZone && ag != null) {
        notes.add(
          'Table (8-2-b) p.119 prints more than one zone for this governorate, '
          'and the engine takes the governing (higher) of the named zones, '
          'which is what clause 8-4-1-4 p.117 asks: design on the maximum '
          'design ground acceleration. If the site is in the lower zone, type '
          'its a_g from the map and it governs.',
        );
        notes.add(
          'a_g = ${_g(ag)} g · table (8-2-b) p.119 «${_zoneCell(entry.zone)}» '
          '· \u2066${entry.governorate}\u2069',
        );
      } else if (ag != null) {
        // A row that names one zone prints one value, and until now the sheet
        // printed it with no line saying where it came from: a number with no
        // source reads as a number somebody typed. The screen clears its own
        // box when the place moves so that this path governs, and the line here
        // is what makes that visible on the paper.
        notes.add(
          'a_g = ${_g(ag)} g · table (8-2-a) p.116 «${_zoneCell(entry.zone)}» '
          '· \u2066${entry.governorate}\u2069',
        );
      }
    }
    if (ag == null) {
      gates.add(
        SeismicGate(
          clause: '8-4-1-1',
          page: 'p.116',
          printed: tr('seismic zones - table (8-2-a) and the map of figure (8-1) p.118'),
          message: pickText(
            'المدينة مش في جدول (8-2-b) p.119، ومفيش a_g مدخلة. '
                'الخريطة (شكل 8-1 p.118) كنتورات بالسنتيمتر/ث² ومش مرقمنة هنا، '
                'فالمطلوب a_g من الخريطة أو مدينة من الجدول.',
            'The city is not in table (8-2-b) p.119, and no a_g is typed. The '
                'map (figure 8-1 p.118) is contours in cm/s² and is not '
                'numbered here, so a_g is needed from the map or a city from '
                'the table.',
          ),
          codeRefusal: false,
        ),
      );
      return stop(SeismicStatus.incomplete);
    }

    // 8-4-2-1-4 p.120: the Red Sea coast south of Safaga, within 40 km, is
    // designed for a_g not less than 0.15 g - a floor over the city table.
    var agFloored = false;
    if (i.southOfSafagaWithin40Km && ag < 0.15) {
      ag = 0.15;
      agFloored = true;
    }

    // 2 — the type and the soil class give S, T_B, T_C, T_D (table 8-3 p.123).
    final soil = i.soil!;
    var type = i.spectralType!;
    var factors = SeismicActions.soilFactors(type, soil);
    steps.add(
      SeismicStep(
        'zone',
        pickText(
          'المنطقة ${entry?.zone ?? "—"} ← a_g = ${_g(ag)}'
              '${agFloored ? " (أرضية 8-4-2-1-4 p.120: a_g لا تقل عن 0.15)" : ""}'
              ' — جدول (8-2-a) p.116',
          'Zone ${entry?.zone ?? "-"} gives a_g = ${_g(ag)}'
              '${agFloored ? " (floor of 8-4-2-1-4 p.120: a_g not under 0.15)" : ""}'
              ' - table (8-2-a) p.116',
        ),
        clause: '8-4-1-1',
        page: 'p.116',
      ),
    );

    final gammaI = SeismicActions.importanceFactor(i.importance!);
    final nu = SeismicActions.driftMultiplier(i.importance!);
    final r = SeismicActions.responseFactor(i.system!, i.ductility);
    if (r == null) {
      gates.add(
        SeismicGate(
          clause: 'table 8-8',
          page: 'p.155',
          printed: pickText(
            'R للإطارات المقاومة للعزوم: 7.0 كافية · 5.0 محدودة',
            'R for moment frames: 7.0 for adequate ductility, 5.0 for limited',
          ),
          message: pickText(
            'مستوى المطاولة مش متحدد، وR مفيش رقم من غيره.',
            'The ductility level is not set, and R has no number without it.',
          ),
          codeRefusal: false,
        ),
      );
      return stop(SeismicStatus.incomplete);
    }

    // 6-8-2-3 p.6-86: a flat slab inside a frame of adequate ductility is not
    // permitted, which is a refusal and not a preference.
    if (i.flatSlabInSystem && i.ductility == DuctilityLevel.adequate) {
      gates.add(
        SeismicGate(
          clause: '6-8-2-3',
          book: '203',
          page: 'p.6-86',
          printed: pickText(
            'لا يسمح باستخدام البلاطات المسطحة في الإطارات ذات المطاولية الكافية',
            'Flat slabs are not permitted in frames of adequate ductility',
          ),
          message: pickText(
            'بلاطة مسطحة داخل إطار بمطاولية كافية — ممنوع بالنص (6-8-2-3 p.6-86). '
                'يا إما مطاولية محدودة، يا إما بلاطة مش مسطحة.',
            'A flat slab inside a frame of adequate ductility - not permitted '
                'by the text (6-8-2-3 p.6-86). Either limited ductility, or a '
                'slab that is not flat.',
          ),
        ),
      );
      return stop(SeismicStatus.refused);
    }

    // 3 — the period, annex (8-b) p.156, or the analysis's with its 1.2 cap.
    final heightM = i.storeys.fold<double>(0, (s, e) => s + e.heightM);
    final ct = SeismicActions.periodCoefficient(i.system!);
    final codeT = SeismicActions.codePeriod(ct: ct, heightM: heightM);
    double t1;
    if (i.periodSource == PeriodSource.codeFormula) {
      if (heightM > 60.0) {
        gates.add(
          SeismicGate(
            clause: '8-b-2',
            page: 'p.156',
            printed: pickText(
              'المعادلة (B-1) للمنشآت حتى ارتفاع 60 متراً',
              'Equation (B-1) is for structures up to 60 m high',
            ),
            message: pickText(
              'الارتفاع ${_n(heightM, 1)} م — أكبر من 60 م، فـ(B-1) مش مسموحة. '
                  'محتاج زمن من تحليل (B-2 أو حاسب) بسقف 1.2 × ${_n(codeT, 4)} ث.',
              'The height is ${_n(heightM, 1)} m - over 60 m, so (B-1) is not '
                  'allowed. A period from an analysis (B-2 or a computer) is '
                  'needed, capped at 1.2 x ${_n(codeT, 4)} s.',
            ),
          ),
        );
        return stop(SeismicStatus.incomplete);
      }
      t1 = codeT;
    } else {
      final ta = i.analysisPeriodS!;
      if (ta > 1.2 * codeT) {
        gates.add(
          SeismicGate(
            clause: '8-b-3',
            page: 'p.157',
            printed: pickText(
            'T من التحليل يجب ألا يزيد عن 1.2 × قيمة (B-1)',
            'T from the analysis may not exceed 1.2 x the (B-1) value',
          ),
            message:
                pickText(
            'الزمن من التحليل ${_n(ta, 4)} ث أكبر من السقف '
                '1.2 × ${_n(codeT, 4)} = ${_n(1.2 * codeT, 4)} ث — مرفوض بالنp.',
            'The period from the analysis ${_n(ta, 4)} s is over the cap 1.2 × ${_n(codeT, 4)} = ${_n(1.2 * codeT, 4)} s - refused by the text.',
          ),
          ),
        );
        return stop(SeismicStatus.refused);
      }
      t1 = ta;
    }

    // No equation past 4 s (8-5 p.122, 8-14 p.125).
    if (t1 > 4.0) {
      gates.add(
        SeismicGate(
          clause: '8-4-2-5',
          page: 'p.126',
          printed: pickText(
            'آخر معادلة للطيف تنتهي عند T ≤ 4 ثانية',
            'The last spectrum equation ends at T ≤ 4 s',
          ),
          message: pickText(
            'T = ${_n(t1, 3)} ث — الكود مابيديش معادلة بعد 4 ثواني. '
                'محتاج تحليل ديناميكي زمني (8-4-3 p.126).',
            'T = ${_n(t1, 3)} s - the code gives no equation past 4 s. A time '
                'history analysis is needed (8-4-3 p.126).',
          ),
        ),
      );
      return stop(SeismicStatus.refused);
    }

    // 4 — the spectrum at T1. A Mediterranean-coast site is asked for both
    // types (8-4-2-1-3 p.120), so both are computed and the worse one governs;
    // the other is carried beside it rather than dropped.
    var sd = SeismicActions.designSd(
      t: t1,
      ag: ag,
      gammaI: gammaI,
      f: factors,
      r: r,
    );
    double? altSd;
    if (i.nearMediterraneanCoast) {
      final other = type == SpectralType.type1
          ? SpectralType.type2
          : SpectralType.type1;
      final otherFactors = SeismicActions.soilFactors(other, soil);
      final otherPoint = SeismicActions.designSd(
        t: t1,
        ag: ag,
        gammaI: gammaI,
        f: otherFactors,
        r: r,
      );
      altSd = otherPoint.sd;
      notes.add(
        pickText(
            'الموقع ساحلي (البحر المتوسط داخل 40 كم) — الكود بيطلب النوع (1) '
        'والنوع (2) مع بعض (8-4-2-1-3 p.120). اتحسب الاتنين: '
        'النوع (1) ${_g(sd.sd)} والنوع (2) ${_g(otherPoint.sd)}، '
        'والمستخدم هو الأعلى (${type == SpectralType.type1 ? "النوع (1)" : "النوع (2)"}).',
            'The site is on the coast (the Mediterranean within 40 km) - the '
            'code asks for both type (1) and type (2) (8-4-2-1-3 p.120). '
            'Both are computed: type (1) ${_g(sd.sd)} and type (2) '
            '${_g(otherPoint.sd)}, and the higher governs '
            '(${type == SpectralType.type1 ? "type (1)" : "type (2)"}).',
          ),
      );
      if (otherPoint.sd > sd.sd) {
        type = other;
        factors = otherFactors;
        sd = otherPoint;
      }
    }

    // Annex (8-ج) p.158, the alternative spectrum 8-4-2-6 p.126 names for
    // T > T_B. It is computed and set beside the design spectrum on every run
    // where it applies, so the reader sees the two numbers and which one the
    // module used - the design spectrum of 8-4-2-5 stays the default, and the
    // note says the difference is in the period's source, not in the equation.
    if (t1 > factors.tb) {
      final annexPoint = SeismicActions.annexDesignSd(
        t: t1,
        ag: ag,
        gammaI: gammaI,
        f: factors,
        r: r,
      );
      final difference = (annexPoint.sd - sd.sd).abs();
      steps.add(
        SeismicStep(
          'annex8c',
          pickText(
            'الملحق (8-ج) ص.158: S_d(T) = ${_g(annexPoint.sd)} عند '
          'T = ${_n(t1, 3)} ث > T_B = ${_n(factors.tb, 3)} ث',
            'Annex (8-C) p.158: S_d(T) = ${_g(annexPoint.sd)} at T = ${_n(t1, 3)} s > T_B = ${_n(factors.tb, 3)} s',
          ),
          clause: 'annex 8-C',
          page: 'p.158',
        ),
      );
      notes.add(
        pickText(
            'الملحق (8-ج) ص.158 (كود ٢٠١) — T > T_B: S_d = ${_g(annexPoint.sd)}، '
        'والطيف نفسه من 8-4-2-5 (${_g(sd.sd)}). اللي بيتغير مصدر الزمن.',
            'Annex (8-C) p.158 (ECP 201) - T > T_B: S_d = ${_g(annexPoint.sd)}, and the spectrum itself from 8-4-2-5 (${_g(sd.sd)}). What changes is the source of the period.',
          ),
      );
      if (difference > 1e-9) {
        sd = annexPoint;
      }
    }

    // 8-7-3-2-1 p.136: the simplified method needs T1 ≤ 4 T_C **or** T1 ≤ 2 s.
    // The "or" is the print's: either one admits the method.
    final simplifiedByTc = t1 <= 4.0 * factors.tc;
    final simplifiedByTime = t1 <= 2.0;
    if (!simplifiedByTc && !simplifiedByTime) {
      gates.add(
        SeismicGate(
          clause: '8-7-3-2-1',
          page: 'p.136',
          printed: pickText(
            'T₁ ≤ 4T_C أو T₁ ≤ 2.0 ثانية',
            'T₁ ≤ 4T_C or T₁ ≤ 2.0 s',
          ),
          message:
              pickText(
            'T₁ = ${_n(t1, 3)} ث > 4T_C = ${_n(4 * factors.tc, 3)} ث '
              'و> 2.0 ث — الطريقة المبسطة مرفوضة، والمطلوب تحليل مركب '
              '(8-7-3-3 p.139) مش منفّذ هنا.',
            'T₁ = ${_n(t1, 3)} s > 4T_C = ${_n(4 * factors.tc, 3)} s and > 2.0 s - the simplified method is refused, and a multimodal analysis (8-7-3-3 p.139) is needed and is not implemented here.',
          ),
        ),
      );
      return stop(SeismicStatus.refused);
    }

    // 5 — lambda, 8-7-3-2-2 p.137: 0.85 only for T1 ≤ 2 T_C **and** more than
    // two storeys. A single-storey building takes 1.0 whatever its period.
    final storeyCount = i.storeys.length;
    final lambda = (t1 <= 2.0 * factors.tc && storeyCount > 2) ? 0.85 : 1.0;
    steps.add(
      SeismicStep(
        'lambda',
        pickText(
            'λ = ${_n(lambda, 2)} — T₁ ${_n(t1, 4)} ث '
            '${lambda == 0.85 ? "≤" : ">"} 2T_C = ${_n(2 * factors.tc, 3)} ث '
            'وعدد الأدوار $storeyCount (8-7-3-2-2 p.137)',
            'λ = ${_n(lambda, 2)} - T₁ ${_n(t1, 4)} s ${lambda == 0.85 ? "≤" : ">"} 2T_C = ${_n(2 * factors.tc, 3)} s, and the storey count is $storeyCount (8-7-3-2-2 p.137)',
          ),
        clause: '8-7-3-2-2',
        page: 'p.137',
      ),
    );

    // 6 — the seismic mass, table (8-7) p.134: D in full plus psi_EI of L.
    final psi = SeismicActions.massFactor(i.use ?? BuildingUse.general);
    if (i.use == null) {
      notes.add(
        pickText(
            'نوع المنشأ مش مدخل، فψ_EI وα مش معروفين. الكتلة هنا اتحسبت ب'
        'ψ_EI = ${_n(psi, 2)} (منشآت عامة، جدول 8-7 p.134) وده **مش** اختيار '
        'المهندس: لازم يتأكد. وتركيبة (3-5) مابتدخلش الحساب لحد ما نوع المنشأ يتحدد.',
            'The structure type is not entered, so ψ_EI and α are unknown. The mass here is computed with ψ_EI = ${_n(psi, 2)} (public structures, table 8-7 p.134), and that is not the engineer\'s choice: it has to be checked. Combination (3-5) does not enter the calculation until the structure type is set.',
          ),
      );
    }
    final weight = i.storeys.fold<double>(
      0,
      (s, e) => s + e.deadKN + psi * e.liveKN,
    );
    steps.add(
      SeismicStep(
        'weight',
        pickText(
            'W = Σ(D + ψ_EI L) = ${_n(weight, 1)} ك.ن — ψ_EI = ${_n(psi, 2)} '
            '(جدول 8-7 p.134)',
            'W = Σ(D + ψ_EI L) = ${_n(weight, 1)} kN - ψ_EI = ${_n(psi, 2)} (table 8-7 p.134)',
          ),
        clause: '8-7-1',
        page: 'p.134',
      ),
    );

    // 7 — the base shear, eq (8-16) p.136. S_d is in g, so there is no second
    // division by g: F_b = S_d λ W directly.
    final baseShear = sd.sd * lambda * weight;

    // 8 — the distribution, eq (8-18) p.138, linear mode. z is measured above
    // the foundation level; the sum is checked against F_b, because a
    // distribution that does not add up is the one error that looks right.
    var z = 0.0;
    final zs = <double>[];
    for (final s in i.storeys) {
      z += s.heightM;
      zs.add(z);
    }
    final denominator = [
      for (var k = 0; k < i.storeys.length; k++)
        zs[k] * (i.storeys[k].deadKN + psi * i.storeys[k].liveKN),
    ].fold<double>(0, (a, b) => a + b);

    final eccentricity = i.planLengthM == null ? null : 0.05 * i.planLengthM!;
    final forces = <SeismicStoreyForce>[];
    var shear = baseShear;
    for (var k = 0; k < i.storeys.length; k++) {
      final s = i.storeys[k];
      final wk = s.deadKN + psi * s.liveKN;
      final f = denominator == 0 ? 0.0 : zs[k] * wk / denominator * baseShear;
      final level = k + 1;
      forces.add(
        SeismicStoreyForce(
          level: level,
          heightM: s.heightM,
          zM: zs[k],
          weightKN: wk,
          forceKN: f,
          shearKN: shear,
          overturningKNm: f * zs[k],
          eccentricityM: eccentricity,
          torsionKNm: eccentricity == null ? null : eccentricity * f,
        ),
      );
      shear -= f;
    }

    // 9 — theta, 8-8-2-2 items 2-5 pp.150-151:
    //     theta = P_tot d_r / (V_tot h), d_r = 0.7 R d_e (eq 8-25 p.146).
    // The design drift is the analysis's elastic drift times 0.7 R; without it
    // there is no theta, and a run without theta is not a seismic design.
    final drifts = <double?>[];
    var missingDrift = false;
    for (final s in i.storeys) {
      final de = s.elasticDriftM;
      if (de == null) {
        missingDrift = true;
        drifts.add(null);
      } else {
        drifts.add(0.7 * r * de);
      }
    }

    var thetaMax = 0.0;
    var thetaLevel = 0;
    var thetaKnown = !missingDrift;
    final withTheta = <SeismicStoreyForce>[];
    for (var k = 0; k < forces.length; k++) {
      final f = forces[k];
      double? theta;
      if (drifts[k] != null && f.shearKN > 0 && f.heightM > 0) {
        final p = [for (var j = k; j < forces.length; j++) forces[j].weightKN]
            .fold<double>(0, (a, b) => a + b);
        theta = p * drifts[k]! / (f.shearKN * f.heightM);
        if (theta > thetaMax) {
          thetaMax = theta;
          thetaLevel = f.level;
        }
      } else {
        thetaKnown = false;
      }
      withTheta.add(
        SeismicStoreyForce(
          level: f.level,
          heightM: f.heightM,
          zM: f.zM,
          weightKN: f.weightKN,
          forceKN: f.forceKN,
          shearKN: f.shearKN,
          overturningKNm: f.overturningKNm,
          eccentricityM: f.eccentricityM,
          torsionKNm: f.torsionKNm,
          theta: theta,
        ),
      );
    }

    if (!thetaKnown) {
      gates.add(
        SeismicGate(
          clause: '8-8-2-2',
          page: 'p.150',
          printed: pickText(
            'θ = P_tot d_r / (V_tot h) لكل الأدوار',
            'θ = P_tot d_r / (V_tot h) for every storey',
          ),
          message:
              pickText(
            'الإزاحة المرنة لكل دور (d_e) مش مدخلة، فـθ مش محسوب. '
              'الحد ده هو اللي بيقول إذا كان المنشأ مسموح أصلاً (θ > 0.30 ممنوع)، '
              'ومفيش قص قاعدي بيتسلّم من غير θ.',
            'The elastic displacement of each storey (d_e) is not entered, so θ is not computed. This limit is what says whether the structure is permitted at all (θ > 0.30 is not), and no base shear is handed over without θ.',
          ),
          codeRefusal: false,
        ),
      );
      return stop(SeismicStatus.incomplete);
    }

    final band = thetaBand(thetaMax);
    if (band == ThetaBand.notPermitted) {
      gates.add(
        SeismicGate(
          clause: '8-8-2-2',
          page: 'p.151',
          printed: pickText(
            'غير مسموح أن يزيد المعامل θ عن 0.30',
            'The factor θ may not exceed 0.30',
          ),
          message: pickText(
            'θ = ${_n(thetaMax, 3)} > 0.30 — المنشأ غير مسموح بالكود. '
                'محتاج تقوية أو إعادة تصميم، ومفيش قوى زلزالية بتتسلّم من الحالة دي.',
            'θ = ${_n(thetaMax, 3)} > 0.30 - the structure is not permitted by '
                'the code. It needs strengthening or a redesign, and no '
                'seismic force is handed over from this state.',
          ),
        ),
      );
      return stop(SeismicStatus.refused);
    }
    if (band == ThetaBand.pDeltaAnalysis) {
      gates.add(
        SeismicGate(
          clause: '8-8-2-2',
          page: 'p.151',
          printed: pickText(
            'في حالة 0.20 < θ ≤ 0.30 يجب التحليل بطريقة (P-Δ)',
            'For 0.20 < θ ≤ 0.30 the analysis has to be a (P-Δ) one',
          ),
          message:
              pickText(
            'θ = ${_n(thetaMax, 3)} > 0.20 في الدور $thetaLevel — الكود بيطلب '
              'تحليل (P-Δ) كامل، والمعامل التقريبي 1/(1−θ) مسموح للنطاق '
              '0.10–0.20 بس. المطلوب لتحليل P-Δ: تحليل إزاحات من الدرجة التانية '
              'على نفس النموذج بقساوة القطاعات المشروخة (8-7-1 p.134: أعمدة '
              '${kColumnStiffnessFactor.toStringAsFixed(2)} · كمرات '
              '${kBeamStiffnessFactor.toStringAsFixed(2)} · بلاطات '
              '${kSlabStiffnessFactor.toStringAsFixed(2)} من العطالة الكلية، ومن '
              'غير تخفيض في مساحة القطاع)، بالأحمال الرأسية P_tot والقوى الأفقية '
              'من 8-7-3، ويتكرر '
              'لحد ما الإزاحة d_r تستقر؛ وبعدها يُعاد حساب θ من الإزاحة الجديدة. '
              'الموديول عنده P_tot وV_tot لكل دور، والناقص هو الإزاحة من '
              'الدرجة التانية — مش المعامل.',
            'θ = ${_n(thetaMax, 3)} > 0.20 at storey $thetaLevel - the code asks for a full (P-Δ) analysis, and the approximate factor 1/(1−θ) is allowed only in the 0.10-0.20 band. What a P-Δ analysis needs: a second-order displacement analysis on the same model with cracked-section stiffness (8-7-1 p.134: columns ${kColumnStiffnessFactor.toStringAsFixed(2)} · beams ${kBeamStiffnessFactor.toStringAsFixed(2)} · slabs ${kSlabStiffnessFactor.toStringAsFixed(2)} of the gross inertia, with no reduction of the section area), under the vertical loads P_tot and the horizontal forces of 8-7-3, repeated until the displacement d_r settles; θ is then recomputed from the new displacement. The module has P_tot and V_tot per storey, and what is missing is the second-order displacement - not the factor.',
          ),
          codeRefusal: false,
        ),
      );
      return stop(SeismicStatus.refused);
    }

    final amplification = band == ThetaBand.amplify
        ? 1.0 / (1.0 - thetaMax)
        : 1.0;
    if (band == ThetaBand.amplify) {
      notes.add(
        pickText(
            'θ = ${_n(thetaMax, 3)} في نطاق 0.10–0.20 = كل قوى الزلزال مضروبة في '
        '1/(1−θ) = ${_n(amplification, 3)} (8-8-2-2 بند 3 p.151). '
        'المعامل نفسه مدى من 1.11 لـ1.25 حسب θ، فبيتحسب بالـθ الفعلي مش برقم ثابت.',
            'θ = ${_n(thetaMax, 3)} is inside 0.10-0.20, so every seismic force is multiplied by 1/(1−θ) = ${_n(amplification, 3)} (8-8-2-2 item 3 p.151). The factor itself runs from 1.11 to 1.25 with θ, so it is computed from the actual θ and not from a fixed number.',
          ),
      );
    }

    // 8-7-4 item 1 p.146: d_s must not be less than the elastic displacement
    // of 8-4-2-2. Here d_s = 0.7 R d_e, so the ratio is 0.7 R at every storey
    // and the floor is met whenever R is above 1.43 - and every R in table
    // (8-8) is. It is printed anyway, with the ratio, because a floor a man
    // cannot see is a floor he cannot tell was considered; and it is printed as
    // a statement rather than a check, because a check that cannot fail is
    // worse than no check at all.
    if (i.storeys.any((s) => (s.elasticDriftM ?? 0) > 0)) {
      final ratio = 0.7 * r;
      notes.add(
        pickText(
            '8-7-4 بند 1 p.146: d_s = 0.7 R d_e = ${_n(ratio, 3)} × d_e، فالحد '
        '«d_s مش أقل من الإزاحة المرنة» ${ratio >= 1.0 ? "متحقق ومش حاكم" : "مرفوض"} '
        '— والنسبة ثابتة عند R = ${_n(r, 2)} مهما كانت الإزاحة، فمفيش فحص '
        'بيفشل هنا؛ اللي بيفشل هو R نفسه لو نزل تحت 1.43، وده مش من جدول 8-8.',
            '8-7-4 item 1 p.146: d_s = 0.7 R d_e = ${_n(ratio, 3)} x d_e, so the limit \\"d_s is not less than the elastic displacement\\" ${ratio >= 1.0 ? "is met and does not govern" : "is refused"} - and the ratio is fixed at R = ${_n(r, 2)} whatever the displacement, so no check fails here; what fails is R itself if it drops under 1.43, and that is not from table 8-8.',
          ),
      );
    }
    // 8-7-4 item 3 p.146: displacements from a multi-modal or time-history
    // analysis must not be less than 85 % of the equivalent static method's.
    // This module performs neither, so the floor has nothing to compare and
    // says so by name rather than being left out.
    notes.add(
      pickText(
            '8-7-4 بند 3 p.146: أرضية 85٪ من طريقة الحمل الاستاتيكي المكافئ مش '
      'مفحوصة — البند بيخص تحليل مركب أو زمني، والموديول ده مابيعملهمش '
      '(8-7-3-3 و8-4-3 بيترفضوا بالاسم).',
            '8-7-4 item 3 p.146: the 85% floor of the equivalent static method is not checked - the item belongs to a multimodal or a time history analysis, and this module does neither (8-7-3-3 and 8-4-3 are refused by name).',
          ),
    );

    final designBase = baseShear * amplification;
    final designForces = [
      for (final f in withTheta)
        SeismicStoreyForce(
          level: f.level,
          heightM: f.heightM,
          zM: f.zM,
          weightKN: f.weightKN,
          forceKN: f.forceKN * amplification,
          shearKN: f.shearKN * amplification,
          overturningKNm: f.overturningKNm * amplification,
          eccentricityM: f.eccentricityM,
          torsionKNm: f.torsionKNm == null
              ? null
              : f.torsionKNm! * amplification,
          theta: f.theta,
        ),
    ];

    // 10 — the drift limit, 8-8-3-2 p.153: d_r nu ≤ 0.0050 h for brittle
    // adjacent elements, 0.0075 h for ductile ones, 0.010 h for those fixed so
    // they cannot interact. nu is the same importance group as gamma_I (table
    // 8-10 p.154). The kind is asked, never assumed: the strictest limit is the
    // one a masonry building needs and it is the one a default drops.
    final driftKind = i.driftElements;
    final driftLimitRatio = driftKind?.ratio;
    var worstDrift = 0.0;
    var worstHeight = 0.0;
    for (var k = 0; k < i.storeys.length; k++) {
      final d = drifts[k];
      if (d == null) continue;
      final ratio = d * nu;
      if (ratio > worstDrift) {
        worstDrift = ratio;
        worstHeight = i.storeys[k].heightM;
      }
    }
    if (worstHeight > 0 && driftLimitRatio != null) {
      checks.add(
        SeismicCheck(
          key: 'drift',
          text:
              pickText(
            'الحركة النسبية d_r ν = ${_n(worstDrift * 1000, 2)} مم في دور '
              'ارتفاعه ${_n(worstHeight, 2)} م — الحد '
              '${_n(driftLimitRatio * worstHeight * 1000, 2)} مم '
              '(8-8-3-2 ص153 · العناصر غير الإنشائية ${_n(driftLimitRatio * 1000, 1)} × 10⁻³ h '
              '· ν = ${_n(nu, 2)} من جدول 8-10)',
            'The relative drift d_r ν = ${_n(worstDrift * 1000, 2)} mm at a storey ${_n(worstHeight, 2)} m high - the limit is ${_n(driftLimitRatio * worstHeight * 1000, 2)} mm (8-8-3-2 p.153 · non-structural elements ${_n(driftLimitRatio * 1000, 1)} × 10⁻³ h · ν = ${_n(nu, 2)} from table 8-10)',
          ),
          clause: '8-8-3-2',
          page: 'p.153',
          value: worstDrift,
          limit: driftLimitRatio * worstHeight,
        ),
      );
    } else if (worstHeight > 0) {
      // A missing kind is not the middle limit. The three limits differ by a
      // factor of two, and the one a building of unreinforced masonry needs is
      // the one a default would not pick.
      notes.add(
        pickText(
            'حد الحركة النسبية مش محسوب: نوع العناصر غير الإنشائية مش مدخل. '
        '8-8-3-2 ص153 بيدي تلات حدود — 0.0050 h للقصفة الملاصقة، 0.0075 h '
        'للمطاولة، 0.010 h للمثبتة — والحد الأقل هو اللي بيحكم مبنى فيه طوب '
        'غير مسلح. الحركة المحسوبة ${_n(worstDrift * 1000, 2)} مم، ومفيش حد '
        'افتراضي هنا.',
            'The drift limit is not computed: the type of non-structural elements is not entered. 8-8-3-2 p.153 gives three limits - 0.0050 h for brittle finishes, 0.0075 h for ductile ones, 0.010 h for elements fixed to the frame - and the lowest governs a building with unreinforced masonry. The computed drift is ${_n(worstDrift * 1000, 2)} mm, and there is no default limit here.',
          ),
      );
    }

    // 11 — the foundation's R, 8-8-2-6 p.152: 60% of the structure's, never
    // below 1.0. Piles take 1.0. Applying the structure's R to the foundation
    // is the silent error that leaves the footing 40% short.
    //
    // The two numbers come from the clause's own functions rather than being
    // written here a second time: the untied-footing exception and the pile
    // cases exist in them, and a copy in the report is a copy that stops
    // matching. The footing is taken as tied and the pile as having no
    // declared plastic hinges, because the screen asks neither question yet -
    // and those two defaults are named below rather than left implicit.
    final foundationR = SeismicActions.foundationResponseFactor(structureR: r);
    final pileR = SeismicActions.pileResponseFactor();

    // 12 — overturning and sliding, 8-8-2-4 p.151, under the 8-5 combinations:
    // the destabilising case is 0.90 D + S (203 eq 3-9 p.3-4), so the resisting
    // weight is 0.90 of the dead load and no live load.
    StabilityCheck? stability;
    final b = i.planWidthM;
    if (b == null) {
      notes.add(
        pickText(
            'الانقلاب والانزلاق مش محسوبين: بعد المسقط في اتجاه القوة (B) مش مدخل. '
        'البند 8-8-2-4 p.151 بيطلب الفحصين تحت تركيبات 8-5، فده نقص في المخرجات مش نجاح.',
            'Overturning and sliding are not computed: the plan dimension in the direction of the force (B) is not entered. Clause 8-8-2-4 p.151 asks for both checks under the 8-5 combinations, so this is a gap in the output and not a pass.',
          ),
      );
    } else {
      final deadTotal = i.storeys.fold<double>(0, (s, e) => s + e.deadKN);
      final nStab = 0.90 * deadTotal;
      final otm = designForces.fold<double>(0, (s, f) => s + f.overturningKNm);
      final rm = nStab * b / 2.0;
      final sliding = designBase;
      final friction = i.frictionCoefficient == null
          ? 0.0
          : i.frictionCoefficient! * nStab;
      stability = StabilityCheck(
        overturningKNm: otm,
        resistingKNm: rm,
        overturningFactor: otm == 0 ? double.infinity : rm / otm,
        requiredOverturning: i.requiredOverturningFactor,
        slidingKN: sliding,
        frictionKN: friction,
        slidingFactor: sliding == 0 ? double.infinity : friction / sliding,
        requiredSliding: i.requiredSlidingFactor,
      );
      if (i.frictionCoefficient == null) {
        notes.add(
          pickText(
            'الانزلاق محسوب بقوة احتكاك صفر: معامل الاحتكاك مش مدخل. '
          'البند بيطلب الفحص ومابيديش معامل، فالمعامل مدخل المستخدم مش افتراض.',
            'Sliding is computed with a friction force of zero: the friction coefficient is not entered. The clause asks for the check and gives no coefficient, so the coefficient is the user\'s input and not an assumption.',
          ),
        );
      }
      final ro = stability.requiredOverturning;
      if (ro != null) {
        checks.add(
          SeismicCheck(
            key: 'overturning',
            text:
                pickText(
            'الانقلاب: عزم القلب ${_n(otm, 1)} ك.ن.م مقابل مقاومة '
                '${_n(rm, 1)} ك.ن.م (0.90D + S) = معامل ${_n(stability.overturningFactor, 2)} '
                'والحد ${_n(ro, 2)} (8-8-2-4 p.151)',
            'Overturning: the overturning moment ${_n(otm, 1)} kN·m against a resistance of ${_n(rm, 1)} kN·m (0.90D + S) gives a factor of ${_n(stability.overturningFactor, 2)} against a limit of ${_n(ro, 2)} (8-8-2-4 p.151)',
          ),
            clause: '8-8-2-4',
            page: 'p.151',
            value: ro == 0 ? 0 : stability.overturningFactor,
            limit: ro,
            atLeast: true,
          ),
        );
      }
      final rs = stability.requiredSliding;
      if (rs != null && i.frictionCoefficient != null) {
        checks.add(
          SeismicCheck(
            key: 'sliding',
            text:
                pickText(
            'الانزلاق: قوة أفقية ${_n(sliding, 1)} ك.ن مقابل احتكاك '
                '${_n(friction, 1)} ك.ن (μ = ${_n(i.frictionCoefficient!, 2)}) '
                '= معامل ${_n(stability.slidingFactor, 2)} والحد ${_n(rs, 2)} '
                '(8-8-2-4 p.151)',
            'Sliding: a horizontal force of ${_n(sliding, 1)} kN against friction of ${_n(friction, 1)} kN (μ = ${_n(i.frictionCoefficient!, 2)}) gives a factor of ${_n(stability.slidingFactor, 2)} against a limit of ${_n(rs, 2)}',
          ),
            clause: '8-8-2-4',
            page: 'p.151',
            value: rs == 0 ? 0 : stability.slidingFactor,
            limit: rs,
            atLeast: true,
          ),
        );
      }
    }

    final profile = i.soilLayers;
    final v30 = profile == null ? null : vs30(profile);
    if (v30 != null) {
      steps.add(
        SeismicStep(
          'vs30',
          pickText(
            'V_S,30 = H_s / Σ(h_i/V_i) = ${_n(v30, 1)} م/ث على '
                '${profile!.length} طبقة (8-1 p.116)'
                '${profile.last.isRock ? " · الطبقة الأخيرة صخرية: خمسة أمتار منها بس محسوبة" : ""}',
            'V_S,30 = H_s / Σ(h_i/V_i) = ${_n(v30, 1)} m/s over '
                '${profile!.length} layers (8-1 p.116)'
                '${profile.last.isRock ? " · the last layer is rock: only five metres of it are counted" : ""}',
          ),
        ),
      );
    } else if (profile != null) {
      notes.add(
        pickText(
            'طبقات التربة مدخلة لكن V_S,30 مش محسوب: فيه طبقة سمكها صفر أو سرعة '
        'قصها صفر، والقسمة عليها مالهاش معنى (8-1 p.116).',
            'The soil layers are entered but V_S,30 is not computed: a layer has zero thickness or zero shear velocity, and dividing by it means nothing (8-1 p.116).',
          ),
      );
    }
    steps.add(
      SeismicStep(
        'spectrum',
        pickText(
          'S = ${_n(factors.s, 3)} · T_B = ${_n(factors.tb, 2)} · '
              'T_C = ${_n(factors.tc, 2)} · T_D = ${_n(factors.td, 2)} — '
              'النوع (${type == SpectralType.type1 ? "1" : "2"}) وفئة '
              '${soil.name.toUpperCase()} (جدول 8-3 p.123)',
          'S = ${_n(factors.s, 3)} · T_B = ${_n(factors.tb, 2)} · '
              'T_C = ${_n(factors.tc, 2)} · T_D = ${_n(factors.td, 2)} — '
              'type (${type == SpectralType.type1 ? "1" : "2"}) and soil class '
              '${soil.name.toUpperCase()} (table 8-3 p.123)',
        ),
        clause: '8-4-2-2',
        page: 'p.123',
      ),
    );
    steps.add(
      SeismicStep(
        't1',
        pickText(
            'T₁ = ${_n(t1, 4)} ث — ${i.periodSource == PeriodSource.codeFormula ? "المعادلة (B-1): C_t ${_n(ct, 3)} × H^0.75" : "من التحليل، بسقف 1.2 × (B-1) = ${_n(1.2 * codeT, 4)} ث"} '
            '(ملحق 8-ب p.156)',
            'T₁ = ${_n(t1, 4)} s - ${i.periodSource == PeriodSource.codeFormula ? "equation (B-1)" : "from the analysis"} (annex 8-B p.156)',
          ),
        clause: '8-b-2',
        page: 'p.156',
      ),
    );
    // 8-4-2-2 p.122: the elastic value the design value comes from, printed
    // beside it. The two differ by R and by eta, and a reader who sees only the
    // design value cannot tell how much of the reduction is the system's.
    final elastic = SeismicActions.elasticSd(
      t: t1,
      ag: ag,
      gammaI: gammaI,
      f: factors,
      eta: StructuralMaterial.reinforcedConcrete.eta,
    );
    if (elastic != null) {
      steps.add(
        SeismicStep(
          'se',
          pickText(
            'S_e(T₁) = ${_g(elastic.sd)} — المعادلة (${elastic.branch}) p.122 '
              '· η = ${_n(StructuralMaterial.reinforcedConcrete.eta, 2)} '
              '(جدول 8-4) · والتصميمي S_d = ${_g(sd.sd)} بالمعادلة (${sd.branch})',
            'S_e(T₁) = ${_g(elastic.sd)} - equation (${elastic.branch}) p.122 (table 8-4) · and the design value S_d = ${_g(sd.sd)} by equation (${sd.branch})',
          ),
          clause: '8-4-2-2',
          page: 'p.122',
        ),
      );
    }
    steps.add(
      SeismicStep(
        'sd',
        pickText(
          'S_d(T₁) = ${_g(sd.sd)} — المعادلة (${sd.branch}) p.126'
              '${sd.floorApplied ? " · الأرضية 0.20 a_g γ_I حاكمة (القيمة قبلها ${_g(sd.beforeFloor)})" : ""}',
          'S_d(T₁) = ${_g(sd.sd)} - equation (${sd.branch}) p.126'
              '${sd.floorApplied ? " · the floor of 0.20 a_g γ_I governs (the value before it was ${_g(sd.beforeFloor)})" : ""}',
        ),
        clause: '8-4-2-5',
        page: 'p.126',
      ),
    );
    steps.add(
      SeismicStep(
        'fb',
        pickText(
          'F_b = S_d λ W = ${_g(sd.sd)} × ${_n(lambda, 2)} × ${_n(weight, 1)} = '
              '${_n(baseShear, 2)} ك.ن — من غير قسمة تانية على g (S_d بg) '
              '(8-16 p.136)',
          'F_b = S_d λ W = ${_g(sd.sd)} × ${_n(lambda, 2)} × ${_n(weight, 1)} = '
              '${_n(baseShear, 2)} kN - with no second division by g (S_d '
              'already carries g) (8-16 p.136)',
        ),
        clause: '8-7-3',
        page: 'p.136',
      ),
    );
    final sumForces = forces.fold<double>(0, (s, f) => s + f.forceKN);
    steps.add(
      SeismicStep(
        'distribution',
        pickText(
            'ΣF_i = ${_n(sumForces, 2)} ك.ن وF_b = ${_n(baseShear, 2)} ك.ن — '
            '${(sumForces - baseShear).abs() < 0.01 ? "مطابق" : "غير مطابق"} '
            '(8-18 p.138)',
            'ΣF_i = ${_n(sumForces, 2)} kN and F_b = ${_n(baseShear, 2)} kN - ${(sumForces - baseShear).abs() < 0.01 ? "the same" : "not the same"}',
          ),
        // Eq (8-18) belongs to the distribution clause 8-7-3-2-3, not the
        // torsional one: 8-7-3-2-4 begins on the same printed page with Eq
        // (8-19), and its item 4 (1.2 instead of 0.6) is on 139. Read on
        // printed 138 and 139.
        clause: '8-7-3-2-3',
        page: 'p.138',
      ),
    );
    steps.add(
      SeismicStep(
        'theta',
        pickText(
          'θ = ${_n(thetaMax, 3)} في الدور $thetaLevel — ${switch (band) {
            ThetaBand.neglected => "التأثيرات الثانوية تهمل (θ ≤ 0.10)",
            ThetaBand.amplify => "القوى مضروبة في 1/(1−θ) = ${_n(amplification, 3)}",
            ThetaBand.pDeltaAnalysis => "تحليل (P-Δ) مطلوب",
            ThetaBand.notPermitted => "غير مسموح",
          }} (8-8-2-2 p.150–151)',
          'θ = ${_n(thetaMax, 3)} at storey $thetaLevel - ${switch (band) {
            ThetaBand.neglected => "second-order effects are neglected (θ ≤ 0.10)",
            ThetaBand.amplify =>
              "the forces are multiplied by 1/(1−θ) = ${_n(amplification, 3)}",
            ThetaBand.pDeltaAnalysis => "a (P-Δ) analysis is required",
            ThetaBand.notPermitted => "not permitted",
          }} (8-8-2-2 p.150-151)',
        ),
        clause: '8-8-2-2',
        page: 'p.151',
      ),
    );
    steps.add(
      SeismicStep(
        'foundation_r',
        pickText(
            'R الأساس = max(0.60 × ${_n(r, 2)}, 1.0) = ${_n(foundationR, 2)} '
            '(بافتراض قواعد مربوطة بشدادات؛ القاعدة المنفصلة غير المربوطة 1.0) · '
            'الخوازيق R = ${_n(pileR, 1)} (بافتراض مفيش مفاصل بلاستيكية مصرّح '
            'بها؛ وإلا 2.0 رأسي و1.5 مائل) — 8-8-2-6 p.152',
            'Foundation R = max(0.60 × ${_n(r, 2)}, 1.0) = ${_n(foundationR, 2)} (assuming footings tied by tie beams; an untied single footing is 1.0) · piles R = ${_n(pileR, 1)} (assuming no plastic hinges are allowed; otherwise 2.0 vertical and 1.5 inclined) - 8-8-2-6 p.152',
          ),
        clause: '8-8-2-6',
        page: 'p.152',
      ),
    );

    final failed = checks.any((c) => !c.pass);
    return SeismicReport(
      status: failed ? SeismicStatus.failed : SeismicStatus.computed,
      gates: gates,
      steps: steps,
      notes: notes,
      checks: checks,
      values: SeismicValues(
        zone: entry?.zone ?? '—',
        agG: ag,
        agFloored: agFloored,
        type: type,
        altTypeSdG: altSd,
        soil: soil,
        factors: factors,
        gammaI: gammaI,
        nu: nu,
        r: r,
        ct: ct,
        periodS: t1,
        periodIsCodeFormula: i.periodSource == PeriodSource.codeFormula,
        sdG: sd.sd,
        spectrumBranch: sd.branch,
        floorApplied: sd.floorApplied,
        lambda: lambda,
        weightKN: weight,
        baseShearKN: baseShear,
        forces: withTheta,
        thetaMax: thetaMax,
        thetaLevel: thetaLevel,
        thetaBand: band,
        amplification: band == ThetaBand.amplify ? amplification : null,
        designBaseShearKN: designBase,
        designForces: designForces,
        foundationR: foundationR,
        pileR: pileR,
        stability: stability,
        topDesignDriftM: worstHeight == 0 ? null : worstDrift,
        driftLimitM: worstHeight == 0 || driftLimitRatio == null
            ? null
            : driftLimitRatio * worstHeight,
      ),
    );
  }
}

/// The four bands of 8-8-2-2 pp.150-151. The boundaries are the print's: 0.10
/// and 0.20 belong to the band below them ("0.10 ≤ θ ≤ 0.20"), 0.30 is the
/// last permitted value ("not permitted that θ exceeds 0.30").
ThetaBand thetaBand(double theta) {
  if (theta <= 0.10) return ThetaBand.neglected;
  if (theta <= 0.20) return ThetaBand.amplify;
  if (theta <= 0.30) return ThetaBand.pDeltaAnalysis;
  return ThetaBand.notPermitted;
}

/// The seismic combination of 203 (3-5) p.3-3, with the floor of (3-1) that
/// makes a lower combination inadmissible however right its arithmetic is.
class SeismicCombination {
  const SeismicCombination({
    required this.ultimate,
    required this.gravityFloor,
    required this.floorGoverns,
    required this.stability,
  });

  /// U = 1.12 D + alpha L + S.
  final double ultimate;

  /// 1.40 D + 1.60 L, eq (3-1) p.3-2: U is not allowed below it.
  final double gravityFloor;
  final bool floorGoverns;

  /// 0.90 D + S, eq (3-9) p.3-4, where the permanent load stabilises.
  final double stability;

  double get design => floorGoverns ? gravityFloor : ultimate;
}

/// Stage 5 and the combinations: the element actions, the frame type, the
/// joint's capacity and the two directions.
extension SeismicElements on SeismicActions {
  /// 203 (3-5) p.3-3. alpha is asked, never defaulted: 0.25 on a hospital
  /// halves the live load in the seismic combination. A missing use returns
  /// null - there is no combination without alpha.
  static SeismicCombination? combination({
    required double deadKN,
    required double liveKN,
    required double seismicKN,
    required BuildingUse? use,
  }) {
    if (use == null) return null;
    final a = SeismicActions.alphaFactor(use);
    final u = 1.12 * deadKN + a * liveKN + seismicKN;
    final floor = 1.40 * deadKN + 1.60 * liveKN;
    return SeismicCombination(
      ultimate: u,
      gravityFloor: floor,
      floorGoverns: u < floor,
      stability: 0.90 * deadKN + seismicKN,
    );
  }

  /// ECP 203 §3-2-1-1 (ب) item 4, p. 3-3, Eq [3-4] U = 0.8 (1.40 D.L. +
  /// 1.6 L.L. + 1.6 W.L.) against Eq [3-5] U = 1.12 D.L. + α L.L. + S, closing
  /// «ولا يجوز الجمع بين حالتي أحمال الرياح والزلازل»: wind and earthquake are
  /// never added, and the larger of the two governs.
  ///
  /// That is the second half of the clause only. The same clause keeps U from
  /// falling below Eq (3-1), 1.40 D.L. + 1.60 L.L., and [combination] carries
  /// that floor: a design that satisfies this rule can still sit under the
  /// minimum, and then the floor governs.
  ///
  /// α is the use's own and is asked, never defaulted: 0.25 residential, 0.50
  /// public and commercial, 1.00 silos, tanks and structures under
  /// long-duration live load. A residential α on a commercial building is a
  /// quiet underestimate of the seismic term.
  static double governingLateral({
    required double seismicKN,
    required double windKN,
  }) => math.max(seismicKN, windKN);

  /// ECP 201 8-7-3-5-1 p.143 against figure 8-4 p.144. A different subject from
  /// the wind-versus-seismic rule above, and the two are easy to confuse: this
  /// one combines the two horizontal components with each other (E_T =
  /// √(E²Fx + E²Fy), or E_Fx + 0.30 E_Fy), it does not choose between wind and
  /// earthquake. The clause makes SRSS primary and 100% + 0.30 the
  /// alternative, the figure names 100% + 0.30 the general case. Both are
  /// carried and the larger governs, so the choice between two prints cannot
  /// quietly lower a force.
  static ({double combined, double srss, double thirtyPercent, String governs})
  combineDirections({required double xKN, required double yKN}) {
    final srss = math.sqrt(xKN * xKN + yKN * yKN);
    final thirty = math.max(xKN + 0.30 * yKN, 0.30 * xKN + yKN);
    return (
      combined: math.max(srss, thirty),
      srss: srss,
      thirtyPercent: thirty,
      governs: srss >= thirty
          ? 'SRSS (8-7-3-5-1)'
          : pickText('100٪ + 0.30 (شكل 8-4)', '100% + 0.30 (figure 8-4)'),
    );
  }

  /// 8-7-3-5-2 item 2 p.145: the three components combined, excluding
  /// load-bearing brick walls:
  ///
  ///   E_Fx + 0.30 E_Fy + 0.30 E_Fz
  ///   0.30 E_Fx + E_Fy + 0.30 E_Fz
  ///   0.30 E_Fx + 0.30 E_Fy + E_Fz
  ///
  /// and each component takes the sign of the larger effect. The three cases
  /// are carried and the largest governs, because a combination that is dropped
  /// is a force the member is not designed for. The vertical component enters
  /// only where 8-7-3-5-2 item 1 applies - passing a zero here is a decision,
  /// not a default, and [verticalApplies] records which it was.
  static ({
    double combined,
    double caseX,
    double caseY,
    double caseZ,
    String governs,
    bool verticalApplies,
  })
  combineWithVertical({
    required double xKN,
    required double yKN,
    required double zKN,
    required bool verticalApplies,
  }) {
    if (!verticalApplies) {
      final two = combineDirections(xKN: xKN, yKN: yKN);
      return (
        combined: two.combined,
        caseX: xKN + 0.30 * yKN,
        caseY: 0.30 * xKN + yKN,
        caseZ: 0,
        governs: two.governs,
        verticalApplies: false,
      );
    }
    final cx = xKN + 0.30 * yKN + 0.30 * zKN;
    final cy = 0.30 * xKN + yKN + 0.30 * zKN;
    final cz = 0.30 * xKN + 0.30 * yKN + zKN;
    final m = math.max(cx, math.max(cy, cz));
    return (
      combined: m,
      caseX: cx,
      caseY: cy,
      caseZ: cz,
      governs: m == cx
          ? 'E_Fx + 0.30 E_Fy + 0.30 E_Fz (8-7-3-5-2)'
          : m == cy
          ? '0.30 E_Fx + E_Fy + 0.30 E_Fz (8-7-3-5-2)'
          : '0.30 E_Fx + 0.30 E_Fy + E_Fz (8-7-3-5-2)',
      verticalApplies: true,
    );
  }

  /// 8-7-3-2-4 p.139, eq (8-20): the torsional amplification, 0.6 or 1.2 of
  /// x/L_e. The 1.2 is for the two-directions-modelled-separately case.
  static double torsionalAmplification({
    required double xM,
    required double leM,
    bool separateModels = false,
  }) {
    if (leM <= 0) return 1.0;
    final k = separateModels ? 1.2 : 0.6;
    return 1.0 + k * (xM / leM);
  }

  /// 8-8-2-6 p.152: 60% of the structure's R, never below 1.0; an isolated
  /// footing with no tie beams is 1.0; a pile is 1.0, or 2.0 vertical and 1.5
  /// inclined where plastic hinges at the caps are detailed for.
  static double foundationResponseFactor({
    required double structureR,
    bool tiedByTieBeams = true,
  }) {
    if (!tiedByTieBeams) return 1.0;
    return math.max(0.60 * structureR, 1.0);
  }

  /// Piles: 1.0 by the clause; 2.0 vertical and 1.5 inclined only where the
  /// plastic hinges at the caps are detailed as the clause requires, and that
  /// is a declaration the user makes, not a default.
  static double pileResponseFactor({
    bool plasticHingesAtCaps = false,
    bool inclined = false,
  }) {
    if (!plasticHingesAtCaps) return 1.0;
    return inclined ? 1.5 : 2.0;
  }

  /// 6-8-2-3-2 item c, printed p.6-87: where N > 0.04 A_g f_cu the column
  /// moments at a joint must be at least 1.2 times the beams'. Below that
  /// compression the clause does not ask for it, and a check that is not asked
  /// is not a pass.
  ///
  /// A_g is the gross area the page prints. A_c, the concrete area, is smaller
  /// wherever the section is hollow, and a smaller area puts the threshold
  /// lower: the check would then fire on a column the clause does not send to
  /// it. The name is the guard.
  static JointCapacity? jointCapacity({
    required List<double>? beamCapacitiesKNm,
    required double? sumColumnCapacitiesKNm,
    required double? axialKN,
    required double? grossAreaMm2,
    required double? fcu,
  }) {
    if (beamCapacitiesKNm == null || beamCapacitiesKNm.isEmpty) return null;
    if (sumColumnCapacitiesKNm == null) return null;
    if (axialKN == null || grossAreaMm2 == null || fcu == null) return null;
    final ratio = axialKN * 1000.0 / (grossAreaMm2 * fcu);
    final sumBeam = beamCapacitiesKNm.fold<double>(0, (a, b) => a + b);
    return JointCapacity(
      sumBeamKNm: sumBeam,
      sumColumnKNm: sumColumnCapacitiesKNm,
      requiredColumnKNm: 1.2 * sumBeam,
      compressionRatio: ratio,
      required: ratio > 0.04,
    );
  }
}

/// The zone cell as the page prints it: the stored '3,2' is «3،2» on p.119,
/// and a note that quotes the table quotes what the table prints.
String _zoneCell(String zone) => zone
    .replaceAllMapped(RegExp(r'[0-9]'), (m) => '0123456789'[int.parse(m[0]!)])
    .replaceAll(',', '،');

String _n(double v, int d) => v.toStringAsFixed(d);

String _g(double v) => '${v.toStringAsFixed(4)} g';

// The percent sign is Latin: the app prints western digits, and an Arabic
// percent sign beside them is a second alphabet in one number.
String _pct(double v) => '${(v * 100).toStringAsFixed(1)}%';
