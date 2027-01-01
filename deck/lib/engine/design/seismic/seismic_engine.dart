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

import '../../input/tools/seismic_zones.dart';
import './seismic_detailing.dart';
import './seismic_gates.dart';
import '../../input/project/seismic_inputs.dart';
import '../../../l10n/l10n.dart';

export '../../input/project/seismic_inputs.dart';

/// The sentences this file builds for a plate to print later, as dictionary
/// keys: the English is the key and the Arabic is the page's, so the row that
/// stores both sides asks [arf] and [enf] and neither language is frozen into
/// the other's slot.
const String kMissingInputText =
    'Missing input: {0} — no number is computed without it.';
const String kDriftText =
    'The relative drift d_r ν = {0} mm at a storey {1} m high — the limit is '
    '{2} mm (8-8-3-2 p.154 · ν = {3} from table 8-10)';
const String kOverturningText =
    'Overturning: the moment {0} kN·m against a resistance of {1} kN·m '
    '(0.90D + S) = a factor of {2} against the limit {3}. The factor is the '
    "project's input: 8-8-2-4 p.151 asks for the check and prints no factor.";
const String kLambdaStep =
    'λ = {0} — T1 {1} s {2} 2T_C = {3} s and the storey count {4} '
    '(8-7-3-2-2 p.137) [claim: not a transcribed reading — the page was '
    'visited, the text was not copied]';
const String kSimplifiedRefused =
    'T1 = {0} s > 4T_C = {1} s and > 2.0 s — the simplified method is refused, '
    'and the multimode analysis it asks for (8-7-3-3 p.139) is not implemented '
    'here. [claim: not a transcribed reading — the page was visited, the text '
    'was not copied]';
const String kIrregularRefused =
    'The building is irregular — the simplified method is refused by the text, '
    'and the multimode analysis it puts in its place (8-7-3-3 p.139) is not '
    'implemented here. No base shear, no distribution and no displacement come '
    'out of this module. [claim: not a transcribed reading — the page was '
    'visited, the text was not copied]';
const String kSpectrumStep =
    'S = {0} · T_B = {1} · T_C = {2} · T_D = {3} — type ({4}) and soil class {5} '
    '(table 8-3 p.123)';
const String kDistributionStep =
    'ΣF_i = {0} kN and F_b = {1} kN — {2} (8-18 p.138)';
const String kFoundationRStep =
    'R of the foundation = max(0.60 × {0}, 1.0) = {1} · R of the piles = {2} '
    '(8-8-2-6 p.152)';
const String kZoneStep =
    'Zone {0} → a_g = {1}{2} — table (8-2-a) p.116';
const String kZoneFloorNote =
    ' (floor, 8-4-2-1-4 p.120: a_g is not below 0.15) [claim: not a transcribed '
    'reading — the page was visited, the text was not copied]';
const String kSlidingText =
    'Sliding: the horizontal force {0} kN against a friction of {1} kN '
    '(μ = {2}) = a factor of {3} against the limit {4} (8-8-2-4 p.151)';

/// The note printed when the vertical component cannot be formed, in English.
/// The Arabic is the dictionary's, under this same sentence as its key: an
/// engine that prints one language is an engine no other language can use.
const String _stabilityFallbackEn =
    'Overturning and sliding are computed on 0.90D alone: the vertical '
    'component was not formed (no spectrum type or no ground acceleration). '
    '8-8-2-4 p.151 asks for 0.90D - E_v, and the number here is higher than '
    'that one.';

class SeismicGate {
  const SeismicGate({
    required this.key,
    required this.clause,
    required this.page,
    required this.printed,
    required this.message,
    this.printedEn,
    this.messageEn,
    this.codeRefusal = true,
  });

  /// The gate's own name, from `seismic_gates.dart`. The page prints the whole
  /// register and marks the row the run stopped on by this key; without it the
  /// page could only print the one gate that fired and a count.
  final String key;

  /// The same two lines in English, written beside the Arabic rather than
  /// translated when the gate is drawn: an English page that printed the Arabic
  /// message printed a paragraph it could not read.
  final String? printedEn;
  final String? messageEn;

  String printedIn({required bool arabic}) =>
      arabic ? printed : (printedEn ?? printed);

  /// True when the clause this gate stands on was visited and its text was
  /// never copied off the page.
  bool get claimOnly =>
      message.contains(kClaimMarker) ||
      (messageEn?.contains(kClaimMarker) ?? false);

  /// The message as the page prints it: the claim marker is a state and is
  /// shown beside the clause, never inside the sentence.
  String messageIn({required bool arabic}) =>
      (arabic ? message : (messageEn ?? message))
          .replaceAll(kClaimMarker, '')
          .trim();

  /// The clause as the print numbers it.
  final String clause;
  final String page;

  /// The clause and the page as one line, and nothing at all when there is no
  /// clause to point at. A gate may refuse without a number - an unread citation
  /// is worse than none - and a bare ' · ' is not a source.
  String get source {
    final parts = clause.split(' ');
    final hasCode = parts.length > 1 && int.tryParse(parts.first) != null;
    final code = hasCode ? 'ECP ${parts.first}' : '';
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

/// The gate a key names, read from the one register the page prints.
///
/// The clause, the page and the line the code prints come from
/// `seismic_gates.dart`, so the run and the page cannot disagree about them. A
/// site supplies only what is about this run: the message with its numbers, and
/// the printed line where the line itself is the input that is missing.
SeismicGate seismicGate(
  String key, {
  String? printed,
  String? printedEn,
  String? message,
  String? messageEn,
}) {
  final SeismicGateSpec? spec = seismicGateSpecOf(key);
  if (spec == null) {
    // A key with no row is a programming error, and it is loud: a gate the page
    // cannot print is a gate the reader never sees.
    throw StateError('no seismic gate is registered under \'$key\'');
  }
  // The register holds the printed line as the dictionary's English key: the
  // Arabic is the page's, and this file carries none of it.
  final String line = printed ?? spec.printed;
  return SeismicGate(
    key: key,
    clause: spec.clause,
    page: spec.page,
    printed: line,
    printedEn: printedEn ?? line,
    message: message ?? '',
    messageEn: messageEn ?? message ?? '',
    codeRefusal: spec.codeRefusal,
  );
}

/// The words the engine used to carry inside a sentence whose clause was
/// visited but whose text was never copied off the page.
///
/// It is a state, not a sentence: the page prints it as a badge beside the
/// clause and the page, and the sentence it belongs to does not carry it. A
/// reader who saw it inline read an English editorial note inside an Arabic
/// line - the same leak as a storage key printed on a card.
const String kClaimMarker =
    '[claim: not a transcribed reading — the page was visited, the text was '
    'not copied]';

/// One note of the run, in the two languages it is printed in.
///
/// The notes were plain strings, and half of them were written in Arabic and
/// half in English, so neither reader got a page in his own language. The twin
/// is written beside the sentence, never translated at render time.
class SeismicNote {
  const SeismicNote(this.ar, {this.en});

  final String ar;
  final String? en;

  String textIn({required bool arabic}) => arabic ? ar : (en ?? ar);

  @override
  String toString() => ar;
}

/// One step of the trace, so a report can show how a number was made.
class SeismicStep {
  const SeismicStep(
    this.key,
    this.text, {
    this.textEn,
    this.clause,
    this.page,
    this.computed = true,
  });

  final String key;
  final String text;

  /// The same step in English, written beside the Arabic: a step is printed on
  /// the page, and an English reader got an Arabic paragraph where the numbers
  /// were the only thing he could read.
  final String? textEn;

  /// True when the clause behind this step was visited and its text was never
  /// copied off the page: the number is a claim, not a reading.
  bool get claimOnly =>
      text.contains(kClaimMarker) || (textEn?.contains(kClaimMarker) ?? false);

  /// The sentence as the page prints it: the claim marker is a state and is
  /// shown beside the clause, never inside the line the engineer reads.
  String textIn({required bool arabic}) =>
      (arabic ? text : (textEn ?? text)).replaceAll(kClaimMarker, '').trim();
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
    required this.momentAboutBaseKNm,
    required this.eccentricityXM,
    required this.eccentricityYM,
    required this.torsionXKNm,
    required this.torsionYKNm,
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

  /// F_i z_i: the moment of this storey's force about the base, one storey's
  /// own contribution. It is not the building's overturning moment; that is the
  /// sum of these, [StabilityCheck.overturningKNm].
  final double momentAboutBaseKNm;

  /// e_ai = 0.05 L_i (eq 8-15 p.135) for a force in X, or null when the plan
  /// dimension was not entered. Null, not zero: an eccentricity of zero is a
  /// symmetric building, and a building whose dimension nobody entered is not
  /// symmetric - it is unasked.
  ///
  /// L_i is «بعد الدور المتعامد على اتجاه حساب أحمال الزلازل» - the dimension
  /// PERPENDICULAR to the direction the force is computed in. A force in X acts
  /// across the plan's width, so L for X is the width and L for Y is the
  /// length. One number for both was a quantity serving two, which is safe
  /// only while the length is the larger of the two.
  final double? eccentricityXM;
  final double? eccentricityYM;

  /// M_ti = e_ai F_i (eq 8-19 p.138), one per direction, null with its
  /// eccentricity.
  final double? torsionXKNm;
  final double? torsionYKNm;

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
    required this.axialGravityKN,
    required this.verticalForceKN,
    required this.axialMinKN,
  });

  /// 0.90 D alone: the number this check used before the vertical component was
  /// formed. Kept so the sheet can print what changed instead of replacing a
  /// safety factor silently.
  final double axialGravityKN;

  /// The vertical seismic force E_v at T1, table (8-5) p.124. Null when the
  /// spectrum cannot be formed, and then the check falls back to
  /// [axialGravityKN] and says so.
  final double? verticalForceKN;

  /// The axial the two checks use: 0.90 D - E_v, which is the smallest N and
  /// therefore the worst case for both sliding and overturning.
  final double axialMinKN;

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
    required this.driftReductionFactor,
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
  /// nu of table (8-10): the drift reduction factor that multiplies d_r in the
  /// 8-8-3-2 limit. It is not the live-load mass share psi_EI of table (8-7)
  /// and not eta_v of table (8-4) - three different quantities, three names.
  final double driftReductionFactor;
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
  /// Null when no storey carries the elastic drift θ is read from: the run
  /// still returns its forces, and θ is named as not computed rather than
  /// printed as zero.
  final double? thetaMax;

  /// The storey theta belongs to, 1 for the first above the foundation. The
  /// worst storey is the one the user has to do something about, and it is not
  /// always the roof.
  /// The storey the worst θ belongs to, or null when θ was not computed.
  final int? thetaLevel;
  final ThetaBand? thetaBand;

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
/// One comparison as a single protected run.
///
/// A Latin symbol, a number and a comparison operator inside an Arabic sentence
/// are reordered by the bidi algorithm, and a `≤` inside a right-to-left run
/// renders as its mirror: the row then prints «T ≥ 4» over a code that tests
/// `T > 4` on the other side. The isolate is not cosmetic - it is what keeps
/// the operator meaning what the code means.
String comparisonRun(String left, String op, String right) =>
    '\u2066$left $op $right\u2069';

class SeismicReport {
  const SeismicReport({
    required this.status,
    required this.gates,
    required this.steps,
    required this.notes,
    this.checks = const [],
    this.values,
    this.compared = const <String, String>{},
  });

  final SeismicStatus status;
  final List<SeismicGate> gates;
  final List<SeismicStep> steps;
  final List<SeismicNote> notes;

  /// The checks whose limit the code states: drift, overturning, sliding. A
  /// failed check is why [status] is [SeismicStatus.failed].
  final List<SeismicCheck> checks;
  final SeismicValues? values;

  /// The numbers each gate compared, by gate key, as one isolated run.
  ///
  /// A gate the run went past printed nothing about what it tested, so a green
  /// row sat on a comparison nobody could see. The numbers are recorded here
  /// whether the gate fired or not, and the row prints them in both states.
  final Map<String, String> compared;

  /// True only when the run refused: the code forbids the structure, or an
  /// input the clause demands cannot be read. A run that computed its forces
  /// and left a check unverified is `incomplete`, which is a review and not a
  /// refusal - the two were one word before, and a missing displacement
  /// analysis read as a building the code rejects.
  bool get refused => status == SeismicStatus.refused;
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

  /// Horizontal and near-horizontal cantilevers over 50.0 m, as printed.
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

  /// True where the case turns on a printed number that looks like a
  /// typographical error - the cantilever's 50.0 m. The row says the number and
  /// asks the reader to check it; it does not choose a smaller one.
  final bool reviewNumber;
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
  /// أو أكثر · الكوابيل ... التي تزيد على ٥٠.٠ أمتار · الكمرات سابقة الإجهاد ·
  /// الكمرات الحاملة للأعمدة (للمباني القائمة) · المنشآت المعزولة زلزاليا».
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
      return const VerticalGate(
        applies: false,
        caseName: null,
        reason:
            'البند (5): تحليل إستاتيكي غير خطي، فالبند بيسمح بإهمال المركبة '
            'الرأسية. (العربي المطبوع فيه قلب: «غير إستاتيكي خطى»، والإنجليزي '
            'على نفس السطر بيحسم المعنى.)',
      );
    }
    if (avgOverG != null && avgOverG > 0.25) {
      return const VerticalGate(
        applies: true,
        caseName: VerticalCase.acceleration,
        reason:
            'a_vg أكبر من ⁦0.25g⁩، فالبند (1) بيطلب المركبة الرأسية لكل المنشآت.',
      );
    }
    if (longestSpanM != null && longestSpanM >= 20.0) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.longSpan,
        reason: 'البحر ${longestSpanM.toStringAsFixed(1)} م، والبند بيطلبها '
            'للعناصر ذات بحور 20.0 م أو أكثر.',
      );
    }
    if (longestCantileverM != null && longestCantileverM > 50.0) {
      return VerticalGate(
        applies: true,
        caseName: VerticalCase.cantilever,
        reason: 'الكابولي ${longestCantileverM.toStringAsFixed(1)} م، والبند '
            'بيطلبها للكوابيل اللي تزيد على 50.0 م. الرقم المطبوع 50.0 م — '
            'راجعه.',
        reviewNumber: true,
      );
    }
    if (prestressedBeams == true) {
      return const VerticalGate(
        applies: true,
        caseName: VerticalCase.prestressed,
        reason: 'كمرات سابقة الإجهاد: البند بيطلبها ليها بلا شرط.',
      );
    }
    if (beamsCarryingColumns == true) {
      return const VerticalGate(
        applies: true,
        caseName: VerticalCase.beamCarryingColumn,
        reason: 'كمرات حاملة لأعمدة: البند بيطلبها للمباني القائمة.',
      );
    }
    if (baseIsolated == true) {
      return const VerticalGate(
        applies: true,
        caseName: VerticalCase.baseIsolated,
        reason: 'منشأ معزول زلزاليا: البند بيطلبها له بلا شرط.',
      );
    }
    final unstated = <String>[
      if (avgOverG == null) 'a_vg',
      if (longestSpanM == null) 'أطول بحر',
      if (longestCantileverM == null) 'أطول كابولي',
      if (prestressedBeams == null) 'الكمرات سابقة الإجهاد',
      if (beamsCarryingColumns == null) 'الكمرات الحاملة للأعمدة',
      if (baseIsolated == null) 'العزل الزلزالي',
    ];
    if (unstated.isNotEmpty) {
      return VerticalGate(
        applies: null,
        caseName: null,
        reason:
            'مفيش حالة من الستة اتحققت من اللي دخل، و${unstated.join(' و')} '
            'مش مدخل. والحالة اللي مش مدخلة مش «لأ»: البند بيتسأل مش بيتخمن.',
      );
    }
    return const VerticalGate(
      applies: false,
      caseName: null,
      reason:
          'ولا حالة من الستة اتحققت: ⁦a_vg⁩ ≤ ⁦0.25g⁩، وأطول بحر أقل من 20.0 م، '
          'وأطول كابولي ≤ 50.0 م، ومفيش كمرات سابقة الإجهاد ولا حاملة لأعمدة ولا '
          'عزل زلزالي — فالبند مابيطلبش المركبة الرأسية.',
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

  /// Table (8-9) p.149.
  static double importanceFactor(ImportanceGroup g) => switch (g) {
        ImportanceGroup.i => 1.40,
        ImportanceGroup.ii => 1.20,
        ImportanceGroup.iii => 1.00,
        ImportanceGroup.iv => 0.80,
      };

  /// Table (8-10) p.154, nu - the same group, a second number.
  static double driftReductionFactorOf(ImportanceGroup g) => switch (g) {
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
      DuctilityLevel.adequate => detailingMet(DuctilityLevel.adequate)
          ? kAdequateResponseFactor
          : kUngradedResponseFactor,
      DuctilityLevel.limited => detailingMet(DuctilityLevel.limited)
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
  /// systems, not materials, so a system row and a material are both needed:
  /// 0.085 for a steel space frame resisting moments, 0.075 for a concrete one
  /// and for a steel frame with concentric bracing, 0.050 for everything else -
  /// a lattice tower among them, which is not an إطار حديدى فراغى مقاوم للعزوم.
  ///
  /// Until 29 December a lattice tower was given 0.085, the longest period of
  /// the three, so the tower got the smallest S_d and the smallest base shear.
  static double periodCoefficient(
    StructuralSystem system,
    StructuralMaterial material,
  ) {
    final bool steel = material == StructuralMaterial.steelWelded ||
        material == StructuralMaterial.steelBolted;
    return switch (system) {
      StructuralSystem.momentFrames => steel ? 0.085 : 0.075,
      StructuralSystem.simpleFramesBracedFrames => steel ? 0.075 : 0.050,
      _ => 0.050,
    };
  }

  /// Annex (8-b) p.156, eq (B-1): T1 = C_t H^0.75, H in metres from the top of
  /// the foundations, and the formula is printed for buildings up to 60 m.
  static double codePeriod({required double ct, required double heightM}) =>
      ct * math.pow(heightM, 0.75).toDouble();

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

  // The run and the element helpers live in extensions below, where they can
  // read the whole class without a forward reference; these are the names a
  // caller uses.
  static SeismicReport run(SeismicInput input) => SeismicRun.run(input);

  static SeismicCombination? combination({
    required double deadKN,
    required double liveKN,
    required double seismicKN,
    required BuildingUse? use,
  }) =>
      SeismicElements.combination(
        deadKN: deadKN,
        liveKN: liveKN,
        seismicKN: seismicKN,
        use: use,
      );

  static double governingLateral({
    required double seismicKN,
    required double windKN,
  }) =>
      SeismicElements.governingLateral(seismicKN: seismicKN, windKN: windKN);

  static ({
    double combined,
    double srss,
    double thirtyPercent,
    String governs
  }) combineDirections({required double xKN, required double yKN}) =>
      SeismicElements.combineDirections(xKN: xKN, yKN: yKN);

  static double torsionalAmplification({
    required double xM,
    required double leM,
    bool separateModels = false,
  }) =>
      SeismicElements.torsionalAmplification(
        xM: xM,
        leM: leM,
        separateModels: separateModels,
      );

  static double foundationResponseFactor({
    required double structureR,
    // Required, not defaulted. The default used to be true, and no call site
    // ever passed a value: a foundation whose pads stand alone was scored as a
    // tied foundation, which is the one answer this clause must never invent.
    // The value comes from the tie beams themselves - `foundationsTied` in
    // design/foundation/tie_beam_engine.dart - at the check that reads it.
    required bool tiedByTieBeams,
  }) =>
      SeismicElements.foundationResponseFactor(
        structureR: structureR,
        tiedByTieBeams: tiedByTieBeams,
      );

  static double pileResponseFactor({
    bool plasticHingesAtCaps = false,
    bool inclined = false,
  }) =>
      SeismicElements.pileResponseFactor(
        plasticHingesAtCaps: plasticHingesAtCaps,
        inclined: inclined,
      );

  static JointCapacity? jointCapacity({
    required List<double>? beamCapacitiesKNm,
    required double? sumColumnCapacitiesKNm,
    required double? axialKN,
    required double? grossAreaMm2,
    required double? fcu,
  }) =>
      SeismicElements.jointCapacity(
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
    this.textEn,
    this.atLeast = false,
  });

  /// The same sentence in English, written beside the Arabic: the check is
  /// printed on the page, and an English reader got an Arabic paragraph where
  /// the two numbers were the only thing he could read.
  final String? textEn;

  String textIn({required bool arabic}) => arabic ? text : (textEn ?? text);

  final String key;
  final String text;
  final String clause;
  final String page;
  final double value;
  final double limit;

  /// True where the check is a factor that must not fall below the limit
  /// (overturning, sliding); false where the value must not exceed it (drift).
  final bool atLeast;

  bool get pass => atLeast ? value >= limit : value <= limit;
}

/// Stage 5: the seismic action an element carries, behind an input that is null
/// until the user enters it. A null is "not entered", never zero: a zero axial
/// load is a design, and a column designed on gravity alone with a seismic
/// moment of zero is a column designed on gravity alone.
class SeismicColumnActions {
  const SeismicColumnActions({
    this.axialKN,
    this.momentXKNm,
    this.momentYKNm,
    this.shearKN,
  });

  final double? axialKN;
  final double? momentXKNm;
  final double? momentYKNm;
  final double? shearKN;

  bool get complete =>
      axialKN != null && momentXKNm != null && momentYKNm != null;

  List<String> get missing => [
        if (axialKN == null) 'القوة المحورية من الزلزال',
        if (momentXKNm == null) 'عزم الزلزال حول المحور x',
        if (momentYKNm == null) 'عزم الزلزال حول المحور y',
      ];

  /// The reason this module produces no element action, ready for a screen to
  /// print instead of a blank or a zero.
  ///
  /// An empty holder is not a member with no seismic action. A reader shown a
  /// blank concludes the member carries nothing, and a column detailed on that
  /// conclusion is detailed for gravity alone. The clause is gap 3 of this
  /// module: the storey forces exist, the distribution to the resisting members
  /// does not, and it waits on a frame analysis.
  static const SeismicGate elementActionsGap = SeismicGate(
    key: 'elementActions',
    clause: '8-7-3-2-3',
    // The clause's title and its items 1-3 are on printed p.137; items 4-5,
    // including Eq 8-18, run on to 138. The distribution this gap names is the
    // clause's own subject, so the page is the page the clause opens on.
    page: 'p.137',
    printed: 'توزيع قوى الأدوار على العناصر المقاومة حسب جساءتها الفعلية '
        'مع الحوائط الصلبة',
    printedEn:
        'The distribution of the storey forces to the resisting elements by '
        'their actual stiffness, with the solid walls',
    message: 'قوى العنصر من الزلزال مش محسوبة هنا: الموديول بيطلع قوى الأدوار '
        '\u2066(F_i وV_i)\u2069 وبس. توزيعها على العناصر المقاومة محتاج تحليل الإطار '
        'بالجساءات الفعلية \u2066(8-7-3-2-3 p.137)\u2069، وده مش منفذ.',
    codeRefusal: false,
  );

  /// The refusal to print where an element's seismic action would be, or null
  /// when the caller has filled the holder from its own analysis.
  SeismicGate? get refusal => complete ? null : elementActionsGap;
}

/// The frame type as the screen asks it. The three states map to the code's two
/// ductility levels plus 203's discount, and the mapping is printed beside each
/// value so the number is never separated from its clause.
enum BeamFrameType {
  ordinary(kUngradedResponseFactor, '6-8-2-1', 'p.6-81'),
  intermediate(kLimitedResponseFactor, '8-8', 'p.155'),
  special(kAdequateResponseFactor, '8-8', 'p.155');

  const BeamFrameType(this.r, this.clause, this.page);
  final double r;
  final String clause;

  /// The printed page the clause was read on: 6-8-2-1 on 203's p.6-81, and
  /// table (8-8) on 201's p.155. A clause without its page is a number a
  /// reader cannot check.
  final String page;
}

/// The frame's name as a dictionary key, and its reader.
///
/// The enum carries values, not display text: a label inside an enum is a
/// sentence written by the engine in one language, and a page that prints it in
/// the other has nowhere to look it up.
String frameTypeLabelKey(BeamFrameType t) => switch (t) {
  BeamFrameType.ordinary => 'Ordinary frame — no 6-8-2-2 detailing',
  BeamFrameType.intermediate =>
    'Intermediate frame — limited ductility 6-8-2-2',
  BeamFrameType.special => 'Special frame — adequate ductility 6-8-2-3',
};

String frameTypeLabel(BeamFrameType t) => tr(frameTypeLabelKey(t));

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
    final notes = <SeismicNote>[];
    final checks = <SeismicCheck>[];
    final compared = <String, String>{};

    void note(String ar, {String? en}) => notes.add(SeismicNote(ar, en: en));

    SeismicReport stop(SeismicStatus status) => SeismicReport(
          status: status,
          gates: gates,
          steps: steps,
          notes: notes,
          checks: checks,
          compared: compared,
        );

    // 8-4-2-5 item 3 p.126: the spectrum is not sufficient for a base-isolated
    // or damped structure. It stops before any number.
    if (i.baseIsolated) {
      gates.add(
        seismicGate('baseIsolated'),
      );
      return stop(SeismicStatus.refused);
    }

    // Every required input, named with the clause that asks it. A missing one
    // is not filled with a default: the run says which question is open.
    void need(
      String key,
      bool present, {
      String? printed,
      String? printedEn,
    }) {
      if (present) return;
      // A gate whose line is this run's own - the storey row that is short, and
      // which number it is short of - says so in its message too, because the
      // reader's question is which row, not which clause.
      gates.add(
        seismicGate(
          key,
          printed: printed,
          printedEn: printedEn,
          message: printed == null
              ? null
              : arf(kMissingInputText, <String>[printed]),
          messageEn: printedEn == null
              ? null
              : enf(kMissingInputText, <String>[printedEn]),
        ),
      );
    }

    need('soil', i.soil != null);
    need('spectralType', i.spectralType != null);
    need('importance', i.importance != null);
    need('system', i.system != null);
    if (i.system != null && i.system!.hasDuctilityLevels) {
      need('ductility', i.ductility != null);
    }
    need('use', i.use != null);
    need('storeys', i.storeys.isNotEmpty);
    // The gap sentence is this run's own - it names the row and the number -
    // so it is the printed line here and not the register's.
    // One line on purpose: the register test reads `need('<key>'` off the
    // source, and a key split across lines is a gate it cannot see.
    need('storeyRowsGap', i.storeyRowsGap == null,
        printed: i.storeyRowsGap, printedEn: i.storeyRowsGapEn);
    need('regularInPlan', i.regularInPlan != null);
    need('regularInElevation', i.regularInElevation != null);
    if (i.periodSource == PeriodSource.analysis) {
      need('analysisPeriod', i.analysisPeriodS != null);
      need('massRatio', i.participatingMassRatio != null);
    }
    if (gates.isNotEmpty) return stop(SeismicStatus.incomplete);

    // 8-4-2-6 p.126: the period used in the design spectrum must carry more
    // than 90% of the mass. Below that the period is not admissible and every
    // number after it is wrong however right it is.
    final massRatio = i.participatingMassRatio;
    if (massRatio != null) {
      compared['massRatioFloor'] =
          comparisonRun(_pct(massRatio), '≥', '90%');
    }
    if (massRatio != null && massRatio <= 0.90) {
      gates.add(
        seismicGate('massRatioFloor',
            message:
                'الكتلة المشاركة ${_pct(massRatio)} — أقل من 90٪ المطلوبة. '
                'الزمن الدوري ده مش مقبول، وكل اللي بعده غلط مهما كان صح.'),
      );
      return stop(SeismicStatus.refused);
    }

    // 8-7-3-2-1 p.136: regularity in both plans is a condition, not a
    // preference. The alternative is the multimodal method (8-7-3-3 p.139),
    // which this module does not implement - so an irregular building gets no
    // seismic numbers here, and the screen says why.
    if (i.regularInPlan == false || i.regularInElevation == false) {
      gates.add(
        seismicGate('regularityMethod',
            message: arf(kIrregularRefused, const <String>[]),
            messageEn: enf(kIrregularRefused, const <String>[])),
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
        note(
          'جدول \u2066(8-2-b)\u2069 ص.⁦119⁩ بيطبع أكتر من منطقة للمحافظة دي، والاختيار جواه '
          'حق الموقع. الحساب هنا على a_g المكتوبة من الخريطة (شكل 8-1 ص.⁦118⁩).',
          en: 'Table (8-2-b) p.119 prints more than one zone for this governorate, '
              'and the choice inside it is the site\'s. The calculation here is on '
              'the a_g typed from the map (figure 8-1 p.118).',
        );
        note(
          'a_g = ${_g(ag!)} · table (8-2-b) p.119 «${_zoneCell(entry.zone)}» '
          '· \u2066${entry.governorate}\u2069',
        );
      } else if (table != null && (table - ag!).abs() > 0.000001) {
        note(
          'a_g المكتوبة هي الحاكمة، وجدول \u2066(8-2-a)\u2069 ص.⁦116⁩ بيطبع قيمة تانية للمحافظة '
          'دي. الاتنين معروضين لأن الفرق قرار المهندس: الرقم المكتوب قراية الموقع، '
          'والجدول قيمة المحافظة.',
          en: 'The a_g typed in governs, and table (8-2-a) p.116 prints a different '
              'value for this governorate. Both are shown because the difference is '
              'the engineer\'s decision: the typed number is the site reading, the '
              'table is the governorate value.',
        );
        note(
          'a_g typed = ${_g(ag)} · table (8-2-a) p.116 = ${_g(table)} · '
          '\u2066${entry.governorate}\u2069',
        );
      } else {
        note(
          'a_g المكتوبة مطابقة لجدول \u2066(8-2-a)\u2069 ص.⁦116⁩ للمحافظة دي.',
          en: 'The a_g typed matches table (8-2-a) p.116 for this governorate.',
        );
        note('a_g = ${_g(ag!)} · \u2066${entry.governorate}\u2069');
      }
    } else {
      ag = entry.agG;
      if (entry.multiZone && ag != null) {
        note(
          'جدول \u2066(8-2-b)\u2069 ص.⁦119⁩ بيطبع أكتر من منطقة للمحافظة دي، والمحرك بياخد '
          'الحاكمة (الأعلى) من المناطق المذكورة، وده اللي 8-4-1-4 ص.⁦117⁩ بيطلبه: '
          'التصميم على أقصى عجلة أرضية تصميمية. ولو الموقع في المنطقة الأقل، '
          'اكتب a_g بتاعته من الخريطة وهي اللي بتحكم.',
          en: 'Table (8-2-b) p.119 prints more than one zone for this governorate, '
              'and the engine takes the governing (higher) of the named zones, '
              'which is what clause 8-4-1-4 p.117 asks: design on the maximum '
              'design ground acceleration. If the site is in the lower zone, type '
              'its a_g from the map and it governs.',
        );
        note(
          'a_g = ${_g(ag)} · table (8-2-b) p.119 «${_zoneCell(entry.zone)}» '
          '· \u2066${entry.governorate}\u2069',
        );
      }
    }
    if (ag == null) {
      gates.add(
        seismicGate('zone',
            message: 'المدينة مش في جدول \u2066(8-2-b)\u2069 p.119، ومفيش a_g مدخلة. '
                'الخريطة \u2066(شكل 8-1 p.118)\u2069 كنتورات بالسنتيمتر/ث² ومش مرقمنة هنا، '
                'فالمطلوب a_g من الخريطة أو مدينة من الجدول.'),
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
    final String zoneName = entry?.zone ?? '—';
    final String floorAr = agFloored ? tr(kZoneFloorNote) : '';
    final String floorEn = agFloored ? enf(kZoneFloorNote, const <String>[]) : '';
    steps.add(
      SeismicStep(
        'zone',
        arf(kZoneStep, <String>[zoneName, _g(ag), floorAr]),
        textEn: enf(kZoneStep, <String>[zoneName, _g(ag), floorEn]),
        clause: '8-4-1-1',
        page: 'p.116',
      ),
    );

    final gammaI = SeismicActions.importanceFactor(i.importance!);
    final driftReductionFactor =
        SeismicActions.driftReductionFactorOf(i.importance!);
    final r = SeismicActions.responseFactor(i.system!, i.ductility);
    if (r == null) {
      gates.add(
        seismicGate('responseFactor'),
      );
      return stop(SeismicStatus.incomplete);
    }

    // 6-8-2-3 p.6-86: a flat slab inside a frame of adequate ductility is not
    // permitted, which is a refusal and not a preference.
    if (i.flatSlabInSystem && i.ductility == DuctilityLevel.adequate) {
      gates.add(
        seismicGate('flatSlab'),
      );
      return stop(SeismicStatus.refused);
    }

    // 3 — the period, annex (8-b) p.156, or the analysis's with its 1.2 cap.
    final heightM = i.storeys.fold<double>(0, (s, e) => s + e.heightM);
    final ct = SeismicActions.periodCoefficient(i.system!, i.material);
    final codeT = SeismicActions.codePeriod(ct: ct, heightM: heightM);
    // A storey with no height is not a building: T1 = C_t H^0.75 at H = 0 is
    // 0, the spectrum at t = 0 answers from 8-11, and a base shear comes out of
    // it - a zero treated as a measurement. The run stops here, before the
    // period, the spectrum and the shear, and names the storey.
    final int flatStorey =
        i.storeys.indexWhere((SeismicStorey s) => s.heightM <= 0);
    if (flatStorey >= 0) {
      gates.add(
        seismicGate('storeyHeight',
            message: arf(
              _storeyHeightEn,
              <String>[
                '${flatStorey + 1}',
                _n(i.storeys[flatStorey].heightM, 2),
              ],
            ),
            messageEn: enf(
              _storeyHeightEn,
              <String>[
                '${flatStorey + 1}',
                _n(i.storeys[flatStorey].heightM, 2),
              ],
            )),
      );
      return stop(SeismicStatus.refused);
    }

    double t1;
    if (i.periodSource == PeriodSource.codeFormula) {
      compared['periodHeight'] =
          comparisonRun('h = ${_n(heightM, 1)} m', '≤', '60 m');
      if (heightM > 60.0) {
        gates.add(
          seismicGate('periodHeight',
              message:
                  'الارتفاع ${_n(heightM, 1)} م — أكبر من 60 م، فـ\u2066(\u2066B\u2069-1)\u2069 مش مسموحة. '
                  'محتاج زمن من تحليل \u2066(\u2066B\u2069-2 أو حاسب)\u2069 بسقف 1.2 × ${_n(codeT, 4)} ث.'),
        );
        return stop(SeismicStatus.incomplete);
      }
      t1 = codeT;
    } else {
      final ta = i.analysisPeriodS!;
      compared['analysisPeriodCap'] = comparisonRun(
        'T = ${_n(ta, 3)} s',
        '≤',
        '1.2 × (B-1) = ${_n(1.2 * codeT, 3)} s',
      );
      if (ta > 1.2 * codeT) {
        gates.add(
          seismicGate('analysisPeriodCap',
              message: 'الزمن من التحليل ${_n(ta, 4)} ث أكبر من السقف '
                  '1.2 × ${_n(codeT, 4)} = ${_n(1.2 * codeT, 4)} ث — مرفوض بالن\u2066p\u2069.'),
        );
        return stop(SeismicStatus.refused);
      }
      t1 = ta;
    }

    // No equation past 4 s (8-5 p.122, 8-14 p.125).
    compared['periodLimit'] = comparisonRun('T₁ = ${_n(t1, 3)} s', '≤', '4.0 s');
    if (t1 > 4.0) {
      gates.add(
        seismicGate('periodLimit',
            message: '\u2066T\u2069 = ${_n(t1, 3)} ث — الكود مابيديش معادلة بعد 4 ثواني. '
                'محتاج تحليل ديناميكي زمني \u2066(8-4-3 p.126)\u2069.'),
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
      final other =
          type == SpectralType.type1 ? SpectralType.type2 : SpectralType.type1;
      final otherFactors = SeismicActions.soilFactors(other, soil);
      final otherPoint = SeismicActions.designSd(
        t: t1,
        ag: ag,
        gammaI: gammaI,
        f: otherFactors,
        r: r,
      );
      altSd = otherPoint.sd;
      note(
          'الموقع ساحلي (البحر المتوسط داخل 40 كم) — الكود بيطلب النوع (1) '
          'والنوع (2) مع بعض \u2066(8-4-2-1-3 p.120)\u2069. اتحسب الاتنين: '
          'النوع (1) ${_g(sd.sd)} والنوع (2) ${_g(otherPoint.sd)}، '
          'والمستخدم هو الأعلى (${type == SpectralType.type1 ? "النوع (1)" : "النوع (2)"}).',
          en: 'A coastal site (the Mediterranean within 40 km) — the code asks for type (1) '
              'and type (2) together (8-4-2-1-3 p.120). Both are computed: type (1) '
              '${_g(sd.sd)} and type (2) ${_g(otherPoint.sd)}, and the higher governs '
              '(${type == SpectralType.type1 ? 'type (1)' : 'type (2)'}).');
      if (otherPoint.sd > sd.sd) {
        type = other;
        factors = otherFactors;
        sd = otherPoint;
      }
    }

    // 8-7-3-2-1 p.136: the simplified method needs T1 ≤ 4 T_C **or** T1 ≤ 2 s.
    // The "or" is the print's: either one admits the method.
    final simplifiedByTc = t1 <= 4.0 * factors.tc;
    final simplifiedByTime = t1 <= 2.0;
    compared['simplifiedMethod'] = comparisonRun(
      'T₁ = ${_n(t1, 3)} s',
      '≤',
      'min(4T_C = ${_n(4 * factors.tc, 3)} s, 2.0 s)',
    );
    if (!simplifiedByTc && !simplifiedByTime) {
      gates.add(
        seismicGate('simplifiedMethod',
            message: arf(kSimplifiedRefused, <String>[
              _n(t1, 3),
              _n(4 * factors.tc, 3),
            ]),
            messageEn: enf(kSimplifiedRefused, <String>[
              _n(t1, 3),
              _n(4 * factors.tc, 3),
            ])),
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
        arf(kLambdaStep, <String>[
          _n(lambda, 2),
          _n(t1, 4),
          lambda == 0.85 ? '≤' : '>',
          _n(2 * factors.tc, 3),
          '$storeyCount',
        ]),
        textEn: enf(kLambdaStep, <String>[
          _n(lambda, 2),
          _n(t1, 4),
          lambda == 0.85 ? '≤' : '>',
          _n(2 * factors.tc, 3),
          '$storeyCount',
        ]),
        clause: '8-7-3-2-2',
        page: 'p.137',
      ),
    );

    // 6 — the seismic mass, table (8-7) p.134: D in full plus psi_EI of L.
    final psi = SeismicActions.massFactor(i.use ?? BuildingUse.general);
    if (i.use == null) {
      note(
          'نوع المنشأ مش مدخل، فψ⁦_EI⁩ وα مش معروفين. الكتلة هنا اتحسبت ب'
          'ψ_\u2066EI\u2069 = ${_n(psi, 2)} \u2066(منشآت عامة، جدول 8-7 \u2066p.134\u2069)\u2069 وده **مش** اختيار '
          'المهندس: لازم يتأكد. وتركيبة (3-5) مابتدخلش الحساب لحد ما نوع المنشأ يتحدد.',
          en: 'The building\'s use is not entered, so ψ_EI and α are not known. The mass '
              'here was computed with ψ_EI = ${_n(psi, 2)} (general buildings, table '
              '8-7 p.134), and that is **not** the engineer\'s choice: it has to be '
              'confirmed. Combination (3-5) does not enter the calculation until the '
              'use is chosen.');
    }
    final weight = i.storeys.fold<double>(
      0,
      (s, e) => s + e.deadKN + psi * e.liveKN,
    );
    steps.add(
      SeismicStep(
        'weight',
        arf(kWeightStep, <String>[_n(weight, 1), _n(psi, 2)]),
        textEn: enf(kWeightStep, <String>[_n(weight, 1), _n(psi, 2)]),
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

    // e_ai = 0.05 L_i, 8-7-2 (8-15) p.135, and L_i is the dimension
    // perpendicular to the direction of the force: the width for a force in X
    // and the length for a force in Y.
    final eccentricityX =
        i.planWidthM == null ? null : 0.05 * i.planWidthM!;
    final eccentricityY =
        i.planLengthM == null ? null : 0.05 * i.planLengthM!;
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
          momentAboutBaseKNm: f * zs[k],
          eccentricityXM: eccentricityX,
          eccentricityYM: eccentricityY,
          torsionXKNm: eccentricityX == null ? null : eccentricityX * f,
          torsionYKNm: eccentricityY == null ? null : eccentricityY * f,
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
          momentAboutBaseKNm: f.momentAboutBaseKNm,
          eccentricityXM: f.eccentricityXM,
          eccentricityYM: f.eccentricityYM,
          torsionXKNm: f.torsionXKNm,
          torsionYKNm: f.torsionYKNm,
          theta: theta,
        ),
      );
    }

    // The stability coefficient is a check on the forces, not a precondition
    // for them: θ = P d_r / (V h) has V in its denominator, so a building with
    // no displacement analysis has no θ - and refusing the base shear for that
    // reads the dependency backwards. The forces are computed and returned, θ
    // is null, the amplification is 1.0 and the run says both: the P-Δ effect
    // is not verified, and the verdict is review, not pass.
    final ThetaBand? band = thetaKnown ? thetaBand(thetaMax) : null;
    if (!thetaKnown) {
      gates.add(seismicGate('thetaMissing'));
      note(
          arf(_thetaMissingEn, const <String>[]),
          en: _thetaMissingEn);
    }
    if (band == ThetaBand.notPermitted) {
      gates.add(
        seismicGate('thetaNotPermitted',
            message: 'θ = ${_n(thetaMax, 3)} > 0.30 — المنشأ غير مسموح بالكود. '
                'محتاج تقوية أو إعادة تصميم، ومفيش قوى زلزالية بتتسلم من الحالة دي.'),
      );
      return stop(SeismicStatus.refused);
    }
    if (band == ThetaBand.pDeltaAnalysis) {
      gates.add(
        seismicGate('thetaPDelta',
            message:
                'θ = ${_n(thetaMax, 3)} > 0.20 في الدور \u2066$thetaLevel\u2069 — الكود بيطلب '
                'تحليل \u2066(P-Δ)\u2069 كامل، والمعامل التقريبي 1/(1−θ) مسموح للنطاق '
                '0.10–0.20 بس. المطلوب لتحليل P-Δ: تحليل إزاحات من الدرجة التانية '
                'على نفس النموذج بقساوة القطاعات المشروخة (8-7-1 ⁦p.134⁩: أعمدة 0.70 · '
                'كمرات 0.50 · بلاطات 0.25 من العطالة الكلية، ومن غير تخفيض في مساحة '
                'القطاع)، بالأحمال الرأسية ⁦P_tot⁩ والقوى الأفقية من 8-7-3، ويتكرر '
                'لحد ما الإزاحة d_r تستقر؛ وبعدها يعاد حساب θ من الإزاحة الجديدة. '
                'الموديول عنده ⁦P_tot⁩ و⁦V_tot⁩ لكل دور، والناقص هو الإزاحة من '
                'الدرجة التانية — مش المعامل.'),
      );
      return stop(SeismicStatus.refused);
    }

    final double amplification = band == ThetaBand.amplify
        ? 1.0 / (1.0 - thetaMax!)
        : 1.0;
    if (band == ThetaBand.amplify) {
      note(
          'θ = ${_n(thetaMax, 3)} في نطاق 0.10–0.20 = كل قوى الزلزال مضروبة في '
          '1/(1−θ) = ${_n(amplification, 3)} \u2066(8-8-2-2 بند 3 \u2066p.151\u2069)\u2069. '
          'المعامل نفسه مدى من 1.11 لـ1.25 حسب θ، فبيتحسب بالـθ الفعلي مش برقم ثابت.',
          en: 'θ = ${_n(thetaMax, 3)} is in the 0.10–0.20 band, so every seismic force is '
              'multiplied by 1/(1−θ) = ${_n(amplification, 3)} (8-8-2-2 item 3 p.151). '
              'The factor itself runs from 1.11 to 1.25 with θ, so it is computed from '
              'the actual θ and not a fixed number.');
    }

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
          momentAboutBaseKNm: f.momentAboutBaseKNm * amplification,
          eccentricityXM: f.eccentricityXM,
          eccentricityYM: f.eccentricityYM,
          torsionXKNm:
              f.torsionXKNm == null ? null : f.torsionXKNm! * amplification,
          torsionYKNm:
              f.torsionYKNm == null ? null : f.torsionYKNm! * amplification,
          theta: f.theta,
        ),
    ];

    // 10 — the drift limit, 8-8-3-2 p.154: d_r nu ≤ 0.0075 h, or 0.010 h for
    // elements fixed so they cannot interact. nu is the same importance group
    // as gamma_I (table 8-10 p.154).
    final driftLimitRatio = i.driftLimitFixedElements ? 0.010 : 0.0075;
    var worstDrift = 0.0;
    var worstHeight = 0.0;
    for (var k = 0; k < i.storeys.length; k++) {
      final d = drifts[k];
      if (d == null) continue;
      final ratio = d * driftReductionFactor;
      if (ratio > worstDrift) {
        worstDrift = ratio;
        worstHeight = i.storeys[k].heightM;
      }
    }
    if (worstHeight > 0) {
      final List<String> driftArgs = <String>[
        _n(worstDrift * 1000, 2),
        _n(worstHeight, 2),
        _n(driftLimitRatio * worstHeight * 1000, 2),
        _n(driftReductionFactor, 2),
      ];
      checks.add(
        SeismicCheck(
          key: 'drift',
          text: arf(kDriftText, driftArgs),
          textEn: enf(kDriftText, driftArgs),
          clause: '8-8-3-2',
          page: 'p.154',
          value: worstDrift,
          limit: driftLimitRatio * worstHeight,
        ),
      );
    }

    // 11 — the foundation's R, 8-8-2-6 p.152: 60% of the structure's, never
    // below 1.0. Piles take 1.0. Applying the structure's R to the foundation
    // is the silent error that leaves the footing 40% short.
    final foundationR = math.max(0.60 * r, 1.0);
    const pileR = 1.0;

    // 12 — overturning and sliding, 8-8-2-4 p.151, under the 8-5 combinations:
    // the destabilising case is 0.90 D + S (203 eq 3-9 p.3-4), so the resisting
    // weight is 0.90 of the dead load and no live load.
    StabilityCheck? stability;
    final b = i.planWidthM;
    if (b == null) {
      note(
          'الانقلاب والانزلاق مش محسوبين: بعد المسقط في اتجاه القوة \u2066(B)\u2069 مش مدخل. '
          'البند 8-8-2-4 ⁦p.151⁩ بيطلب الفحصين تحت تركيبات 8-5، فده نقص في المخرجات مش نجاح.',
          en: 'Overturning and sliding are not computed: the plan dimension in the direction '
              'of the force (B) is not entered. Clause 8-8-2-4 p.151 asks for both '
              'checks under the combinations of 8-5, so this is a gap in the output and '
              'not a pass.');
    } else {
      final deadTotal = i.storeys.fold<double>(0, (s, e) => s + e.deadKN);
      final nStab = 0.90 * deadTotal;
      // The vertical component, table (8-5) p.124: a_vg = (a_vg/a_g) a_g, and
      // the force is the vertical spectrum at T1 times the seismic weight, with
      // no R and no lambda - verticalBaseShearKN says why.
      //
      // A judgement, and it is printed as one: the page prints the ratio and
      // the spectrum and stops before the force. The reading taken is the one
      // that assumes the least favourable condition (the largest E_v, so the
      // smallest N), so nothing here relaxes a check without a clause.
      final double? eV = i.spectralType == null || ag == null
          ? null
          : SeismicActions.verticalBaseShearKN(
              t: t1,
              avg: SeismicActions.verticalAgRatio(i.spectralType!) * ag,
              gammaI: gammaI,
              // Table (8-4) p.123: eta_v is the construction type's column. It
              // is not the drift nu of table (8-10) - the two shared a variable
              // until 29 December and E_v was computed at 57% of its size.
              etaV: i.material.etaV,
              weightKN: weight,
            );
      final nMin = eV == null ? nStab : nStab - eV;
      if (eV == null) {
        note(
          arf(_stabilityFallbackEn, const <String>[]),
          en: _stabilityFallbackEn,
        );
      }
      final otm = designForces.fold<double>(0, (s, f) => s + f.momentAboutBaseKNm);
      final rm = nMin * b / 2.0;
      final sliding = designBase;
      final friction =
          i.frictionCoefficient == null ? 0.0 : i.frictionCoefficient! * nMin;
      stability = StabilityCheck(
        axialGravityKN: nStab,
        verticalForceKN: eV,
        axialMinKN: nMin,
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
        note(
            'الانزلاق محسوب بقوة احتكاك صفر: معامل الاحتكاك مش مدخل. '
            'البند بيطلب الفحص ومابيديش معامل، فالمعامل مدخل المستخدم مش افتراض.',
            en: 'Sliding is computed with zero friction force: the friction coefficient is not '
                'entered. The clause asks for the check and gives no coefficient, so '
                'the coefficient is the user\'s input and not an assumption.');
      }
      final ro = stability.requiredOverturning;
      if (ro != null) {
        checks.add(
          SeismicCheck(
            key: 'overturning',
            text: arf(kOverturningText, <String>[
              _n(otm, 1),
              _n(rm, 1),
              _n(stability.overturningFactor, 2),
              _n(ro, 2),
            ]),
            textEn: enf(kOverturningText, <String>[
              _n(otm, 1),
              _n(rm, 1),
              _n(stability.overturningFactor, 2),
              _n(ro, 2),
            ]),
            clause: '8-8-2-4',
            page: 'p.152',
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
            text: arf(kSlidingText, <String>[
              _n(sliding, 1),
              _n(friction, 1),
              _n(i.frictionCoefficient!, 2),
              _n(stability.slidingFactor, 2),
              _n(rs, 2),
            ]),
            textEn: enf(kSlidingText, <String>[
              _n(sliding, 1),
              _n(friction, 1),
              _n(i.frictionCoefficient!, 2),
              _n(stability.slidingFactor, 2),
              _n(rs, 2),
            ]),
            clause: '8-8-2-4',
            page: 'p.152',
            value: rs == 0 ? 0 : stability.slidingFactor,
            limit: rs,
            atLeast: true,
          ),
        );
      }
    }

    steps.add(
      SeismicStep(
        'spectrum',
        arf(kSpectrumStep, <String>[
          _n(factors.s, 3),
          _n(factors.tb, 2),
          _n(factors.tc, 2),
          _n(factors.td, 2),
          type == SpectralType.type1 ? '1' : '2',
          soil.name.toUpperCase(),
        ]),
        textEn: enf(kSpectrumStep, <String>[
          _n(factors.s, 3),
          _n(factors.tb, 2),
          _n(factors.tc, 2),
          _n(factors.td, 2),
          type == SpectralType.type1 ? '1' : '2',
          soil.name.toUpperCase(),
        ]),
        clause: '8-4-2-2',
        page: 'p.123',
      ),
    );
    steps.add(
      SeismicStep(
        't1',
        arf(kPeriodStep, <String>[
          _n(t1, 4),
          i.periodSource == PeriodSource.codeFormula
              ? arf(kPeriodFormula, <String>[_n(ct, 3)])
              : arf(kPeriodAnalysis, <String>[_n(1.2 * codeT, 4)]),
        ]),
        textEn: enf(kPeriodStep, <String>[
          _n(t1, 4),
          i.periodSource == PeriodSource.codeFormula
              ? enf(kPeriodFormula, <String>[_n(ct, 3)])
              : enf(kPeriodAnalysis, <String>[_n(1.2 * codeT, 4)]),
        ]),
        clause: '8-b-2',
        page: 'p.156',
      ),
    );
    steps.add(
      SeismicStep(
        'sd',
        arf(kDisplacementStep, <String>[
          _g(sd.sd),
          '${sd.branch}',
          sd.floorApplied
              ? arf(kDisplacementFloor, <String>[_g(sd.beforeFloor)])
              : '',
        ]),
        textEn: enf(kDisplacementStep, <String>[
          _g(sd.sd),
          '${sd.branch}',
          sd.floorApplied
              ? enf(kDisplacementFloor, <String>[_g(sd.beforeFloor)])
              : '',
        ]),
        clause: '8-4-2-5',
        page: 'p.126',
      ),
    );
    steps.add(
      SeismicStep(
        'fb',
        arf(kBaseShearStep, <String>[
          _g(sd.sd),
          _n(lambda, 2),
          _n(weight, 1),
          _n(baseShear, 2),
        ]),
        textEn: enf(kBaseShearStep, <String>[
          _g(sd.sd),
          _n(lambda, 2),
          _n(weight, 1),
          _n(baseShear, 2),
        ]),
        clause: '8-7-3',
        page: 'p.136',
      ),
    );
    final sumForces = forces.fold<double>(0, (s, f) => s + f.forceKN);
    steps.add(
      SeismicStep(
        'distribution',
        arf(kDistributionStep, <String>[
          _n(sumForces, 2),
          _n(baseShear, 2),
          (sumForces - baseShear).abs() < 0.01
              ? tr('matching')
              : tr('not matching'),
        ]),
        textEn: enf(kDistributionStep, <String>[
          _n(sumForces, 2),
          _n(baseShear, 2),
          (sumForces - baseShear).abs() < 0.01
              ? enf('matching', const <String>[])
              : enf('not matching', const <String>[]),
        ]),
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
        band == null
            ? arf(_thetaStepEn, const <String>[])
            : arf(kThetaStep, <String>[
                _n(thetaMax, 3),
                '$thetaLevel',
                switch (band) {
                  ThetaBand.neglected => tr(kThetaNeglected),
                  ThetaBand.amplify =>
                    arf(kThetaAmplify, <String>[_n(amplification, 3)]),
                  ThetaBand.pDeltaAnalysis => tr(kThetaPDelta),
                  ThetaBand.notPermitted => tr(kThetaNotPermitted),
                },
              ]),
        // The step read its own language off the band: the sentence was Arabic
        // and the four bands were Arabic literals, so an English page printed an
        // Arabic line whose last quarter happened to be English. A step says
        // itself once, in the language the page is printed in.
        textEn: band == null
            ? null
            : enf(kThetaStep, <String>[
                _n(thetaMax, 3),
                '$thetaLevel',
                switch (band) {
                  ThetaBand.neglected => kThetaNeglected,
                  ThetaBand.amplify =>
                    enf(kThetaAmplify, <String>[_n(amplification, 3)]),
                  ThetaBand.pDeltaAnalysis => kThetaPDelta,
                  ThetaBand.notPermitted => kThetaNotPermitted,
                },
              ]),
        clause: '8-8-2-2',
        page: 'p.151',
        // No band is no answer: θ was not computed, because no storey carries
        // the elastic drift it is made of. The step stays in the trace and says
        // so - a trace that drops it makes the run look more finished than it
        // is, and the reader is left thinking the second-order check passed.
        computed: band != null,
      ),
    );
    steps.add(
      SeismicStep(
        'foundation_r',
        arf(kFoundationRStep, <String>[
          _n(r, 2),
          _n(foundationR, 2),
          _n(pileR, 1),
        ]),
        textEn: enf(kFoundationRStep, <String>[
          _n(r, 2),
          _n(foundationR, 2),
          _n(pileR, 1),
        ]),
        clause: '8-8-2-6',
        page: 'p.152',
      ),
    );

    final failed = checks.any((c) => !c.pass);
    return SeismicReport(
      status: failed
          ? SeismicStatus.failed
          : (thetaKnown ? SeismicStatus.computed : SeismicStatus.incomplete),
      gates: gates,
      steps: steps,
      notes: notes,
      checks: checks,
      compared: compared,
      values: SeismicValues(
        zone: entry?.zone ?? '—',
        agG: ag,
        agFloored: agFloored,
        type: type,
        altTypeSdG: altSd,
        soil: soil,
        factors: factors,
        gammaI: gammaI,
        driftReductionFactor: driftReductionFactor,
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
        thetaMax: thetaKnown ? thetaMax : null,
        thetaLevel: thetaKnown ? thetaLevel : null,
        thetaBand: band,
        amplification: band == ThetaBand.amplify ? amplification : null,
        designBaseShearKN: designBase,
        designForces: designForces,
        foundationR: foundationR,
        pileR: pileR,
        stability: stability,
        topDesignDriftM: worstHeight == 0 ? null : worstDrift,
        driftLimitM: worstHeight == 0 ? null : driftLimitRatio * worstHeight,
      ),
    );
  }
}

/// The run's two sentences for a θ that was not computed, in English: the
/// Arabic is the dictionary's (`arf`), because an engine that carries a
/// sentence in one language is an engine no other language can use.
const String _thetaMissingEn =
    'The stability coefficient θ is not computed: no storey carries an '
    'elastic drift d_r (8-8-2-2 p.150). The forces below are S_d λ W, and the '
    'second-order amplification 1/(1-θ) is not verified - review the drifts. '
    'The verdict on the structure is review until they are.';
/// The refusal for a storey that has no height: the height is an input, and a
/// zero is not a measurement of one.
const String _storeyHeightEn =
    'Storey {0} is {1} m high, and every storey needs a height: without one '
    'there is no period, no spectrum and no base shear.';
/// The θ step, and the four bands of 8-8-2-2 pp.150-151 it can print. The
/// sentence is one key and the band is one of four words, so the step reads the
/// same in both languages instead of switching language at the band.
/// The period step: the number, and where it came from - the code's own
/// formula, or the analysis with the code's cap on it. The two branches were an
/// Arabic ternary inside an Arabic sentence, so neither language ever read it
/// whole.
/// The displacement step, and the floor note it can carry: the floor is a
/// clause of its own and it printed inside an Arabic sentence, so an English
/// page read the number and then an Arabic reason for it.
const String kDisplacementStep = 'S_d(T₁) = {0} — Eq ({1}) p.126{2}';
const String kDisplacementFloor =
    ' · the floor 0.20 a_g γ_I governs (the value before it {0})';

/// The weight and the base shear: the two sentences an English page still read
/// in Arabic, and the last of the ten steps that did.
const String kWeightStep =
    'W = Σ(D + ψ_EI L) = {0} kN — ψ_EI = {1} (table 8-7 p.134)';
const String kBaseShearStep =
    'F_b = S_d λ W = {0} × {1} × {2} = {3} kN — not divided by g again '
    '(S_d is in g) (8-16 p.136)';

const String kPeriodStep = 'T₁ = {0} s — {1} (appendix 8-B p.156)';
const String kPeriodFormula = 'the code formula (B-1): C_t {0} × H^0.75';
const String kPeriodAnalysis =
    'from the analysis, capped at 1.2 × (B-1) = {0} s';

const String kThetaStep =
    'θ = {0} at storey {1} — {2} (8-8-2-2 p.150-151)';
const String kThetaNeglected =
    'the secondary effects are neglected (θ ≤ 0.10)';
const String kThetaAmplify = 'the forces are multiplied by 1/(1−θ) = {0}';
const String kThetaPDelta = 'a (P-Δ) analysis is required';
const String kThetaNotPermitted = 'not permitted';

const String _thetaStepEn =
    'θ is not computed - no d_r, and the second-order effects are not '
    'verified (8-8-2-2 p.150-151)';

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
    required this.stabilisingCombination,
  });

  /// U = 1.12 D + alpha L + S.
  final double ultimate;

  /// 1.40 D + 1.60 L, eq (3-1) p.3-2: U is not allowed below it.
  final double gravityFloor;
  final bool floorGoverns;

  /// 0.90 D + S, eq (3-9) p.3-4, where the permanent load stabilises.
  ///
  /// Named for the combination and not "stability": the check that carries the
  /// name is [StabilityCheck], which uses 0.90 D - E_v, and two numbers with
  /// one name is how the wrong one gets wired.
  final double stabilisingCombination;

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
      stabilisingCombination: 0.90 * deadKN + seismicKN,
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
  }) =>
      math.max(seismicKN, windKN);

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
          : tr('100 % + 0.30 (figure 8-4)'),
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
    required bool tiedByTieBeams,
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

String _pct(double v) => '${(v * 100).toStringAsFixed(1)}٪';
